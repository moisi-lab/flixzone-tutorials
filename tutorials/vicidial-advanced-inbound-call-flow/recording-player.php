<?php
/**
 * HTML5 Recording Player
 * Streams recordings with byte-range support (seeking).
 * Dark theme, no direct download link.
 *
 * Security: validates filename, prevents directory traversal.
 *
 * File: /srv/www/htdocs/recording-player.php (adjust path for your OS)
 */

// Configuration
$recording_base = '/var/spool/asterisk/monitorDONE';
$allowed_extensions = ['mp3', 'wav'];

// Get and sanitize the requested file
$file = isset($_GET['file']) ? $_GET['file'] : '';
$file = basename($file); // Strip directory components (prevent traversal)
$ext = strtolower(pathinfo($file, PATHINFO_EXTENSION));

// Validate
if (empty($file) || !in_array($ext, $allowed_extensions)) {
    http_response_code(400);
    die('Invalid request');
}

$filepath = $recording_base . '/' . $file;

if (!file_exists($filepath)) {
    http_response_code(404);
    die('Recording not found');
}

// If this is a streaming request (from the audio element), serve the file
if (isset($_GET['stream'])) {
    $size = filesize($filepath);
    $mime = ($ext === 'mp3') ? 'audio/mpeg' : 'audio/wav';

    // Handle byte-range requests (required for seeking)
    if (isset($_SERVER['HTTP_RANGE'])) {
        $range = $_SERVER['HTTP_RANGE'];
        preg_match('/bytes=(\d+)-(\d*)/', $range, $matches);
        $start = intval($matches[1]);
        $end = isset($matches[2]) && $matches[2] !== '' ? intval($matches[2]) : $size - 1;
        $length = $end - $start + 1;

        header('HTTP/1.1 206 Partial Content');
        header("Content-Range: bytes $start-$end/$size");
        header("Content-Length: $length");
        header("Content-Type: $mime");
        header('Accept-Ranges: bytes');
        header('Cache-Control: no-cache, no-store');

        $fp = fopen($filepath, 'rb');
        fseek($fp, $start);
        echo fread($fp, $length);
        fclose($fp);
        exit;
    }

    // Full file request
    header("Content-Type: $mime");
    header("Content-Length: $size");
    header('Accept-Ranges: bytes');
    header('Cache-Control: no-cache, no-store');
    readfile($filepath);
    exit;
}

// Render the HTML5 player page
$stream_url = '?file=' . urlencode($file) . '&stream=1';
?>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Recording Player</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }

        body {
            background: #1a1a2e;
            color: #e0e0e0;
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
            display: flex;
            justify-content: center;
            align-items: center;
            min-height: 100vh;
        }

        .player-container {
            background: #16213e;
            border-radius: 12px;
            padding: 40px;
            box-shadow: 0 8px 32px rgba(0, 0, 0, 0.4);
            max-width: 600px;
            width: 90%;
        }

        .player-header {
            text-align: center;
            margin-bottom: 30px;
        }

        .player-header h1 {
            font-size: 18px;
            font-weight: 500;
            color: #a0a0c0;
            margin-bottom: 8px;
        }

        .player-header .filename {
            font-size: 13px;
            color: #6a6a8a;
            word-break: break-all;
        }

        audio {
            width: 100%;
            margin: 20px 0;
            outline: none;
            border-radius: 8px;
        }

        /* Style the audio element for dark theme (WebKit browsers) */
        audio::-webkit-media-controls-panel {
            background: #0f3460;
        }

        audio::-webkit-media-controls-current-time-display,
        audio::-webkit-media-controls-time-remaining-display {
            color: #e0e0e0;
        }

        .player-footer {
            text-align: center;
            margin-top: 20px;
            font-size: 12px;
            color: #4a4a6a;
        }

        /* Disable right-click context menu on audio */
        audio { -webkit-user-select: none; user-select: none; }
    </style>
</head>
<body>
    <div class="player-container">
        <div class="player-header">
            <h1>Call Recording</h1>
            <div class="filename"><?php echo htmlspecialchars($file); ?></div>
        </div>

        <audio controls controlsList="nodownload" preload="metadata">
            <source src="<?php echo htmlspecialchars($stream_url); ?>"
                    type="<?php echo ($ext === 'mp3') ? 'audio/mpeg' : 'audio/wav'; ?>">
            Your browser does not support audio playback.
        </audio>

        <div class="player-footer">
            Playback only &mdash; recording cannot be downloaded.
        </div>
    </div>

    <script>
        // Disable right-click on audio element
        document.querySelector('audio').addEventListener('contextmenu', function(e) {
            e.preventDefault();
        });
    </script>
</body>
</html>
