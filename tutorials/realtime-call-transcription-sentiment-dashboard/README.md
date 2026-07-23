# Tutorial 39: Real-Time Call Transcription & Sentiment Dashboard

Code companion for [the tutorial](https://flixzone.icu/tutorials/realtime-call-transcription-sentiment-dashboard/).

| File | What it does |
|---|---|
| `install-dependencies.sh` | Install system packages, Python venv, and pip dependencies |
| `dialplan-audiosocket.conf` | Asterisk dialplan for Method 1: AudioSocket live audio tap |
| `dialplan-eagi.conf` | Asterisk dialplan for Method 2: EAGI audio capture |
| `dialplan-chanspy.conf` | Asterisk dialplan for Method 4: ChanSpy + Local channel tap |
| `audio_capture.py` | AudioSocket TCP receiver — one connection per active call |
| `eagi_capture.py` | EAGI script reading call audio from file descriptor 3 |
| `file_watcher.py` | inotify watcher transcribing MixMonitor recordings as they grow (Method 3) |
| `chanspy-ami-start.py` | Start ChanSpy-based transcription for a channel via AMI |
| `config.py` | Central configuration (audio, transcription, sentiment, Redis, server) |
| `transcription_service.py` | Chunked real-time transcription with Faster-Whisper or Deepgram |
| `audio_utils.py` | Audio format conversion + stereo speaker diarization helper |
| `sentiment_service.py` | VADER/TextBlob/transformer sentiment scoring and keyword detection |
| `redis_broker.py` | Redis pub/sub + Streams wrapper connecting all components |
| `redis-production.conf` | Recommended redis.conf settings for production |
| `test_broker.py` | Quick pub/sub smoke test for the broker |
| `websocket_server.py` | FastAPI WebSocket/REST server feeding the dashboard |
| `static/dashboard.html` | Single-file browser dashboard (live transcripts, sentiment, alerts) |
| `alert_manager.py` | Alert rules with escalation: dashboard, email, Slack, AMI call |
| `main_transcription.py` | Entry point: AudioSocket server + transcription engine |
| `main_sentiment.py` | Entry point: sentiment service + alert manager |
| `call-transcription.service` | systemd unit for the transcription service |
| `call-sentiment.service` | systemd unit for sentiment + alerts |
| `call-dashboard.service` | systemd unit for the WebSocket dashboard |
| `nginx-call-monitor.conf` | Nginx reverse proxy with WebSocket upgrade headers |
| `healthcheck.sh` | Verify all services are running (cron-friendly) |
| `diagnose.sh` | One-shot diagnostic: services, ports, Redis, recent errors |
| `vicidial_integration.py` | Enrich transcripts with ViciDial agent/campaign data + recording URLs |
