<?php
// /usr/src/astguiclient/cronjobs/sync_crm_fields.php
// Sync modified ViciDial custom fields to an external CRM
// Crontab: */15 * * * * /usr/bin/php /usr/src/astguiclient/cronjobs/sync_crm_fields.php
set_time_limit(300);

require_once('/usr/src/astguiclient/conf/vicidial_client.conf');

$mysqli = new mysqli('127.0.0.1', 'vicidial', 'password', 'asterisk');

// Get all leads with modified custom fields
$query = "
    SELECT DISTINCT vcfd.lead_id, vcfd.field_name, vcfd.field_value
    FROM vicidial_custom_field_data vcfd
    JOIN vicidial_list vl ON vcfd.lead_id = vl.lead_id
    WHERE vcfd.date_modified >= DATE_SUB(NOW(), INTERVAL 1 HOUR)
    ORDER BY vcfd.lead_id
";

$result = $mysqli->query($query);

while ($row = $result->fetch_assoc()) {
    $lead_id = $row['lead_id'];
    $field_name = $row['field_name'];
    $field_value = $row['field_value'];

    // Send to external CRM API
    send_to_external_crm($lead_id, $field_name, $field_value);
}

function send_to_external_crm($lead_id, $field_name, $field_value) {
    $crm_api_url = 'https://api.externalcrm.com/leads/update';
    $crm_api_key = getenv('CRM_API_KEY');

    $data = [
        'lead_id' => $lead_id,
        'field_name' => $field_name,
        'field_value' => $field_value
    ];

    $ch = curl_init($crm_api_url);
    curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
    curl_setopt($ch, CURLOPT_HTTPHEADER, [
        'Authorization: Bearer ' . $crm_api_key,
        'Content-Type: application/json'
    ]);
    curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($data));

    $response = curl_exec($ch);
    curl_close($ch);

    return $response;
}
?>
