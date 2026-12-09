# Handover package: RPA CPH Non Subsidy

This folder is the evidence for the agreed Definition of Done (DoD). The DoD is scoped ("where technically feasible",
"available", "preliminary"), and each status is measured against its wording. What is beyond the development
environment, or belongs to a downstream team, is listed as an open item rather than left out.

Status values: `Met`, `Met, with open items`, `Not met`.

| # | Criterion | Status | Evidence and notes | Open items |
|---|---|---|---|---|
| 1 | Code modernization | Met | Repository DEFRA/rpa-cph-non-subsidy, branch `02-cloud-readiness`. The ASP.NET MVC application on .NET Framework and Entity Framework 6 is now ASP.NET Core Razor Pages on .NET 10 with Entity Framework Core 10, Entra ID sign-in with an app role, a Linux container on Defra parent images, shared Data Protection keys, Azure Monitor OpenTelemetry and Bicep templates. Guides: [README](../../README.md), [developer guide](../developer-guide.md), [operator guide](../operator-guide.md) | None |
| 2 | Build validation | Met | Release build with 0 warnings and 0 errors, the container image built with version labels, and the Bicep templates compiled and tested offline; see [validation.md](./validation.md) | None |
| 3 | Unit testing | Met | 324 tests executed: 47 domain, 276 web and 1 browser; 0 failed, 0 skipped. They never contact Entra, SQL Server or Azure; see [validation.md](./validation.md) | None |
| 4 | Functional validation | Met, with open items | Fourteen smoke tests; the primary function is covered against a real SQL Server: list, search, customer view, the CSV export, and create, update and delete with audit stamping, rolled back (S11 to S13 in [validation.md](./validation.md)). The delivered post-deployment check script was also run against the container (S14). Qualifier relied on: "where technically feasible". An interactive Entra sign-in by a person is not feasible in this environment; the redirect (S3) and the offline signed-token tests stand in for it | L2: sign-in as a real user, tested by Atos |
| 5 | System validation | Met | The image started in Production mode against a local SQL Server, answered its health checks and served the business function (S1 to S14). Qualifiers relied on: "preliminary" and "within the available development environment"; Azure is not available here and is carried by row 6. See [validation.md](./validation.md) | None |
| 6 | Dependencies and integrations | Met, with open items | Eleven dependencies with what was checked here and what Atos tests; see [integrations.md](./integrations.md). Qualifier relied on: "where feasible"; the rest is documented for Atos as the DoD allows | The downstream tests in [integrations.md](./integrations.md); L3: nothing run in Azure |
| 7 | Accessibility | Met, with open items | Agreed scope: assessment only; fixes and independent testing are not part of this handover. Evidence delivered: the [assessment](../accessibility/wcag-2.2-assessment.md) and its [HTML report](../accessibility/wcag-2.2-report.html); the raw scan results, screenshots and scan configurations are not committed (confirmed). The verdict is that the sampled pages do not conform to WCAG 2.2 AA, with 20 failing and 9 untested criteria. The 47% counts passes plus not-applicable criteria, so it measures assessment progress for the sampled areas, not product conformance. Qualifier relied on: "Available validation evidence and known gaps are provided" | L1: failing and untested criteria; independent testing remains with Defra and Atos |
| 8 | Defect handling | Met, with open items | Eleven items, each with origin, impact and proposed disposition; every item from the modernization has one; see [known-limitations.md](./known-limitations.md) | L1 to L11 await the agreed disposition |
| 9 | Handover package | Met, with open items | This folder, plus the [README](../../README.md), the [operator guide](../operator-guide.md) and the [developer guide](../developer-guide.md); the Bicep guides are in `infra/` | L4: no CI/CD pipeline or image vulnerability scan delivered; L5: four internal notes remain in the repository, outside this handover; the dependency list in [integrations.md](./integrations.md) is for a person to confirm |
| 10 | Version identification | Met | The delivered code is the commit at the tip of branch `02-cloud-readiness`; its SHA is given in the handover message. The build command that stamps the commit into the image labels is in [validation.md](./validation.md) | None |

## How to read this package

1. Start with this table, then [validation.md](./validation.md) for what was run.
2. Use [integrations.md](./integrations.md) as the test list for downstream environments.
3. Use [known-limitations.md](./known-limitations.md) for what is open and who owns it.
