<?php
// ViciDial Web Voicemail Interface
// Install as: /var/www/html/vicidial/voicemail.php
session_start();

// Verify agent is logged in
if (!isset($_SESSION['user_id'])) {
    header("Location: index.php");
    exit;
}

$user_id = $_SESSION['user_id'];
$user_extension = $_SESSION['extension'];

// Database connection
$db = new mysqli("localhost", "DBUSER", "DBPASS", "asterisk");
if ($db->connect_error) {
    die("Database connection failed: " . $db->connect_error);
}

// Retrieve voicemail boxes for user
$query = "SELECT vm_ext, vm_email FROM vicidial_voicemail_map WHERE user_id = ?";
$stmt = $db->prepare($query);
$stmt->bind_param("i", $user_id);
$stmt->execute();
$result = $stmt->get_result();

?>
<!DOCTYPE html>
<html>
<head>
    <title>Voicemail Manager</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; }
        .vm-box { border: 1px solid #ccc; padding: 10px; margin: 10px 0; }
        .controls { margin: 10px 0; }
        button { padding: 8px 15px; cursor: pointer; }
    </style>
</head>
<body>
    <h2>Voicemail Manager</h2>

    <?php
    if ($result->num_rows > 0) {
        while ($row = $result->fetch_assoc()) {
            ?>
            <div class="vm-box">
                <h3>Extension <?php echo htmlspecialchars($row['vm_ext']); ?></h3>
                <p>Email: <?php echo htmlspecialchars($row['vm_email']); ?></p>
                <div class="controls">
                    <button onclick="accessVoicemail('<?php echo $row['vm_ext']; ?>')">
                        Access Voicemail
                    </button>
                    <button onclick="recordGreeting('<?php echo $row['vm_ext']; ?>')">
                        Record Greeting
                    </button>
                </div>
            </div>
            <?php
        }
    } else {
        echo "<p>No voicemail boxes configured for your account.</p>";
    }
    ?>

    <script>
    function accessVoicemail(ext) {
        // Trigger Asterisk originate call to VoiceMailMain
        fetch('voicemail-api.php', {
            method: 'POST',
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: 'action=access&ext=' + encodeURIComponent(ext)
        })
        .then(response => response.json())
        .then(data => {
            if (data.success) {
                alert('Voicemail dialing to ' + ext);
            } else {
                alert('Error: ' + data.message);
            }
        });
    }

    function recordGreeting(ext) {
        if (confirm('Record temporary greeting for ' + ext + '?')) {
            fetch('voicemail-api.php', {
                method: 'POST',
                headers: {'Content-Type': 'application/x-www-form-urlencoded'},
                body: 'action=greeting&ext=' + encodeURIComponent(ext)
            })
            .then(response => response.json())
            .then(data => {
                alert(data.message);
            });
        }
    }
    </script>
</body>
</html>
