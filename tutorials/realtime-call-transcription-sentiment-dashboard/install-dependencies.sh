# System packages
apt update
apt install -y python3-pip python3-venv redis-server ffmpeg inotify-tools

# Start and enable Redis
systemctl enable --now redis-server

# Verify Redis
redis-cli ping
# Should return: PONG

# Create project directory
mkdir -p /opt/call-monitor
cd /opt/call-monitor

# Python virtual environment
python3 -m venv venv
source venv/bin/activate

# Core Python dependencies
pip install \
    faster-whisper==1.1.1 \
    fastapi==0.115.6 \
    uvicorn[standard]==0.34.0 \
    websockets==14.1 \
    redis==5.2.1 \
    httpx==0.28.1 \
    vaderSentiment==3.3.2 \
    textblob==0.18.0 \
    pydantic==2.10.3 \
    numpy==2.2.1 \
    python-multipart==0.0.20

# Optional: Deepgram SDK (if using cloud transcription)
pip install deepgram-sdk==3.9.0

# Optional: Transformers for advanced sentiment (requires more RAM)
# pip install transformers==4.47.1 torch==2.5.1

# Download TextBlob corpora
python3 -m textblob.download_corpora
