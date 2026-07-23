# How to Add an Agent in ViciDial — User Setup & Phone Config

Code companion for [the tutorial](https://flixzone.icu/tutorials/how-to-add-an-agent-in-vicidial-user-setup-phone-config/).

| File | What it does |
|------|--------------|
| create-agent.sql | Scripted agent creation: vicidial_agents insert, campaign/closer-group assignment, transfer permissions |
| sip-agent-extension.conf | SIP peer definition for the agent's extension (NAT-friendly, ulaw/alaw/gsm, voicemail box) |
| agent-security.sql | Security hardening: strong password, user-level restrictions, forced password change, activity check |
