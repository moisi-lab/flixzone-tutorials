# Automated Job Scraper with AI Filtering & Email Digest

Code companion for [the tutorial](https://flixzone.icu/tutorials/job-scraper-ai-filtering-email-digest/).

| File | What it does |
|------|--------------|
| scraper.py | Main pipeline: 5 job-board scrapers, Claude AI scoring, HTML digest generation, Resend email send |
| schema.py | SQLite schema (jobs, scrape_runs, email_sends) and database initialization |
| config.py | Configuration template: API keys, email addresses, proxy, target skills |
| user-agents.txt | Pool of real browser user-agent strings for rotation |
| requirements.txt | Python dependencies |
| job-scraper.service | systemd oneshot service unit with resource limits |
| job-scraper.timer | systemd timer: daily 08:00 run with randomized delay |
| quick-start.sh | Setup checklist: directories, dependencies, config, systemd install |
| diagnostics.sql | Monitoring queries: per-source stats, run history, score tuning, score decay |
