"""Configuration for Job Scraper.
Copy this file to config.py and fill in your credentials."""

# Anthropic API (for Claude AI scoring)
ANTHROPIC_API_KEY = "sk-ant-api03-YOUR_KEY_HERE"

# Resend (for email delivery)
RESEND_API_KEY = "re_YOUR_KEY_HERE"
EMAIL_FROM = "jobs@yourdomain.com"
EMAIL_TO = "you@example.com"

# Residential proxy (for LinkedIn)
PROXY_HOST = "proxy.example.com"
PROXY_PORT = "10000"
PROXY_USER = "your_username"
PROXY_PASS = "your_password"

# Target skills (ordered by priority)
TARGET_SKILLS = [
    "Python", "DevOps", "VoIP", "Asterisk", "SIP",
    "Linux", "Docker", "Kubernetes", "Terraform",
    "PostgreSQL", "MySQL", "FastAPI", "Django",
    "AWS", "GCP", "CI/CD", "Ansible", "Prometheus",
    "Grafana", "Networking", "SRE", "Platform Engineering",
]

# Scoring threshold (only email jobs scoring >= this)
SCORE_THRESHOLD = 3.0

# Database path
DB_PATH = "/opt/job-scraper/data/jobs.db"

# Log path
LOG_PATH = "/opt/job-scraper/logs/scraper.log"
