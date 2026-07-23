# ViciDial Login Incorrect Error — Fix Agent & Admin Auth Failures

Code companion for [the tutorial](https://flixzone.icu/tutorials/vicidial-login-incorrect-error-fix-agent-admin-auth-failures/).

| File | What it does |
|------|--------------|
| test-db-connection.php | Temporary test script that verifies PHP can reach MySQL and read `vicidial_users` (remove after testing) |
| verify-user.sql | Queries to confirm a user exists, is active, has correct permissions, and has no duplicates |
| reset-password.sql | Reset a user's password with MD5 or SHA-256 and identify which algorithm is in use |
| fix-admin-login.sql | Verify and repair admin user level, admin permission flags, and IP restrictions |
| apache-vicidial-directories.conf | Apache Directory blocks required for the `/agc` and `/vicidial` web paths |
| php-error-logging.ini | php.ini settings to enable PHP error logging while debugging login failures |
