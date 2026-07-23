<?php
// Database connection test
$db_host = 'localhost';
$db_user = 'cron';
$db_pass = 'YOUR_CRON_PASSWORD'; // Check /etc/asterisk/astguiclient.conf
$db_name = 'asterisk';

try {
    $mysqli = new mysqli($db_host, $db_user, $db_pass, $db_name);

    if ($mysqli->connect_error) {
        die("Connection failed: " . $mysqli->connect_error);
    }

    echo "Database connection: SUCCESS\n";

    // Test critical tables
    $tables = array('vicidial_users', 'vicidial_log', 'vicidial_campaign', 'vicidial_carrier');

    foreach ($tables as $table) {
        $result = $mysqli->query("SELECT COUNT(*) FROM $table");
        if ($result) {
            $row = $result->fetch_row();
            echo "Table $table: OK (" . $row[0] . " rows)\n";
        } else {
            echo "Table $table: FAILED - " . $mysqli->error . "\n";
        }
    }

    // Test session table
    $result = $mysqli->query("SELECT COUNT(*) FROM session_tbl");
    if ($result) {
        echo "Session table: OK\n";
    } else {
        echo "Session table issue (non-critical if using file storage)\n";
    }

    $mysqli->close();
} catch (Exception $e) {
    die("Error: " . $e->getMessage());
}
?>
