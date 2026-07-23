#!/bin/bash
# /opt/amd-service/scripts/retrain.sh
# Run monthly: 0 2 1 * * /opt/amd-service/scripts/retrain.sh

set -e

cd /opt/amd-service
source venv/bin/activate

DATE=$(date +%Y%m%d)
BACKUP_DIR="models/archive/${DATE}"
mkdir -p "${BACKUP_DIR}"

echo "[$(date)] Starting monthly AMD model retraining..."

# 1. Back up current model
cp models/amd_classifier.pkl "${BACKUP_DIR}/"
cp models/feature_scaler.pkl "${BACKUP_DIR}/"

# 2. Export new labeled data from the last 30 days
python3 scripts/export_training_data.py \
    --days 30 \
    --output data/new_training_data.csv

# 3. Retrain model (combines existing + new data)
python3 scripts/train_classifier.py \
    --existing-data data/training_data.csv \
    --new-data data/new_training_data.csv \
    --output models/amd_classifier_new.pkl \
    --scaler models/feature_scaler_new.pkl

# 4. Evaluate new model against current model
python3 scripts/evaluate_model.py \
    --current models/amd_classifier.pkl \
    --new models/amd_classifier_new.pkl \
    --test-data data/test_data.csv \
    --report "${BACKUP_DIR}/comparison_report.txt"

# 5. Only deploy if new model is better
# (evaluate_model.py exits with code 0 if new model wins)
if [ $? -eq 0 ]; then
    echo "[$(date)] New model is better — deploying..."
    cp models/amd_classifier_new.pkl models/amd_classifier.pkl
    cp models/feature_scaler_new.pkl models/feature_scaler.pkl

    # Reload model in running service (no restart needed)
    curl -s -X POST http://localhost:8090/reload
    echo "[$(date)] Model reloaded successfully"
else
    echo "[$(date)] Current model is still better — keeping existing model"
fi

echo "[$(date)] Retraining complete"
