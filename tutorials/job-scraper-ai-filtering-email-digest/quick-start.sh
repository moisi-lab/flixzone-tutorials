#!/bin/bash
# Quick start checklist for the job scraper

# 1. Create project directory
mkdir -p /opt/job-scraper/{templates,data,logs}

# 2. Install dependencies
pip install requests beautifulsoup4 lxml feedparser

# 3. Create user-agents.txt (copy from the section above)
nano /opt/job-scraper/user-agents.txt

# 4. Copy and edit config
cp config.py.template /opt/job-scraper/config.py
nano /opt/job-scraper/config.py  # Fill in API keys

# 5. Copy scraper.py
cp scraper.py /opt/job-scraper/scraper.py

# 6. Initialize database
cd /opt/job-scraper && python3 -c "from scraper import *; init_db()"

# 7. Test run
python3 /opt/job-scraper/scraper.py

# 8. Install systemd units
cp job-scraper.service /etc/systemd/system/
cp job-scraper.timer /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now job-scraper.timer

# 9. Verify
systemctl list-timers | grep job-scraper
