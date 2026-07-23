<?php
// ViciDial Agent Callback Submission Handler
// Save as /var/www/html/agc/schedule_callback.php
error_reporting(E_ALL);
ini_set('display_errors', 0);

// Security: Verify session
session_start();
if (!isset($_SESSION['user_id'])) {
    http_response_code(401);
    echo json_encode(['error' => 'Unauthorized']);
    exit;
}

// Database connection
$DB_host = 'localhost';
$DB_user = 'vicidial';
$DB_pass = 'VICIDIAL_DB_PASSWORD'; // Change this
$DB_name = 'asterisk';

$mysqli = new mysqli($DB_host, $DB_user, $DB_pass, $DB_name);
if ($mysqli->connect_error) {
    http_response_code(500);
    echo json_encode(['error' => 'Database connection failed']);
    exit;
}

// Standardize phone number formatting
function format_phone($phone) {
    $digits = preg_replace('/[^0-9]/', '', $phone);
    if (strlen($digits) == 10) {
        return '1' . $digits; // Add country code if missing
    }
    return $digits;
}

// Input validation
$lead_id = intval($_POST['lead_id']);
$campaign_id = $mysqli->real_escape_string($_POST['campaign_id']);
$callback_time = $mysqli->real_escape_string($_POST['callback_time']);
$callback_phone = format_phone($_POST['callback_phone']);
$callback_notes = $mysqli->real_escape_string($_POST['callback_notes']);
$user_id = $mysqli->real_escape_string($_SESSION['user_id']);

// Validate callback time is in the future
$callback_timestamp = strtotime($callback_time);
if ($callback_timestamp <= time()) {
    http_response_code(400);
    echo json_encode(['error' => 'Callback time must be in the future']);
    exit;
}

// Insert into vicidial_callbacks table
$query = "INSERT INTO vicidial_callbacks
          (lead_id, campaign_id, callback_time, callback_type, user_id, phone_number, notes, status)
          VALUES
          ($lead_id, '$campaign_id', '$callback_time', 'AGENT', '$user_id', '$callback_phone', '$callback_notes', 'PENDING')";

if ($mysqli->query($query)) {
    // Update vicidial_list to mark callback pending
    $update_query = "UPDATE vicidial_list
                    SET callback_date = '$callback_time',
                        callback_type = 'AGENT',
                        last_callback_attempt = NOW()
                    WHERE lead_id = $lead_id";

    $mysqli->query($update_query);

    // Log to closer log for agent reference
    $closer_query = "INSERT INTO vicidial_closer_log
                    (lead_id, campaign_id, call_date, user_id, scheduled_callback, callback_phone, callback_notes)
                    VALUES
                    ($lead_id, '$campaign_id', NOW(), '$user_id', '$callback_time', '$callback_phone', '$callback_notes')";

    $mysqli->query($closer_query);

    http_response_code(200);
    echo json_encode(['success' => true, 'callback_id' => $mysqli->insert_id]);
} else {
    http_response_code(500);
    echo json_encode(['error' => $mysqli->error]);
}

$mysqli->close();
?>
