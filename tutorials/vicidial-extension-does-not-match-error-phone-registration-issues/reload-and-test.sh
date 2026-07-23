#!/bin/bash
# Reload configuration
asterisk -rx "sip reload"
asterisk -rx "dialplan reload"

# Wait 2 seconds for phone to register
sleep 2

# Verify registration
asterisk -rx "sip show peer 6001"

# Check if registered
asterisk -rx "sip show peers" | grep 6001
