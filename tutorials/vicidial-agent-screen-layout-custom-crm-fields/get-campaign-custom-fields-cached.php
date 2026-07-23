<?php
// Caching custom field configuration to reduce database queries
// In vicidial.php or a shared include file
function get_campaign_custom_fields_cached($campaign_id) {
    $cache_key = "campaign_fields_{$campaign_id}";

    // Try to get from APC/APCu cache
    if (extension_loaded('apc')) {
        $cached = apc_fetch($cache_key);
        if ($cached !== false) {
            return $cached;
        }
    }

    // Query database
    $query = "
        SELECT cf.field_id, cf.field_name, cf.field_label, cf.field_type
        FROM vicidial_campaign_fields vcf
        JOIN custom_fields cf ON vcf.field_id = cf.field_id
        WHERE vcf.campaign_id = ? AND vcf.active = 1
        ORDER BY vcf.field_position ASC
    ";

    global $mysqli;
    $stmt = $mysqli->prepare($query);
    $stmt->bind_param('i', $campaign_id);
    $stmt->execute();
    $result = $stmt->get_result();

    $fields = [];
    while ($row = $result->fetch_assoc()) {
        $fields[] = $row;
    }

    // Store in cache for 1 hour
    if (extension_loaded('apc')) {
        apc_store($cache_key, $fields, 3600);
    }

    return $fields;
}
