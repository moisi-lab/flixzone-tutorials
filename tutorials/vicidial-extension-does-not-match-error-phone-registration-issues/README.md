# ViciDial 'Extension Does Not Match' Error — Phone Registration Issues

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-extension-does-not-match-error-phone-registration-issues/).

|File|What it does|
|----|------------|
|insert-user-and-extension.sql|Complete working example: creates the vicidial_users and vicidial_extensions records for agent extension 6001|
|sync-extension-records.sql|Insert/update/verify queries to synchronize vicidial_users and vicidial_extensions so extension fields match|
|sip-vicidial.conf|Working SIP peer definition for extension 6001 (section header matching the extension field)|
|extensions-vicidial.conf|Dialplan entry that dials SIP/6001 and falls back to voicemail|
|provision-sip-peers.sh|Generates SIP peer sections in sip-vicidial.conf from active vicidial_extensions rows|
|check-extension-mismatch.sh|Monitoring script that emails an alert when user/extension records are mismatched|
|reload-and-test.sh|Reloads SIP + dialplan and verifies the peer registration status|
