#!/usr/bin/php
<?php
/**
 * ViciDial Conference Monitor Script
 *
 * Purpose: Detects and handles cases where multiple inbound calls
 *          end up in the same agent conference room.
 *
 * This addresses a known ViciDial bug where race conditions can
 * cause two callers to be placed into the same agent conference,
 * letting them hear each other. References:
 *   - https://vicidial.org/VICIDIALforum/viewtopic.php?t=23656
 *   - https://vicidial.org/VICIDIALforum/viewtopic.php?f=4&t=34791
 *
 * Run via cron every 5-10 seconds:
 * * * * * /usr/bin/php /usr/local/bin/conference_monitor.php >> /var/log/conference_monitor.log 2>&1
 * * * * * sleep 5 && /usr/bin/php /usr/local/bin/conference_monitor.php >> /var/log/conference_monitor.log 2>&1
 * * * * * sleep 10 && /usr/bin/php /usr/local/bin/conference_monitor.php >> /var/log/conference_monitor.log 2>&1
 *
 * Configuration options:
 *   action = 'log'            - Only log the issue (safe, default)
 *   action = 'hangup_newest'  - Kick the newest external caller
 *   action = 'hangup_oldest'  - Kick the oldest external caller
 *   action = 'alert'          - Send email alert
 */

// =============================================================================
// CONFIGURATION
// =============================================================================

$config = array(
    // Database connection
    'db_host' => 'localhost',
    'db_user' => 'YOUR_DB_USER',
    'db_pass' => 'YOUR_DB_PASS',
    'db_name' => 'asterisk',

    // Conference limits
    'max_callers_per_conference' => 2,  // Agent + 1 caller = 2 max

    // Action to take when too many callers detected
    // Options: 'log', 'hangup_newest', 'hangup_oldest', 'alert'
    'action' => 'log',

    // Logging
    'log_file' => '/var/log/conference_monitor.log',

    // Alerting
    'alert_email' => '',  // Set email address for alerts

    // Debug mode (verbose logging)
    'debug' => true
);

// =============================================================================
// FUNCTIONS
// =============================================================================

/**
 * Log a message with timestamp
 */
function logMsg($msg, $config) {
    $timestamp = date('Y-m-d H:i:s');
    $logLine = "[$timestamp] $msg\n";
    if ($config['debug']) {
        echo $logLine;
    }
    file_put_contents($config['log_file'], $logLine, FILE_APPEND);
}

/**
 * Get members of a conference using Asterisk CLI
 * Works with both MeetMe and ConfBridge
 */
function getConferenceMembers($confNum) {
    // Try ConfBridge first
    $cmd = "asterisk -rx 'confbridge list $confNum' 2>/dev/null";
    $output = shell_exec($cmd);

    if (empty($output) || strpos($output, 'No active') !== false) {
        // Fall back to MeetMe
        $cmd = "asterisk -rx 'meetme list $confNum' 2>/dev/null";
        $output = shell_exec($cmd);
    }

    if (empty($output) || strpos($output, 'No active') !== false) {
        return array();
    }

    $members = array();
    $lines = explode("\n", trim($output));

    foreach ($lines as $line) {
        // Parse ConfBridge list output
        // Format varies by version, common pattern:
        // "Channel: SIP/1001-00000001    Flags: A    Talking: No"
        if (preg_match('/^(\S+)\s+/', $line, $matches)) {
            if (strpos($matches[1], 'Channel') !== false) continue;
            if (strpos($matches[1], '===') !== false) continue;
            $members[] = array(
                'channel' => $matches[1],
                'type' => (strpos($line, 'Admin') !== false) ? 'admin' : 'user'
            );
        }

        // Parse MeetMe list output
        // Format: "User #: X <channel> (admin|user) <flags>"
        if (preg_match('/User #:\s*(\d+)\s+(\S+)\s+\(([^)]+)\)/', $line, $matches)) {
            $members[] = array(
                'user_num' => $matches[1],
                'channel' => $matches[2],
                'type' => $matches[3]
            );
        }
    }

    return $members;
}

/**
 * Kick a user from a conference (MeetMe)
 */
function kickFromMeetMe($confNum, $userNum) {
    $cmd = "asterisk -rx 'meetme kick $confNum $userNum' 2>/dev/null";
    return shell_exec($cmd);
}

/**
 * Kick a channel from a conference (ConfBridge)
 */
function kickFromConfBridge($confNum, $channel) {
    $cmd = "asterisk -rx 'confbridge kick $confNum $channel' 2>/dev/null";
    return shell_exec($cmd);
}

/**
 * Hang up a channel
 */
function hangupChannel($channel) {
    $cmd = "asterisk -rx 'channel request hangup $channel' 2>/dev/null";
    return shell_exec($cmd);
}

// =============================================================================
// MAIN MONITORING LOGIC
// =============================================================================

// Database connection
$mysqli = new mysqli(
    $config['db_host'],
    $config['db_user'],
    $config['db_pass'],
    $config['db_name']
);

if ($mysqli->connect_error) {
    die("Database connection failed: " . $mysqli->connect_error . "\n");
}

logMsg("=== Conference Monitor Started ===", $config);

// Query all active agent conferences
$sql = "SELECT vla.user, vla.conf_exten, vla.status, vla.lead_id,
               vla.callerid, vla.channel,
               vc.extension AS conf_extension
        FROM vicidial_live_agents vla
        LEFT JOIN vicidial_conferences vc
            ON vla.conf_exten = vc.conf_exten
        WHERE vla.status IN ('INCALL', 'QUEUE')
        AND vla.conf_exten IS NOT NULL
        AND vla.conf_exten != ''";

$result = $mysqli->query($sql);

if (!$result) {
    logMsg("Query error: " . $mysqli->error, $config);
    exit(1);
}

$issues_found = 0;

while ($row = $result->fetch_assoc()) {
    $confNum    = $row['conf_exten'];
    $agentUser  = $row['user'];
    $agentChan  = $row['channel'];

    // Get current members of this conference
    $members = getConferenceMembers($confNum);
    $memberCount = count($members);

    if ($config['debug']) {
        logMsg("Conference $confNum (Agent: $agentUser): $memberCount members", $config);
    }

    // Check for too many members
    if ($memberCount > $config['max_callers_per_conference']) {
        $issues_found++;

        // Build member list for logging
        $memberList = array();
        foreach ($members as $m) {
            $memberList[] = $m['channel'] . " (" . $m['type'] . ")";
        }

        $msg = "ALERT: Conference $confNum has $memberCount members "
             . "(max: {$config['max_callers_per_conference']}). "
             . "Members: " . implode(", ", $memberList);
        logMsg($msg, $config);

        // Identify external callers (not Local channels or agent extensions)
        $externalCallers = array();
        foreach ($members as $m) {
            if (strpos($m['channel'], 'Local/') === false &&
                strpos($m['channel'], 'SIP/' . $agentUser) === false &&
                strpos($m['channel'], 'IAX2/') === false) {
                $externalCallers[] = $m;
            }
        }

        logMsg("Found " . count($externalCallers) . " external callers in conference $confNum", $config);

        // Take action based on configuration
        if (count($externalCallers) > 1) {
            switch ($config['action']) {
                case 'hangup_newest':
                    $newest = end($externalCallers);
                    logMsg("ACTION: Kicking newest caller: {$newest['channel']}", $config);
                    if (isset($newest['user_num'])) {
                        kickFromMeetMe($confNum, $newest['user_num']);
                    } else {
                        kickFromConfBridge($confNum, $newest['channel']);
                    }
                    break;

                case 'hangup_oldest':
                    $oldest = reset($externalCallers);
                    logMsg("ACTION: Kicking oldest caller: {$oldest['channel']}", $config);
                    if (isset($oldest['user_num'])) {
                        kickFromMeetMe($confNum, $oldest['user_num']);
                    } else {
                        kickFromConfBridge($confNum, $oldest['channel']);
                    }
                    break;

                case 'alert':
                    if (!empty($config['alert_email'])) {
                        $subject = "Conference Alert - Multiple Callers in $confNum";
                        $body = "Conference $confNum has multiple callers:\n\n"
                              . implode("\n", $memberList) . "\n\n"
                              . "Agent: $agentUser\n"
                              . "Time: " . date('Y-m-d H:i:s');
                        mail($config['alert_email'], $subject, $body);
                        logMsg("ACTION: Alert sent to {$config['alert_email']}", $config);
                    }
                    break;

                case 'log':
                default:
                    logMsg("ACTION: Logged only (no automatic remediation)", $config);
                    break;
            }

            // Log to database for tracking
            $logSql = "INSERT INTO conference_monitor_log
                       (conf_exten, agent_user, member_count,
                        members_json, action_taken, created_at)
                       VALUES (?, ?, ?, ?, ?, NOW())";

            $stmt = $mysqli->prepare($logSql);
            if ($stmt) {
                $membersJson = json_encode($members);
                $action = $config['action'];
                $stmt->bind_param('ssiss',
                    $confNum, $agentUser, $memberCount,
                    $membersJson, $action
                );
                $stmt->execute();
                $stmt->close();
            }
        }
    }
}

if ($issues_found > 0) {
    logMsg("=== Complete: $issues_found issues found ===", $config);
} else {
    if ($config['debug']) {
        logMsg("=== Complete: No issues ===", $config);
    }
}

$mysqli->close();
?>
