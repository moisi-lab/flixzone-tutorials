<?php
// ajax_load_custom_fields.php - Handle custom field loading and saving
// Install as: /usr/src/astguiclient/agc/ajax_load_custom_fields.php

// Include ViciDial configuration
require_once('/usr/src/astguiclient/conf/vicidial_client.conf');

// Get database connection details from config
$DB_server = '127.0.0.1';
$DB_user = 'vicidial';
$DB_password = getenv('DB_PASSWORD') ?: 'password';
$DB_name = 'asterisk';

// Connect to database
$mysqli = new mysqli($DB_server, $DB_user, $DB_password, $DB_name);
if ($mysqli->connect_error) {
    die(json_encode(['error' => 'Database connection failed']));
}

// Server-side validation for custom field values
function validate_custom_field($field_name, $field_value, $field_type) {
    switch($field_type) {
        case 'NUMERIC':
            if (!is_numeric($field_value)) {
                return ['valid' => false, 'error' => 'Field must be numeric'];
            }
            break;
        case 'EMAIL':
            if (!filter_var($field_value, FILTER_VALIDATE_EMAIL)) {
                return ['valid' => false, 'error' => 'Invalid email format'];
            }
            break;
        case 'PHONE':
            // Basic phone validation
            $phone_clean = preg_replace('/[^0-9]/', '', $field_value);
            if (strlen($phone_clean) < 10) {
                return ['valid' => false, 'error' => 'Phone number too short'];
            }
            break;
        case 'DATE':
            if (!strtotime($field_value)) {
                return ['valid' => false, 'error' => 'Invalid date format'];
            }
            break;
    }

    return ['valid' => true];
}

$action = isset($_POST['action']) ? $_POST['action'] : '';
$lead_id = isset($_POST['lead_id']) ? intval($_POST['lead_id']) : 0;

if ($action === 'get_custom_fields' && $lead_id > 0) {
    $query = "
        SELECT field_name, field_value
        FROM vicidial_custom_field_data
        WHERE lead_id = ?
    ";

    $stmt = $mysqli->prepare($query);
    $stmt->bind_param('i', $lead_id);
    $stmt->execute();
    $result = $stmt->get_result();

    $fields = [];
    while ($row = $result->fetch_assoc()) {
        $fields[$row['field_name']] = $row['field_value'];
    }

    echo json_encode($fields);
    $stmt->close();
}
elseif ($action === 'save_custom_fields' && $lead_id > 0) {
    $field_name = isset($_POST['field_name']) ? $_POST['field_name'] : '';
    $field_value = isset($_POST['field_value']) ? $_POST['field_value'] : '';

    // Get field type first
    $type_query = "SELECT field_type FROM custom_fields WHERE field_name = ?";
    $type_stmt = $mysqli->prepare($type_query);
    $type_stmt->bind_param('s', $field_name);
    $type_stmt->execute();
    $type_result = $type_stmt->get_result();
    $type_row = $type_result->fetch_assoc();

    // Validate
    $validation = validate_custom_field($field_name, $field_value, $type_row['field_type']);
    if (!$validation['valid']) {
        echo json_encode(['status' => 'error', 'error' => $validation['error']]);
        exit;
    }

    // Check if record exists
    $check_query = "
        SELECT id FROM vicidial_custom_field_data
        WHERE lead_id = ? AND field_name = ?
    ";

    $check_stmt = $mysqli->prepare($check_query);
    $check_stmt->bind_param('is', $lead_id, $field_name);
    $check_stmt->execute();
    $check_result = $check_stmt->get_result();

    if ($check_result->num_rows > 0) {
        // Update existing
        $update_query = "
            UPDATE vicidial_custom_field_data
            SET field_value = ?, date_modified = NOW()
            WHERE lead_id = ? AND field_name = ?
        ";

        $update_stmt = $mysqli->prepare($update_query);
        $update_stmt->bind_param('sis', $field_value, $lead_id, $field_name);
        $update_stmt->execute();
        echo json_encode(['status' => 'updated']);
        $update_stmt->close();
    } else {
        // Insert new
        $insert_query = "
            INSERT INTO vicidial_custom_field_data
            (lead_id, field_name, field_value, date_created)
            VALUES (?, ?, ?, NOW())
        ";

        $insert_stmt = $mysqli->prepare($insert_query);
        $insert_stmt->bind_param('iss', $lead_id, $field_name, $field_value);
        $insert_stmt->execute();
        echo json_encode(['status' => 'inserted']);
        $insert_stmt->close();
    }

    $check_stmt->close();
}

$mysqli->close();
?>
