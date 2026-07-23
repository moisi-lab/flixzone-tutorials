<?php
// Voicemail API for originating calls
// Install as: /var/www/html/vicidial/voicemail-api.php
session_start();

if (!isset($_SESSION['user_id'])) {
    http_response_code(401);
    echo json_encode(['success' => false, 'message' => 'Unauthorized']);
    exit;
}

$action = $_POST['action'] ?? '';
$ext = preg_replace('/[^0-9]/', '', $_POST['ext'] ?? '');

if (empty($ext)) {
    echo json_encode(['success' => false, 'message' => 'Invalid extension']);
    exit;
}

// Use Asterisk Manager Interface or AGI to originate call
$user_ext = $_SESSION['extension'];
$priority = ($action === 'greeting') ? 't' : 'u';

// Option 1: Use Asterisk Manager (requires AMI configuration)
$socket = fsockopen('localhost', 5038, $errno, $errstr, 2);
if (!$socket) {
    echo json_encode(['success' => false, 'message' => 'Cannot connect to Asterisk']);
    exit;
}

fwrite($socket, "Action: Login\r\nUsername: admin\r\nSecret: your_ami_secret\r\n\r\n");
fgets($socket, 1024);

$cmd = "Action: Originate\r\n"
     . "Channel: SIP/$user_ext\r\n"
     . "Context: vicidial-agents\r\n"
     . "Exten: $ext\r\n"
     . "Priority: 1\r\n"
     . "Async: true\r\n\r\n";

fwrite($socket, $cmd);
$response = fgets($socket, 1024);

fwrite($socket, "Action: Logoff\r\n\r\n");
fclose($socket);

echo json_encode(['success' => true, 'message' => 'Voicemail access initiated']);
