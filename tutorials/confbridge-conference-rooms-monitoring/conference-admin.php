<?php
/**
 * Conference administration helper functions
 * Uses Asterisk CLI commands via shell_exec
 */

class ConferenceAdmin {

    /**
     * List all active conferences
     * @return array Conference numbers and member counts
     */
    public static function listConferences() {
        $output = shell_exec("asterisk -rx 'confbridge list' 2>/dev/null");
        $conferences = array();

        if (empty($output) || strpos($output, 'No active') !== false) {
            return $conferences;
        }

        $lines = explode("\n", trim($output));
        foreach ($lines as $line) {
            if (preg_match('/^(\d+)\s+.*?(\d+)\s+(Locked|Unlocked)/', $line, $m)) {
                $conferences[] = array(
                    'conference' => $m[1],
                    'members'   => (int)$m[2],
                    'locked'    => ($m[3] === 'Locked')
                );
            }
        }

        return $conferences;
    }

    /**
     * List members of a specific conference
     * @param string $confNum Conference number
     * @return array Member details
     */
    public static function listMembers($confNum) {
        $output = shell_exec("asterisk -rx 'confbridge list $confNum' 2>/dev/null");
        $members = array();

        if (empty($output)) return $members;

        $lines = explode("\n", trim($output));
        foreach ($lines as $line) {
            // Skip header lines
            if (strpos($line, 'Channel') !== false) continue;
            if (strpos($line, '===') !== false) continue;
            if (empty(trim($line))) continue;

            $parts = preg_split('/\s+/', trim($line));
            if (count($parts) >= 1 && strpos($parts[0], '/') !== false) {
                $members[] = array(
                    'channel'  => $parts[0],
                    'flags'    => isset($parts[1]) ? $parts[1] : '',
                    'talking'  => (strpos($line, 'Talking') !== false),
                    'muted'    => (strpos($line, 'Muted') !== false),
                    'admin'    => (strpos($line, 'Admin') !== false),
                );
            }
        }

        return $members;
    }

    /**
     * Kick a channel from a conference
     */
    public static function kick($confNum, $channel) {
        return shell_exec("asterisk -rx 'confbridge kick $confNum $channel' 2>/dev/null");
    }

    /**
     * Kick all members from a conference
     */
    public static function kickAll($confNum) {
        return shell_exec("asterisk -rx 'confbridge kick $confNum all' 2>/dev/null");
    }

    /**
     * Mute a channel in a conference
     */
    public static function mute($confNum, $channel) {
        return shell_exec("asterisk -rx 'confbridge mute $confNum $channel' 2>/dev/null");
    }

    /**
     * Unmute a channel in a conference
     */
    public static function unmute($confNum, $channel) {
        return shell_exec("asterisk -rx 'confbridge unmute $confNum $channel' 2>/dev/null");
    }

    /**
     * Lock a conference (prevent new members)
     */
    public static function lock($confNum) {
        return shell_exec("asterisk -rx 'confbridge lock $confNum' 2>/dev/null");
    }

    /**
     * Unlock a conference
     */
    public static function unlock($confNum) {
        return shell_exec("asterisk -rx 'confbridge unlock $confNum' 2>/dev/null");
    }

    /**
     * Start recording a conference
     */
    public static function startRecording($confNum, $filename = null) {
        if ($filename === null) {
            $filename = "/var/spool/asterisk/monitor/conf-{$confNum}-" . date('Ymd-His') . ".wav";
        }
        return shell_exec("asterisk -rx 'confbridge record start $confNum $filename' 2>/dev/null");
    }

    /**
     * Stop recording a conference
     */
    public static function stopRecording($confNum) {
        return shell_exec("asterisk -rx 'confbridge record stop $confNum' 2>/dev/null");
    }
}

// Example usage:
// $conferences = ConferenceAdmin::listConferences();
// $members = ConferenceAdmin::listMembers('9000');
// ConferenceAdmin::mute('9000', 'SIP/1001-00000001');
// ConferenceAdmin::kick('9000', 'SIP/1001-00000001');
?>
