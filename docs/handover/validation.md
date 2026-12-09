# Validation

What was run, with what result, and what was not.

## Environment

| Item | Value |
|---|---|
| Machine | Developer workstation: Windows with Docker Desktop running Linux containers |
| Tools | .NET SDK 10.0.404 (host); Docker 29.6.1; Bicep CLI 0.48.1; container runtime 10.0.15 on Alpine Linux (Defra parent image `dotnetcore` 2.1.9-dotnet10.0); Microsoft Edge for the browser test; Playwright 1.58.0 |
| Database or other backing service | A local SQL Server instance on the workstation, reached from the container over TCP with a SQL login and TLS (certificate trust bypassed for the local self-signed certificate), holding a local test database. Microsoft Entra: the real tenant's authorize endpoint was reached for the redirect only |
| Source | Branch `02-cloud-readiness`; the delivered version is the commit at the tip of that branch |

## Build and unit tests (criteria 2 and 3)

| Check | Command | Result |
|---|---|---|
| Build | `dotnet build .\RPA.CPH.NonSubsidy.Domain\RPA.CPH.NonSubsidy.sln -c Release` | Succeeded, 0 warnings, 0 errors |
| Unit and integration tests | `dotnet test .\RPA.CPH.NonSubsidy.Domain\RPA.CPH.NonSubsidy.sln -c Release --no-build --filter "TestCategory!=Browser"` | 47 passed (domain) and 276 passed (web); 0 failed, 0 skipped. They use fake identities, an in-process test server, SQLite and offline SDK fixtures, so they never contact Entra, SQL Server or Azure |
| Browser test | `dotnet test .\RPA.CPH.NonSubsidy.Domain\RPA.CPH.NonSubsidy.Web.Tests -c Release --no-build --filter "TestCategory=Browser"` | 1 passed, in a real Edge against the in-process test server. It needs an installed Edge or Chrome (see Findings) |
| Dependency vulnerabilities | `dotnet list .\RPA.CPH.NonSubsidy.Domain\RPA.CPH.NonSubsidy.sln package --vulnerable --include-transitive` | None reported for any of the four projects, using the configured package feed's vulnerability data |
| Infrastructure templates | `.\infra\Test-Templates.ps1 -BicepPath <path to bicep>` and `.\infra\Test-KeyBootstrap.ps1` | Both Bicep entry points compile; 7 positive scenarios, 31 exact-error negative checks, 50 compiled assertions and 19 network and cross-field scenarios passed; 27 key-bootstrap tests passed. Offline only: no Azure operation was performed, so this shows the templates are valid and consistent, not that they deploy |
| Container image | `docker build --build-arg NUGET_SOURCE=<optional package mirror> --build-arg BUILD_VERSION=<version> --build-arg VCS_REF=$(git rev-parse HEAD) --build-arg BUILD_DATE=$(Get-Date -AsUTC -Format yyyy-MM-ddTHH:mm:ssZ) -t cph-nonsubsidy:<version> .` | Built. The labels `org.opencontainers.image.version`, `.revision` and `.created` carry the version, commit and build time; the image runs as the non-root user `dotnet`. An image built from the delivered commit with this command records that commit |

Totals across the solution: 324 tests, 0 failed, 0 skipped. Skipped tests: none.

## Smoke tests (criteria 4 and 5)

Run on the workstation above, against a container built with the documented command from the application source and
`Dockerfile` that are committed as the delivered version; the only later changes are to documentation. The containers
ran with all capabilities dropped and, for S1 to S9, the application's environment file and a read-only certificate
mount. The business-function checks (S11 to S13) came from a temporary harness that is not in the repository: it runs
inside the production image, uses the application's own `AddCphApplication` registration (so the same SQL options,
including retry) and calls the real page handlers against the local SQL Server. It bypasses the sign-in and role
policy, which are enforced by middleware, so those are covered by S3 and the offline tests, not by S11 to S13.

| # | Smoke test | Result | Evidence |
|---|---|---|---|
| S1 | The container starts and answers its liveness probe over HTTPS with a trusted certificate | Passed | `GET /health/live` returned HTTP 200 `Healthy`; certificate verification result 0; no errors in the startup log |
| S2 | Readiness reaches the real SQL Server | Passed | `GET /health/ready` returned HTTP 200 `Healthy` (a bounded `SELECT 1`). It shows connectivity and login, not schema or table permissions (S11 to S13 cover those) |
| S3 | An anonymous request is sent to Entra sign-in with the authorization-code flow | Passed | `GET /` returned HTTP 302 to the Entra v2.0 authorize endpoint with `response_type=code`, `code_challenge_method=S256`, `scope=openid profile` and the correct `/signin-oidc` callback. A person did not sign in |
| S4 | Probes bypass HTTPS redirection but application routes do not | Passed | Over plain HTTP, `/health/live` returned 200 and `/` returned 307 to the HTTPS address |
| S5 | Host filtering rejects an unlisted host | Passed | A request with `Host: evil.invalid` returned HTTP 400 |
| S6 | A client cannot force the scheme with a forged header | Passed | `X-Forwarded-Proto: https` from an untrusted peer still produced the 307 to HTTPS. This used the local Docker network, not the Container Apps ingress, so the real ingress peer is not shown |
| S7 | The image starts in `Production` mode | Passed | The effective `ASPNETCORE_ENVIRONMENT` inside the running container was `Production`; liveness and readiness returned 200; `/Error` returned 200 with no exception detail. HSTS could not be observed because ASP.NET Core excludes `localhost` from HSTS |
| S8 | The image has the intended runtime settings | Passed | `docker run --entrypoint sh` showed user `dotnet` (uid 1000), a write to the application folder refused, `icu-libs`, `icu-data-full` and `tzdata` installed, `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=false` and `TZ=Europe/London` |
| S9 | The application fails fast when required configuration is missing | Passed | Started with no environment, the container stopped with `Required external configuration 'AzureAd:TenantId' is missing`. The exit code was 139 on repeated runs (see known-limitations.md, L6) |
| S10 | The production image uses UK local time and `en-GB` formatting | Passed | Inside the image, .NET reported zone `Europe/London`, offset +01:00 on 1 July 2026 and 00:00 on 1 December 2026, with `TZ=America/New_York` honoured at run time and UTC when `TZ` is unset. The harness also saw the `en-GB` short date pattern `dd/MM/yyyy`, which shows ICU is active rather than invariant |
| S11 | The list, search and customer pages read real data | Passed | Against the local test database the list returned page 1 with a total equal to the database count (101 customers, 6 pages of 20); a page size of 0 returned 400; a search by SBI, translated by the real SQL provider, returned exactly the matching record; the customer page loaded address, case, audit and land; an unknown customer returned 404 |
| S12 | The CSV export, the application's primary output, is correct against real data | Passed | The export returned `text/csv` with the agreed nine-column header, one row per active parcel (75 rows, equal to the database count), every row quoted, and a file name of the form `Non_Subsidy_CPHs_dMyyyyHHmm.csv` carrying the UK local time. A downstream reader did not open the file |
| S13 | Creating, updating and deleting a customer persist correctly | Passed | Inside a transaction that was then rolled back: the create saved and redirected with a database-generated key; the audit actor was the signed-in user, not the posted value; the stored audit time, read back from the SQL `datetime` column, was within a second of the container's UK local time; the update persisted and re-stamped the audit; the delete cascaded to all five dependent tables; afterwards the database count was unchanged and the test record was absent. The login's grants allowed these operations on the local database |
| S14 | The delivered post-deployment check script validates a running container, and can fail | Passed | `scripts/Test-Deployment.ps1 -Origin https://localhost:7143 -HttpOrigin http://localhost:5143` against the production image: 15 checks, 0 failed, 1 warning. The warning is the HSTS header, which ASP.NET Core does not send for `localhost`. The checks cover liveness and readiness, the HTTP to HTTPS redirect, TLS 1.3, the Entra challenge and callback, three protected routes challenged, an unlisted `Host` header answered with 400, and no `X-Powered-By` header. As a negative control, with the forged host added to `AllowedHosts` the same check failed with status 200 and the script exited 1. It is read-only and does not sign in |

## Findings during validation

- **Package restore from containers.** From this machine a container cannot reach nuget.org (TLS handshake failure), so
  the image is built with `NUGET_SOURCE` pointing at a package mirror. The `Dockerfile` applies that argument to both
  restores; without it the restore uses the SDK's default sources.
- **Browser test driver.** The browser test needs the Playwright driver `node.exe` for Windows. This machine's NuGet
  cache did not place it in the test output, so the run used a temporary copy extracted from the cached package and the
  `PLAYWRIGHT_DRIVER_SEARCH_PATH` variable. No repository file is involved. On another machine the package restore
  normally supplies the driver.
- **Start-up failure exit code.** Missing configuration ends the process with exit code 139 rather than 1. The message
  is logged; the cause of the code was not investigated.
- **Image labels.** The local image used for S1 to S14 was built from the working tree before it was committed, so its
  `revision` label names the previous commit. An image built from the delivered commit with the documented command
  records that commit.
- **Deployment check script.** The first run of `scripts/Test-Deployment.ps1` failed its forged-`Host` check because
  `HttpClient` takes the TLS server name from the `Host` header, so no request reached the application. The check now
  sends a raw request with the real server name and only the `Host` header forged (S14).

## Not run here

- A real Entra sign-in by a person, a role denial, sign-out and the pages as a signed-in user. S3 shows the redirect and
  the offline suite covers the rest with signed test tokens; S11 to S13 cover the handlers without the sign-in.
- Azure SQL with managed identity, the Blob and Key Vault shared-key store, Application Insights ingestion, Container
  Apps ingress and the registry. The local container ran with shared keys disabled and no telemetry connection.
- A CI/CD pipeline and an image vulnerability scan: none is delivered (L4).
- Any browser other than Edge.

These are carried to [integrations.md](./integrations.md) and [known-limitations.md](./known-limitations.md).
