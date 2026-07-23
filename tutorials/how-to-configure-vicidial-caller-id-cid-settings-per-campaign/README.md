# How to Configure ViciDial Caller ID (CID) Settings Per Campaign

Code companion for [the tutorial](https://flixzone.icu/tutorials/how-to-configure-vicidial-caller-id-cid-settings-per-campaign/).

| File | What it does |
|------|--------------|
| `cid-configuration.sql` | Campaign CID updates (single and bulk), agent-level overrides, and a settings report |
| `extensions-custom.conf` | Custom dialplan: static CID override, AstDB dynamic lookup, area-code routing, transfer preservation |
| `astdb-cid-setup.sh` | Store per-campaign CID mappings in AstDB, verify, and reload the dialplan |
| `cid-routing-table.sql` | Create and populate the vicidial_cid_routing area-code lookup table |
| `sip-vicidial.conf` | Outbound carrier trunk template with CID setvars and presentation controls |
| `validate-cid.sh` | Bash function that validates CID numbers against an E.164-style pattern |
| `cid-audit-queries.sql` | Verify logged CID, audit configuration history, daily CID verification report |
