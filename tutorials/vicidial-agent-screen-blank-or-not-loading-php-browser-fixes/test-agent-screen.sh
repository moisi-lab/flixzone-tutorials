#!/bin/bash
# Simulate a browser request to the agent screen with curl.
# If you see HTML content, PHP is executing. If blank, PHP is failing.

# First, get a session cookie
COOKIE=$(curl -s -c /tmp/cookie.txt \
  -d "user=testuser&pass=testpass&login=Login" \
  http://YOUR_VICIDIAL_IP/vicidial/admin.php | grep -o "PHPSESSID=[^;]*")

# Then request the agent screen
curl -s -b /tmp/cookie.txt \
  -H "X-Requested-With: XMLHttpRequest" \
  "http://YOUR_VICIDIAL_IP/agc/vicidial.php" | head -100

# Test AJAX endpoint
curl -s -b /tmp/cookie.txt \
  "http://YOUR_VICIDIAL_IP/agc/vicidial_ajax.php?function=getUserStatus" | head -50
