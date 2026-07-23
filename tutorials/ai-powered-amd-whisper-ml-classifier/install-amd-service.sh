# Create directory and virtual environment
mkdir -p /opt/amd-service/{models,logs}
cd /opt/amd-service
python3.11 -m venv venv
source venv/bin/activate

# Install dependencies
pip install -r requirements.txt

# Copy your trained model files (from Section 7)
cp /path/to/amd_classifier.pkl models/
cp /path/to/feature_scaler.pkl models/

# Start the service
systemctl daemon-reload
systemctl enable amd-service
systemctl start amd-service
systemctl status amd-service

# Verify it is running
curl http://localhost:8090/health
