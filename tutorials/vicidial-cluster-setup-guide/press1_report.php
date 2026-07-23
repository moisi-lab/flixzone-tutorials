<?php
# press1_report.php - Custom Press-1 / Survey Response Report

# --- Kill switch ---
if (file_exists('/dev/shm/press1_disable')) {
    header('HTTP/1.0 503 Service Unavailable');
    header('Retry-After: 60');
    echo "Report temporarily disabled.";
    exit;
}

# --- Concurrency cap (max 3 active queries) ---
$lock_dir = '/dev/shm/press1_locks';
@mkdir($lock_dir, 0700, true);
foreach (glob("$lock_dir/*.lock") as $lf) {
    if (time() - filemtime($lf) > 30) @unlink($lf);
}
if (count(glob("$lock_dir/*.lock")) >= 3) {
    header('HTTP/1.0 429 Too Many Requests');
    echo "Too many concurrent queries.";
    exit;
}
$my_lock = "$lock_dir/" . getmypid() . '-' . microtime(true) . '.lock';
touch($my_lock);
register_shutdown_function(function() use ($my_lock) { @unlink($my_lock); });

require("dbconnect_mysqli.php");
require("functions.php");

function safe_query($sql, $link, $timeout_sec = 8) {
    return mysql_to_mysqli(
        "SET STATEMENT max_statement_time=$timeout_sec FOR " . ltrim($sql),
        $link
    );
}

# --- Auth: ViciDial admin user with view_reports = 1 ---
$auth = user_authorization(
    $_SERVER['PHP_AUTH_USER'], $_SERVER['PHP_AUTH_PW'], 'QC', 1, 0
);
if ($auth != 'GOOD') {
    header('WWW-Authenticate: Basic realm="ViciDial"');
    header('HTTP/1.0 401 Unauthorized');
    exit;
}

# --- Inputs (sanitized + capped) ---
$today_start = date("Y-m-d") . " 00:00:00";
$today_end   = date("Y-m-d") . " 23:59:59";

$from     = preg_replace('/[^0-9: \-]/', '',
              $_REQUEST['from']     ?? $today_start);
$to       = preg_replace('/[^0-9: \-]/', '',
              $_REQUEST['to']       ?? $today_end);
$campaign = preg_replace('/[^0-9A-Za-z_-]/', '',
              $_REQUEST['campaign'] ?? 'SURVEY');
$pressed  = $_REQUEST['pressed'] ?? 'ALL';
$limit    = max(1, min(500, intval($_REQUEST['limit'] ?? 200)));

# Cap date range to 31 days
if (strtotime($to) - strtotime($from) > 31 * 86400) {
    $to = date('Y-m-d 23:59:59', strtotime($from) + 31 * 86400);
}

# --- WHERE clauses ---
$ivr_filters = "";
if ($pressed !== 'ALL' && ctype_digit($pressed)) {
    $ivr_filters .= " AND ivr_value = '$pressed'";
}
$ivr_where = "event_date BETWEEN '$from' AND '$to'
              AND campaign_id = '$campaign' $ivr_filters";

# --- Main query: inner LIMIT then joins ---
$sql = "
SELECT
    ivr.event_date, ivr.phone_number, ivr.ivr_value,
    ivr.ivr_response_time, ivr.lead_id, ivr.uniqueid,
    vl.first_name, vl.last_name, vl.state, vl.list_id,
    vlog.length_in_sec AS dial_length, vlog.status AS dial_status,
    cl.status AS closer_status, cl.user AS closer_user,
    cl.length_in_sec AS closer_length,
    rl.location, rl.filename
FROM (
    SELECT * FROM vicidial_outbound_ivr_log
    WHERE $ivr_where
    ORDER BY event_date DESC
    LIMIT 2000
) ivr
LEFT JOIN vicidial_list       vl   ON vl.lead_id     = ivr.lead_id
LEFT JOIN vicidial_log        vlog ON vlog.uniqueid  = ivr.uniqueid
                                   AND vlog.lead_id  = ivr.lead_id
LEFT JOIN vicidial_closer_log cl   ON cl.uniqueid    = ivr.uniqueid
LEFT JOIN recording_log       rl   ON rl.vicidial_id = ivr.uniqueid
ORDER BY ivr.event_date DESC
LIMIT $limit
";

$rows = array();
$r = safe_query($sql, $link);
if ($r) {
    while ($row = mysqli_fetch_assoc($r)) $rows[] = $row;
}

# --- Aggregate counts (cached 30s) ---
$counts_sql = "
SELECT ivr_value AS pressed, COUNT(*) AS total
FROM vicidial_outbound_ivr_log
WHERE $ivr_where
GROUP BY ivr_value
ORDER BY total DESC
";
$counts = array();
$cache_dir = '/dev/shm/press1_cache';
@mkdir($cache_dir, 0700, true);
$ckey = $cache_dir . '/' . md5($counts_sql);
if (file_exists($ckey) && time() - filemtime($ckey) < 30) {
    $counts = @unserialize(@file_get_contents($ckey));
} else {
    $r = safe_query($counts_sql, $link);
    if ($r) while ($row = mysqli_fetch_assoc($r)) $counts[] = $row;
    @file_put_contents($ckey, serialize($counts));
}

# --- CSV export ---
if (($_REQUEST['export'] ?? '') === 'csv') {
    header('Content-Type: text/csv');
    header('Content-Disposition: attachment; filename="press1-' . date('Ymd-His') . '.csv"');
    $cols = ['event_date','phone_number','ivr_value','dial_status','closer_status','closer_user','first_name','last_name','state','location','filename'];
    echo implode(',', $cols) . "\n";
    foreach ($rows as $row) {
        $out = array();
        foreach ($cols as $c) $out[] = '"' . str_replace('"', '""', $row[$c] ?? '') . '"';
        echo implode(',', $out) . "\n";
    }
    exit;
}

# --- HTML render ---
?>
<!doctype html><html><head><meta charset="utf-8">
<title>Press-1 / Survey Report</title>
<style>
body{font-family:system-ui,sans-serif;font-size:13px;margin:20px}
form{display:flex;gap:8px;flex-wrap:wrap;align-items:end;margin-bottom:16px;
     padding:10px;background:#f4f4f4;border:1px solid #ddd}
label{display:flex;flex-direction:column;font-size:11px;color:#555}
input,select{padding:4px;font-size:13px}
table{border-collapse:collapse;width:100%}
th,td{border:1px solid #ddd;padding:4px 8px;text-align:left}
th{background:#eaf3ff;font-size:11px}
.summary{display:flex;gap:16px;margin-bottom:12px}
.box{padding:8px 12px;background:#fff;border:1px solid #ccc;min-width:80px}
.box b{font-size:18px;display:block}
a.rec{color:#0066cc;text-decoration:none}
</style></head><body>

<h2>Press-1 / Survey Response Report</h2>

<form method="get">
  <label>From<input type="datetime-local"
    value="<?php echo str_replace(' ','T',htmlspecialchars($from)); ?>"
    name="from"></label>
  <label>To<input type="datetime-local"
    value="<?php echo str_replace(' ','T',htmlspecialchars($to)); ?>"
    name="to"></label>
  <label>Campaign<input value="<?php echo htmlspecialchars($campaign); ?>"
    name="campaign"></label>
  <label>Pressed<select name="pressed">
    <?php foreach (['ALL','0','1','2','3','9'] as $p) {
      $sel = ($p === $pressed) ? ' selected' : '';
      echo "<option value='$p'$sel>$p</option>";
    } ?>
  </select></label>
  <label>Limit<input type="number" value="<?php echo $limit; ?>"
    name="limit" min="1" max="500"></label>
  <button>Run</button>
  <button name="export" value="csv">CSV</button>
</form>

<div class="summary">
<?php foreach ($counts as $c) { ?>
  <div class="box">Pressed <?php echo htmlspecialchars($c['pressed']); ?>
    <b><?php echo intval($c['total']); ?></b></div>
<?php } ?>
  <div class="box">Rows shown<b><?php echo count($rows); ?></b></div>
</div>

<table>
<thead><tr>
<th>Time</th><th>Phone</th><th>Pressed</th><th>RT(s)</th>
<th>Name</th><th>State</th>
<th>Dial</th><th>Closer status</th><th>Agent</th><th>Agent secs</th>
<th>Recording</th>
</tr></thead><tbody>
<?php foreach ($rows as $row) {
    $rec = '';
    if (!empty($row['location'])) {
        $url = htmlspecialchars($row['location']);
        $rec = "<a class='rec' href='$url' target='_blank'>play</a>";
    }
?>
<tr>
<td><?php echo htmlspecialchars($row['event_date']); ?></td>
<td><?php echo htmlspecialchars($row['phone_number']); ?></td>
<td><?php echo htmlspecialchars($row['ivr_value']); ?></td>
<td><?php echo htmlspecialchars($row['ivr_response_time']); ?></td>
<td><?php echo htmlspecialchars($row['first_name'].' '.$row['last_name']); ?></td>
<td><?php echo htmlspecialchars($row['state']); ?></td>
<td><?php echo htmlspecialchars($row['dial_status']).' / '.intval($row['dial_length']).'s'; ?></td>
<td><?php echo htmlspecialchars($row['closer_status']); ?></td>
<td><?php echo htmlspecialchars($row['closer_user']); ?></td>
<td><?php echo intval($row['closer_length']); ?></td>
<td><?php echo $rec; ?></td>
</tr>
<?php } ?>
</tbody></table>
</body></html>
