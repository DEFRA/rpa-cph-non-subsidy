<#
.SYNOPSIS
Post-deployment validation of a deployed site over HTTPS (for example the Container Apps application origin).
.DESCRIPTION
The checks need only network access to the site: HTTPS/TLS, HTTP-to-HTTPS redirect, anonymous liveness and
readiness (readiness proves SQL connectivity), Entra sign-in challenge with the correct redirect_uri, protected
routes, host-header filtering (AllowedHosts) and security headers. They are read-only: no sign-in is made and no data
is read or changed. They do not inspect the Azure resources; see the operator guide for those checks.
Writes a JSON and a Markdown report; exits non-zero when any required check fails.
.EXAMPLE
.\scripts\Test-Deployment.ps1 -Origin https://app.example.com -ExpectedTenantId <tenant guid>
.\scripts\Test-Deployment.ps1 -Origin https://localhost:7143 -HttpOrigin http://localhost:5143
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [ValidatePattern('^https://[^/]+$')] [string] $Origin,
    [string] $HttpOrigin = ($Origin -replace '^https', 'http'),
    [string] $ExpectedTenantId,
    [string] $ReportDirectory = (Join-Path $PSScriptRoot '..\TestResults\deployment-validation')
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$results = [System.Collections.Generic.List[object]]::new()
$originUri = [Uri] $Origin
$hostName = $originUri.Host

function Add-Result([string] $Area, [string] $Name, [bool] $Passed, [string] $Detail, [bool] $Required = $true) {
    $status = if ($Passed) { 'PASS' } elseif ($Required) { 'FAIL' } else { 'WARN' }
    $results.Add([pscustomobject]@{ Area = $Area; Check = $Name; Status = $status; Detail = $Detail })
    Write-Host ("[{0}] {1} / {2} - {3}" -f $status, $Area, $Name, $Detail)
}

function Send-Request([string] $Url) {
    $handler = [System.Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect = $false
    $client = [System.Net.Http.HttpClient]::new($handler)
    $client.Timeout = [TimeSpan]::FromSeconds(60)
    try {
        $request = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::Get, $Url)
        $response = $client.SendAsync($request).GetAwaiter().GetResult()
        $body = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        $headers = @{}
        foreach ($h in $response.Headers) { $headers[$h.Key] = ($h.Value -join ',') }
        foreach ($h in $response.Content.Headers) { $headers[$h.Key] = ($h.Value -join ',') }
        [pscustomobject]@{ Status = [int] $response.StatusCode; Headers = $headers; Body = $body; Location = if ($response.Headers.Location) { $response.Headers.Location.ToString() } else { '' } }
    } catch {
        [pscustomobject]@{ Status = 0; Headers = @{}; Body = ''; Location = ''; Error = $_.Exception.Message }
    } finally { $client.Dispose() }
}

# Sends one raw HTTPS request with the real TLS server name and a forged Host header. HttpClient derives the
# certificate check from the Host header, so it cannot make this request; a raw request tests the application's
# own host filtering rather than the TLS layer. Returns the HTTP status, or 0 when no response was read.
function Send-ForgedHostRequest([string] $TargetHost, [int] $Port, [string] $ForgedHost) {
    $tcp = $null; $ssl = $null
    try {
        $tcp = [System.Net.Sockets.TcpClient]::new($TargetHost, $Port)
        $tcp.ReceiveTimeout = 30000
        $ssl = [System.Net.Security.SslStream]::new($tcp.GetStream())
        $ssl.AuthenticateAsClient($TargetHost)
        $bytes = [System.Text.Encoding]::ASCII.GetBytes("GET /health/live HTTP/1.1`r`nHost: $ForgedHost`r`nConnection: close`r`n`r`n")
        $ssl.Write($bytes)
        $ssl.Flush()
        $statusLine = [System.IO.StreamReader]::new($ssl, [System.Text.Encoding]::ASCII).ReadLine()
        if ($statusLine -match '^HTTP/\d\.\d (\d{3})') { [int] $Matches[1] } else { 0 }
    } catch { 0 } finally { if ($ssl) { $ssl.Dispose() }; if ($tcp) { $tcp.Dispose() } }
}

# --- HTTP checks -------------------------------------------------------------------------
$live = Send-Request "$Origin/health/live"
Add-Result 'Health' 'Liveness anonymous 200' ($live.Status -eq 200 -and $live.Body -eq 'Healthy') "status=$($live.Status)"

# A cold container can take a while to pull and start; allow a bounded wait for readiness.
$ready = $null
for ($i = 0; $i -lt 12; $i++) {
    $ready = Send-Request "$Origin/health/ready"
    if ($ready.Status -eq 200) { break }
    Start-Sleep -Seconds 10
}
Add-Result 'Health' 'Readiness 200 (SQL reachable)' ($ready.Status -eq 200) "status=$($ready.Status); a 503 means SQL access, DNS or grants are not working"
Add-Result 'Health' 'Readiness leaks no private detail' ($ready.Body -in @('Healthy', 'Unhealthy')) "body length=$($ready.Body.Length)"

$http = Send-Request "$HttpOrigin/"
Add-Result 'Transport' 'HTTP redirects to HTTPS' ($http.Status -in 301, 302, 307, 308 -and $http.Location -like 'https://*') "status=$($http.Status) location=$($http.Location)"

try {
    $tcp = [System.Net.Sockets.TcpClient]::new($hostName, $originUri.Port)
    $ssl = [System.Net.Security.SslStream]::new($tcp.GetStream())
    $ssl.AuthenticateAsClient($hostName)
    Add-Result 'Transport' 'TLS 1.2 or newer negotiated' ($ssl.SslProtocol -in 'Tls12', 'Tls13') "protocol=$($ssl.SslProtocol)"
    $ssl.Dispose(); $tcp.Dispose()
} catch { Add-Result 'Transport' 'TLS handshake' $false $_.Exception.Message }

$root = Send-Request "$Origin/"
$challenge = $root.Status -in 302, 401 -and ($root.Status -eq 401 -or $root.Location -like 'https://login.microsoftonline.com/*')
Add-Result 'Auth' 'Anonymous request is challenged (no anonymous content)' $challenge "status=$($root.Status) location host=$(if ($root.Location) { ([Uri] $root.Location).Host })"
if ($root.Location -like 'https://login.*') {
    $uri = [Uri] $root.Location
    $query = [System.Web.HttpUtility]::ParseQueryString($uri.Query)
    Add-Result 'Auth' 'redirect_uri is the registered callback' ($query['redirect_uri'] -eq "$Origin/signin-oidc") "redirect_uri=$($query['redirect_uri']) (must be registered in the Entra app)"
    Add-Result 'Auth' 'Authorization code flow' ($query['response_type'] -like 'code*') "response_type=$($query['response_type'])"
    if ($ExpectedTenantId) { Add-Result 'Auth' 'Tenant authority matches' ($uri.AbsolutePath -like "/$ExpectedTenantId/*") "path=$($uri.AbsolutePath)" }
}
foreach ($path in '/LandParcel', '/Customer', '/Extract') {
    $r = Send-Request "$Origin$path"
    Add-Result 'Auth' "Protected route $path challenged" ($r.Status -in 302, 401, 403) "status=$($r.Status)"
}

$badHostStatus = Send-ForgedHostRequest $hostName $originUri.Port 'not-allowed.example.invalid'
Add-Result 'Hardening' 'Unlisted Host header rejected (AllowedHosts)' ($badHostStatus -in 400, 404) "status=$badHostStatus"
Add-Result 'Hardening' 'HSTS header present' ($root.Headers.ContainsKey('Strict-Transport-Security') -or $live.Headers.ContainsKey('Strict-Transport-Security')) 'Strict-Transport-Security' $false
Add-Result 'Hardening' 'Server version header not exposed' (-not $root.Headers.ContainsKey('X-Powered-By')) 'X-Powered-By' $false

# --- Report ------------------------------------------------------------------------------
New-Item -ItemType Directory -Force $ReportDirectory | Out-Null
$stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ')
$json = Join-Path $ReportDirectory "deployment-validation-$stamp.json"
$md = Join-Path $ReportDirectory "deployment-validation-$stamp.md"
$results | ConvertTo-Json -Depth 4 | Set-Content $json
$lines = @("# Deployment validation", '', "Origin: $Origin", "Run: $stamp", '', '| Area | Check | Status | Detail |', '|---|---|---|---|')
$lines += $results | ForEach-Object { "| $($_.Area) | $($_.Check) | $($_.Status) | $(($_.Detail -replace '\|', '/')) |" }
Set-Content $md $lines

$failed = @($results | Where-Object Status -eq 'FAIL')
Write-Host "`n$($results.Count) checks, $($failed.Count) failed. Report: $md"
if ($failed.Count -gt 0) { exit 1 }
