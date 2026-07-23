# ViciDial Disposition Statuses — Complete Reference & Custom Setup

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-disposition-statuses-complete-reference-custom-setup/).

| File | What it does |
|------|--------------|
| `add_dispositions.sql` | Inserts six custom disposition statuses (WARM, SURVEY, DISPUTE, DCNTCT, RESCHL, PARTIAL) and verifies them |
| `configure-callbacks.sql` | Maps dispositions to lead statuses and enables scheduled callbacks with callback types |
| `agent-ui-customization.sql` | Controls agent visibility, groups dispositions via status_details, and customizes dropdown ordering |
| `disposition-rules.sql` | Views/creates disposition rules (e.g., forced pause after SALE) and logs DNC-related dispositions |
| `disposition-reports.sql` | Analytics queries: daily disposition summary, agent conversion rates, callback stats, handle time |
| `troubleshooting-dispositions.sql` | Diagnostic queries for callbacks not triggering, NULL dispositions, and report count mismatches |
