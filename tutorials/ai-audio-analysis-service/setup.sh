#!/bin/bash
# setup.sh — Install prerequisites and set up the audio analysis service
# (collected setup commands from the tutorial)
set -e

# ── System packages ──
sudo apt update
sudo apt install -y python3.12 python3.12-venv python3.12-dev \
    sox libsox-fmt-all ffmpeg git

# ── Directory structure ──
mkdir -p /opt/audio-analysis/{tmp,NISQA}
cd /opt/audio-analysis

# ── Python virtual environment ──
python3.12 -m venv /opt/audio-analysis/venv
source /opt/audio-analysis/venv/bin/activate

pip install --upgrade pip
pip install \
    fastapi \
    uvicorn[standard] \
    torch \
    torchaudio \
    numpy \
    pandas \
    soundfile \
    requests \
    PyYAML \
    tqdm \
    anthropic

# CPU-only PyTorch alternative (saves ~1.5 GB):
# pip install torch torchaudio --index-url https://download.pytorch.org/whl/cpu

# pymysql is only needed for the /ask endpoint
pip install pymysql

# ── Clone NISQA (pre-trained weights included under NISQA/weights/) ──
cd /opt/audio-analysis
git clone https://github.com/gabrielmittag/NISQA.git

# ── Anthropic API key ──
echo "YOUR_ANTHROPIC_API_KEY" > /opt/audio-analysis/.api_key
chmod 600 /opt/audio-analysis/.api_key

# ── Deploy and start the systemd service ──
# cp audio-analysis.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable audio-analysis
sudo systemctl start audio-analysis

# ── Periodic temp cleanup: files older than 1 hour ──
echo "0 * * * * find /opt/audio-analysis/tmp -type f -mmin +60 -delete" \
    | crontab -
