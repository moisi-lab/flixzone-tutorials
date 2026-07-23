# ViciDial Agent Screen Layout & Custom CRM Fields

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-agent-screen-layout-custom-crm-fields/).

| File | What it does |
|------|--------------|
| `custom-fields-setup.sql` | Create example custom fields (tier, purchase amount, date, notes), assign them to a campaign, and set display order |
| `vicidial-custom-field-data.sql` | Per-lead custom field value storage table |
| `ajax_load_custom_fields.php` | AJAX backend that loads/saves custom field values with server-side validation (`/usr/src/astguiclient/agc/`) |
| `custom-crm-section.php` | HTML fragment adding a custom CRM section to the agent screen form in `vicidial.php` |
| `agent-screen-custom-fields.js` | Agent-screen JavaScript: populate fields on lead load, dynamic show/hide dependencies, client-side validation |
| `conditional-campaign-fields.php` | Render only the custom fields assigned to the active campaign |
| `agent-screen-layouts.sql` | Layout preset table with JSON field configurations per agent type |
| `custom-field-indexes.sql` | Indexes keeping custom field queries fast |
| `get-campaign-custom-fields-cached.php` | APC-cached lookup of a campaign's custom field configuration |
| `sync_crm_fields.php` | Cron job syncing recently modified custom field values to an external CRM API |
