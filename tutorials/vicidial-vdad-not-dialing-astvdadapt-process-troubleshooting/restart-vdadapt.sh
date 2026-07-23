#!/bin/bash
# Check and restart the AST_VDadapt dialing engine.

# Verify process status (expect one or more AST_VDadapt.pl processes)
ps aux | grep -i vdadapt | grep -v grep

# Restart the AST_VDadapt service:

# For systems with systemd
systemctl restart vicidial-astguiclient

# For older SysV init systems
/etc/init.d/vicidial-astguiclient restart

# Manual restart (if scripts don't work)
killall AST_VDadapt.pl
sleep 2
/usr/share/astguiclient/AST_VDadapt.pl &

# Check AST_VDadapt logs
tail -f /var/log/asterisk/messages | grep -i vdadapt
# Or the ViciDial-specific log directory:
# tail -f /var/log/vicidial/vdadapt.log
