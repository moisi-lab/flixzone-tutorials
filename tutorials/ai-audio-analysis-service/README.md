# Building an AI-Powered VoIP Call Quality Analysis Service

Code companion for [the tutorial](https://flixzone.icu/tutorials/ai-audio-analysis-service/).

| File | What it does |
|---|---|
| `service.py` | The full FastAPI application: SoX/FFmpeg stats, NISQA MOS scoring, Silero VAD, one-way audio detection, recording fetch, SQLite cache, and the `/analyze`, `/ai-analyze`, `/investigate`, `/ask` endpoints |
| `audio-analysis.service` | Systemd unit running the service with uvicorn on port 8084 |
| `audio-analysis-logrotate.conf` | Logrotate config for the service log (14-day rotation) |
| `batch_analyze.py` | CLI script to batch-analyze a list of recordings and print MOS statistics |
| `setup.sh` | Setup commands: apt packages, venv + pip installs, NISQA clone, API key, systemd enable, temp-cleanup cron |

Note: `service.py` is assembled from the tutorial's code sections; the small
`check_cache`/`save_to_cache`/`call_claude_admin` helpers are referenced but not
shown in the article, so minimal implementations are included and marked.
