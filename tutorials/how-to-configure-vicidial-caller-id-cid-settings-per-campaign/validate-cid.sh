#!/bin/bash
# Simple CID format validation script (E.164-style US numbers)
validate_cid() {
    if [[ $1 =~ ^1[0-9]{10,14}$ ]] || [[ $1 =~ ^\+1[0-9]{10,14}$ ]]; then
        echo "Valid CID: $1"
        return 0
    else
        echo "Invalid CID format: $1"
        return 1
    fi
}

validate_cid "15551234567" && echo "OK" || echo "FAIL"
