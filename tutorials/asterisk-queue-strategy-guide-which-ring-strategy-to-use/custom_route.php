<?php
// /var/lib/asterisk/agi-bin/custom_route.php
// Custom AGI routing when built-in strategies don't fit.
// Call from extensions-vicidial.conf:
//   exten => 300,1,AGI(custom_route.php,inbound_queue)
//   exten => 300,n,Queue(inbound_queue,t)

$agi = new AGI();
$queue = $agi->request['agi_arg_1'];

// Fetch agents ordered by custom logic
$mysqli = new mysqli('localhost', 'root', 'password', 'asterisk');

$result = $mysqli->query("
  SELECT user_extension
  FROM vicidial_users
  WHERE active = 'Y'
    AND user_group = '$queue'
  ORDER BY calls_today ASC
  LIMIT 1
");

$row = $result->fetch_assoc();
$target = $row['user_extension'];

// Route call to chosen agent
$agi->exec('Dial', "SIP/$target");
?>
