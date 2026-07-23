# ViciDial Hopper Not Loading Leads — Troubleshooting the Lead Hopper

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-hopper-not-loading-leads-troubleshooting-the-lead-hopper/).

|File|What it does|
|----|------------|
|check-lead-availability.sql|Counts total/eligible leads, shows status distribution, and simulates a hopper load query|
|inspect-hopper.sql|Queries hopper contents, load history and agent session state; includes a manual test insert|
|reset-timing.sql|Resets dial group next_dial_time cooldown and reactivates campaign/dial group|
|hopper-troubleshooting-checklist.sh|Nine-step shell checklist that isolates the failing component (campaign, leads, loader, dial group, session, logs)|
