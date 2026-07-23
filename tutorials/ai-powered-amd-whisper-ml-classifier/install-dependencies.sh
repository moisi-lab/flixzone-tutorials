# System dependencies
apt-get update && apt-get install -y \
    python3.11 python3.11-venv python3.11-dev \
    ffmpeg sox libsox-dev \
    build-essential git curl

# Create project directory
mkdir -p /opt/amd-service
cd /opt/amd-service

# Python virtual environment
python3.11 -m venv venv
source venv/bin/activate

# Core dependencies
pip install --upgrade pip
pip install \
    fastapi==0.115.6 \
    uvicorn[standard]==0.34.0 \
    faster-whisper==1.1.0 \
    scikit-learn==1.6.1 \
    numpy==2.2.2 \
    pandas==2.2.3 \
    joblib==1.4.2 \
    python-multipart==0.0.20 \
    pydub==0.25.1 \
    prometheus-client==0.21.1 \
    httpx==0.28.1 \
    aiofiles==24.1.0

# Optional: PyTorch for DistilBERT classifier (Option C)
# pip install torch==2.5.1 transformers==4.48.1 --index-url https://download.pytorch.org/whl/cpu

# Optional: GPU support for faster-whisper
# pip install nvidia-cublas-cu12 nvidia-cudnn-cu12

# Download whisper models (choose based on your hardware)
python3 -c "
from faster_whisper import WhisperModel
# Use 'tiny' for fastest AMD (39M params, ~1s inference on CPU)
# Use 'base' for better accuracy (74M params, ~2s inference on CPU)
# Use 'small' for best accuracy (244M params, ~5s inference on CPU)
model = WhisperModel('base', device='cpu', compute_type='int8')
print('Model downloaded and ready')
"
