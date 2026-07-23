# Asterisk 'All Circuits Busy' Error — SIP Channel Exhaustion Fix

Code companion for [the tutorial](https://flixzone.icu/tutorials/asterisk-all-circuits-busy-error-sip-channel-exhaustion-fix/).

|File|What it does|
|----|------------|
|sip-vicidial-general.conf|Global SIP settings: default maxchannels, thread count, RTP range, expiry timers, session timers|
|carrier-peer.conf|Carrier trunk peer with an explicit maxchannels limit and qualify settings|
|multi-carrier-limits.conf|Example of three carriers with different per-peer channel limits|
|extensions-call-timeouts.conf|Dialplan timeouts (absolute/connect/response) that prevent zombie calls holding channels|
|extensions-inbound-queue.conf|Inbound DID routed into a queue so floods don't consume every channel|
|queues.conf|The inbound_queue definition with round-robin memory strategy and agent members|
|check_asterisk_channels.sh|Cron script: emails at 90% channel usage, gracefully restarts Asterisk at 95%|
|limits.conf|/etc/security/limits.conf entries raising Asterisk file-descriptor/process limits to 65536|
|check-active-calls.sql|Active-call counts, per-carrier usage breakdown, and campaign-to-carrier reassignment|
|qos-sip-priority.sh|tc commands that prioritize SIP (port 5060) traffic on the network interface|
