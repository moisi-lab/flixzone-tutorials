<?php
// Conditional field display based on campaign
// In vicidial.php, after loading campaign info
$campaign_id = $_REQUEST['campaign_id'];

$campaign_query = "
    SELECT vcf.field_id, cf.field_name, cf.field_label, cf.field_type
    FROM vicidial_campaign_fields vcf
    JOIN custom_fields cf ON vcf.field_id = cf.field_id
    WHERE vcf.campaign_id = ? AND vcf.active = 1
    ORDER BY vcf.field_position ASC
";

$stmt = $mysqli->prepare($campaign_query);
$stmt->bind_param('i', $campaign_id);
$stmt->execute();
$result = $stmt->get_result();

$custom_fields_html = '';
while ($row = $result->fetch_assoc()) {
    $custom_fields_html .= render_field($row);
}

echo $custom_fields_html;
