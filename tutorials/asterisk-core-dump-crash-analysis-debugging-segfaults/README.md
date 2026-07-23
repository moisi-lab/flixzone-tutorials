# Asterisk Core Dump & Crash Analysis — Debugging Segfaults

Code companion for [the tutorial](https://flixzone.icu/tutorials/asterisk-core-dump-crash-analysis-debugging-segfaults/).

| File | What it does |
|------|--------------|
| limits-core-dumps.conf | /etc/security/limits.conf additions allowing the asterisk user unlimited core dumps and 65k file descriptors |
| sysctl-core-pattern.conf | /etc/sysctl.conf kernel settings that write core files to /var/spool/asterisk with name/PID/timestamp |
| asterisk-debug-options.conf | asterisk.conf [options] block enabling dumpcore, debug/verbose logging and lock testing |
| extensions-test.conf | Test dialplan context for safely triggering a crash scenario |
| save_core_dump.sh | Archives a core file with the binary, modules, configs and logs, plus a quick backtrace |
| asterisk-crash-monitor.sh | Watches for new core files, extracts backtraces, emails alerts, and restarts Asterisk if it died |
| asterisk-crash-monitor.service | systemd unit that keeps the crash monitor running |
| extract_backtrace.sh | Batch GDB run producing a full all-threads backtrace from a core file |
| agi-error-handling-template.sh | Error-handling skeleton for custom AGI scripts (traps + safe hangup) |
