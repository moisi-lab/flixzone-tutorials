# ViciDial VDAD Not Dialing — AST_VDadapt Process Troubleshooting

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-vdad-not-dialing-astvdadapt-process-troubleshooting/).

| File | What it does |
|------|--------------|
| restart-vdadapt.sh | Checks whether AST_VDadapt.pl is running and restarts it (systemd, SysV or manual), then tails its logs |
| vdad-diagnostic-queries.sql | Full diagnostic SQL set: campaign/lead/DNC/carrier/agent checks, lock inspection, grants, slow-query log and performance indexes |
| test-campaign-setup.sql | Complete working example: create a test campaign, assign an agent, insert test leads |
| sip-vicidial-carrier.conf | Working SIP carrier trunk definition for sip-vicidial.conf |
| extensions-vicidial-outbound.conf | Outbound dialplan extensions routing US number patterns through the carrier |
