# RPA CPH Non Subsidy: WCAG 2.2 AA assessment

**Assessed:** 8 December 2026  
**Verdict:** The sampled application does not conform to WCAG 2.2 Level AA.

| Pass | Fail | Not applicable | Not tested | Criteria met |
| ---: | ---: | ---: | ---: | ---: |
| 12 | 20 | 14 | 9 | 26 of 55 (47%) |

The percentage counts passes and criteria that do not apply. It measures assessment progress for the sampled team-controlled areas, not whole-product conformance.

## Scope and evidence

- Twenty-eight successful state scans on the local Development container, including repeated pages in anonymous and authenticated contexts and at 320 CSS pixels. The sample covered the customer list and search, empty results, create and edit forms, parcels, client validation, unsaved changes, sign-out confirmation and status/error pages. One authenticated BasicAccess identity was used.
- Access-denied, authentication-failed and signed-out responses were opened directly, not produced through an actual role denial, failed sign-in or sign-out. The unmatched-route and nonexistent-customer 404 responses could not be assessed as browser pages.
- Scans used Microsoft Edge 158.0.4370.61 and axe-core 4.14.1, supplemented by source review, keyboard checks and manual measurements. The HTML report passed its axe, reflow, skip-link and print checks.
- The database might contain real records. No live save, deletion, sign-out POST or CSV export was performed. Blank-form validation was client-side; an isolated no-write invalid-form test passed 21 cases. Source-based timeout and parcel-removal findings need confirmation on a disposable test host.
- No screen reader, voice control, physical touch device, actual 200% browser zoom or browser other than Edge was tested. The scanner's zoom check was a viewport proxy, and its text-spacing check did not cover every possible overlap.
- The team-generated CSV remains in scope: its source and column names were inspected, but a real export was not downloaded or opened. The spreadsheet or other viewer is separately owned.
- Hosted Microsoft Entra sign-in is outside the team's control and was not assessed. An unauthenticated preflight briefly reached the hosted authorization page. Microsoft controls the hosted pages and the tenant identity owner controls its configuration. Only the approved `__Host-Cph.Auth` cookie was used; the other supplied cookie's name was not provided, so its effect is unknown.
- The container image's source-revision label was unknown. Checksums matched 44 identifiable Web and 16 Domain PDB source documents and all 169 checkout static assets; 100 additional published static assets and other build inputs were not compared.

The [HTML report](./wcag-2.2-report.html) contains the detailed findings and evidence for every criterion. Screenshots of record-bearing states were masked and saved findings were redacted. This assessment and the HTML report are the delivered evidence. The raw scan results, verdict and summary files, screenshots and the scan configurations were used to produce them and are held by the assessor; they are not part of the repository.

## Confirmed failures

The timeout, parcel-removal and server-validation findings include source review; the relevant live expiry, deletion and rejection paths were not exercised.

| Issue | WCAG criteria | Recommended fix | Owner input |
| --- | --- | --- | --- |
| A01 | 1.3.1, 2.5.3, 3.3.2, 4.1.2 | Associate labels with search and customer fields, label each CPH segment, and identify requirements and formats. | Visible wording and layout |
| A02 | 1.3.1, 3.3.1, 4.1.3 | Associate each error with its field and announce an actionable error summary; identify duplicate parcel rows. | Error wording and focus behaviour |
| A03 | 2.4.7, 2.4.11 | Stop the fixed header hiding the focused SBI field after validation and keyboard navigation. | Scrolling or layout |
| A04 | 2.2.1 | Warn before session expiry and allow extension, or preserve and restore drafts after re-authentication. | Security and product policy |
| A05 | 3.3.4 | Let users review and confirm parcel removals, or provide a reliable undo or restoration mechanism. | Removal and save workflow |
| A06 | 1.4.10 | Make the list, forms and footer reflow at 320 CSS pixels; confine any necessary table scrolling to a labelled region. | Responsive layout |
| A07 | 1.4.4 | Remove the viewport zoom cap and verify actual 200% zoom without loss of content or function. | Zoom and appearance |
| A08 | 1.4.3 | Raise validation-text contrast from 3.99:1 to at least 4.5:1. | Error colour |
| A09 | 1.4.3 | Raise customer audit-text contrast from 3.95:1 to at least 4.5:1. | Audit-text colour |
| A10 | 1.4.3 | Raise active-pagination text contrast from 3.63:1 to at least 4.5:1 while retaining a non-colour selected-state cue. | Pagination appearance |
| A11 | 1.4.11 | Raise input-focus indicator contrast from 1.64:1 to at least 3:1 against adjacent colours. | Focus appearance |
| A12 | 1.4.1 | Underline footer links at rest rather than distinguishing them only by colour. | Link appearance |
| A13 | 2.4.4 | Give repeated Update and parcel Delete links programmatically associated record context. | None for programmatic associations alone; approve visible changes |
| A14 | 1.1.1, 4.1.2 | Name the mobile menu button and expose its expanded state, or remove it if the menu is genuinely empty. | Removal or menu behaviour |
| A15 | 2.4.2 | Give the four status responses descriptive titles while preserving their HTTP status. Consider page-specific titles for easier orientation. | Title wording and status-page appearance |
| A16 | 3.1.1 | Declare the language of status responses, for example in an English HTML layout, while preserving HTTP status. | Any status-page appearance change |
| A17 | 3.3.3 | Explain accepted formats and ranges in validation messages and identify duplicate parcel entries. | Instructions and wording |

## Why nine criteria are still open

| Criterion | Evidence and what remains |
| --- | --- |
| 1.3.2 Meaningful Sequence | Source and visual checks found a sensible order in the sampled web pages, but the team-generated CSV was not opened. Inspect a disposable export and its reading order. |
| 1.4.12 Text Spacing | The scanner applied the required spacing without detecting new clipping, but cannot detect every overlap. Visually and functionally check the affected pages, especially the already-overlapping narrow footer. |
| 2.1.1 Keyboard | Tab sweeps and parcel addition were checked, but successful saves, deletions, sign-out and native confirmations were not operated end to end. Test every function with a keyboard on a disposable host. |
| 2.1.2 No Keyboard Trap | Sampled Tab sweeps wrapped without a detected trap; the unsaved confirmation was dismissed through automation. Check keyboard escape from native confirmations and unavailable states. |
| 2.4.3 Focus Order | Tab sequences were recorded, but focus after parcel removal, deletion confirmation, server rejection and completed submissions was not safely tested. Exercise those flows with disposable data. |
| 2.4.6 Headings and Labels | The sampled headings and labels were reviewed, but specialist abbreviations and CSV headings were not validated with intended users. Review their meaning with domain users and inspect a disposable export. |
| 2.5.8 Target Size (Minimum) | Axe passed on scanned interactive pages, but small native controls, link spacing and unavailable states were not independently measured. Measure target sizes and spacing, considering the WCAG exceptions, and test touch interaction. |
| 3.1.2 Language of Parts | Static interface text was reviewed as English; user-entered content and the CSV were not language-reviewed. Inspect representative multilingual content and language markup where required. |
| 3.3.7 Redundant Entry | Twenty-one isolated no-write invalid-form cases passed, but live server-side redisplay and all rejection paths were not exercised. Check retained values and any repeated entry on a disposable host. |
