#!/bin/bash
# Trunk health check for monitoring systems (Nagios, Zabbix, etc.)
check_sip_qualify() {
  local trunk=$1
  asterisk -rx "sip show peers" | grep -q "$trunk.*OK"
}

check_sip_qualify mytrunksip && echo "OK" || echo "CRITICAL"
