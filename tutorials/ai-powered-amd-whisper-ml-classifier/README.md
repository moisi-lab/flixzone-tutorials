# Tutorial 40: AI-Powered Answering Machine Detection — Whisper + ML Classifier

Code companion for [the tutorial](https://flixzone.icu/tutorials/ai-powered-amd-whisper-ml-classifier/).

| File | What it does |
|---|---|
| `install-dependencies.sh` | Install system packages, Python deps, and pre-download Whisper models |
| `find-training-calls.sql` | Query ViciDial for calls with known human/machine outcomes |
| `collect_training_data.py` | Extract the first 5 seconds from ViciDial recordings for training |
| `spot-check-labels.sh` | Listen to random labeled samples to verify labeling quality |
| `augment_data.py` | Augment training data with realistic audio variations |
| `extract_features.py` | Extract text (Whisper) and audio features from labeled clips |
| `train_classifier_text.py` | Option A: TF-IDF + LogisticRegression text-only classifier (~90%) |
| `train_classifier_multi.py` | Option B: GradientBoosting on text + audio features (~95%, recommended) |
| `train_classifier_bert.py` | Option C: fine-tuned DistilBERT (~97%, slower inference) |
| `config.py` | AMD service configuration via environment variables |
| `main.py` | FastAPI AMD microservice: /classify endpoint, Whisper + classifier, Prometheus metrics |
| `requirements.txt` | Python dependencies for the AMD service |
| `amd-service.service` | systemd unit for the AMD service |
| `install-amd-service.sh` | Create venv, install deps, enable and start the service |
| `amd_check.agi` | AGI script: record 4s of answered audio, POST to AMD service, route call |
| `amd_check_eagi.py` | EAGI variant: stream audio from fd 3 for lower latency |
| `extensions-custom.conf` | Dialplan contexts: ai-amd classification + voicemail drop routing |
| `create-amd-results-table.sql` | ai_amd_log table storing every prediction |
| `voicemail_drop.agi` | Beep detection + message playback when MACHINE detected |
| `prepare-vmdrop-recordings.sh` | Convert voicemail drop messages to Asterisk formats |
| `amd-accuracy-feedback.sql` | Compare AI predictions with agent dispositions |
| `accuracy_exporter.py` | Prometheus exporter publishing accuracy metrics from ai_amd_log |
| `ab-test-dialplan.conf` | Dialplan for 50/50 A/B test: AI AMD vs traditional AMD |
| `ab-test-compare.sql` | Compare A/B test group outcomes |
| `retrain.sh` | Monthly retraining pipeline (collect, extract, train, deploy) |
