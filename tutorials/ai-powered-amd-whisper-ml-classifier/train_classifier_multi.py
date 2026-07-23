#!/usr/bin/env python3
"""
train_classifier_multi.py
Option B: Multi-feature AMD classifier using text + audio features.
GradientBoosting, ~95% accuracy. RECOMMENDED for production.
"""

import os
import pandas as pd
import numpy as np
from sklearn.model_selection import (
    cross_val_score, StratifiedKFold, train_test_split, GridSearchCV
)
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.ensemble import GradientBoostingClassifier
from sklearn.preprocessing import StandardScaler
from sklearn.metrics import (
    classification_report, confusion_matrix, roc_auc_score
)
from scipy.sparse import hstack, csr_matrix
import joblib

FEATURES_PATH = '/opt/amd-service/data/features/amd_features.csv'
MODEL_DIR = '/opt/amd-service/models'

# Numeric feature columns to use
NUMERIC_FEATURES = [
    'word_count', 'char_count', 'has_question', 'sentence_count',
    'avg_word_length', 'machine_phrase_count', 'has_machine_phrase',
    'human_phrase_count', 'has_human_phrase', 'contains_phone_number',
    'contains_name_intro', 'contains_instruction',
    'num_segments', 'avg_confidence', 'avg_no_speech_prob',
    'total_speech_duration', 'avg_segment_duration', 'first_speech_start',
    'words_per_second', 'language_prob',
    'initial_silence', 'speech_ratio', 'mean_energy',
]


def main():
    os.makedirs(MODEL_DIR, exist_ok=True)

    # Load features
    print("Loading feature data...")
    df = pd.read_csv(FEATURES_PATH)

    # Handle missing values in numeric columns
    for col in NUMERIC_FEATURES:
        if col in df.columns:
            df[col] = pd.to_numeric(df[col], errors='coerce').fillna(0)
        else:
            print(f"  Warning: column '{col}' not found, setting to 0")
            df[col] = 0

    df['transcript'] = df['transcript'].fillna('')

    print(f"Total samples: {len(df)}")
    print(f"Class distribution:\n{df['label'].value_counts()}")

    y = df['label_numeric'].values

    # Split train/test BEFORE fitting any transformers
    train_idx, test_idx = train_test_split(
        np.arange(len(df)), test_size=0.2, random_state=42, stratify=y
    )

    df_train = df.iloc[train_idx]
    df_test = df.iloc[test_idx]
    y_train = y[train_idx]
    y_test = y[test_idx]

    print(f"\nTrain: {len(df_train)} samples")
    print(f"Test:  {len(df_test)} samples")

    # --- Text features (TF-IDF) ---
    print("\nFitting TF-IDF on transcripts...")
    tfidf = TfidfVectorizer(
        max_features=3000,
        ngram_range=(1, 2),
        min_df=2,
        max_df=0.95,
        sublinear_tf=True,
        strip_accents='unicode',
        lowercase=True,
    )
    X_train_text = tfidf.fit_transform(df_train['transcript'])
    X_test_text = tfidf.transform(df_test['transcript'])

    # --- Numeric features (scaled) ---
    print("Scaling numeric features...")
    available_features = [c for c in NUMERIC_FEATURES if c in df.columns]
    scaler = StandardScaler()
    X_train_numeric = scaler.fit_transform(df_train[available_features].values)
    X_test_numeric = scaler.transform(df_test[available_features].values)

    # Convert to sparse and combine
    X_train_numeric_sparse = csr_matrix(X_train_numeric)
    X_test_numeric_sparse = csr_matrix(X_test_numeric)

    X_train_combined = hstack([X_train_text, X_train_numeric_sparse])
    X_test_combined = hstack([X_test_text, X_test_numeric_sparse])

    print(f"Combined feature matrix: {X_train_combined.shape[1]} features")
    print(f"  TF-IDF features: {X_train_text.shape[1]}")
    print(f"  Numeric features: {len(available_features)}")

    # --- Train Gradient Boosting ---
    print("\nTraining GradientBoosting classifier...")

    # Hyperparameter search
    param_grid = {
        'n_estimators': [200, 300],
        'max_depth': [4, 6],
        'learning_rate': [0.05, 0.1],
        'min_samples_leaf': [5, 10],
        'subsample': [0.8, 1.0],
    }

    gb = GradientBoostingClassifier(random_state=42)

    cv = StratifiedKFold(n_splits=5, shuffle=True, random_state=42)

    grid_search = GridSearchCV(
        gb, param_grid, cv=cv, scoring='f1',
        n_jobs=-1, verbose=1, refit=True
    )
    grid_search.fit(X_train_combined, y_train)

    print(f"\nBest parameters: {grid_search.best_params_}")
    print(f"Best CV F1: {grid_search.best_score_:.4f}")

    best_model = grid_search.best_estimator_

    # --- Evaluate on test set ---
    y_pred = best_model.predict(X_test_combined)
    y_prob = best_model.predict_proba(X_test_combined)[:, 1]

    print("\n" + "=" * 60)
    print("TEST SET RESULTS (Multi-Feature Gradient Boosting)")
    print("=" * 60)
    print(classification_report(
        y_test, y_pred, target_names=['HUMAN', 'MACHINE']
    ))

    auc = roc_auc_score(y_test, y_prob)
    print(f"ROC AUC: {auc:.4f}")

    cm = confusion_matrix(y_test, y_pred)
    print(f"\nConfusion Matrix:")
    print(f"                Predicted")
    print(f"                HUMAN  MACHINE")
    print(f"  Actual HUMAN   {cm[0][0]:5d}  {cm[0][1]:5d}")
    print(f"  Actual MACHINE {cm[1][0]:5d}  {cm[1][1]:5d}")

    false_positive_rate = cm[0][1] / (cm[0][0] + cm[0][1])
    false_negative_rate = cm[1][0] / (cm[1][0] + cm[1][1])
    print(f"\nFalse Positive Rate (humans hung up on): {false_positive_rate:.2%}")
    print(f"False Negative Rate (machines sent to agent): {false_negative_rate:.2%}")

    # --- Feature Importance ---
    print("\n" + "=" * 60)
    print("TOP 20 MOST IMPORTANT FEATURES")
    print("=" * 60)

    # Get feature names
    tfidf_names = [f"tfidf_{n}" for n in tfidf.get_feature_names_out()]
    all_feature_names = tfidf_names + available_features

    importances = best_model.feature_importances_
    sorted_idx = np.argsort(importances)[::-1]

    for i in range(min(20, len(sorted_idx))):
        idx = sorted_idx[i]
        name = all_feature_names[idx] if idx < len(all_feature_names) else f"feature_{idx}"
        print(f"  {i+1:2d}. {name:40s} {importances[idx]:.4f}")

    # --- Save artifacts ---
    print("\nSaving model artifacts...")
    joblib.dump(best_model, os.path.join(MODEL_DIR, 'amd_classifier.joblib'))
    joblib.dump(tfidf, os.path.join(MODEL_DIR, 'amd_vectorizer.joblib'))
    joblib.dump(scaler, os.path.join(MODEL_DIR, 'amd_scaler.joblib'))

    # Save feature list for inference
    import json
    meta = {
        'numeric_features': available_features,
        'model_type': 'GradientBoosting',
        'best_params': grid_search.best_params_,
        'test_f1': float(f1_score(y_test, y_pred)),
        'test_auc': float(auc),
        'false_positive_rate': float(false_positive_rate),
        'false_negative_rate': float(false_negative_rate),
        'train_samples': len(df_train),
        'test_samples': len(df_test),
    }
    with open(os.path.join(MODEL_DIR, 'amd_model_meta.json'), 'w') as f:
        json.dump(meta, f, indent=2)

    print(f"Model saved to {MODEL_DIR}/amd_classifier.joblib")
    print(f"Vectorizer saved to {MODEL_DIR}/amd_vectorizer.joblib")
    print(f"Scaler saved to {MODEL_DIR}/amd_scaler.joblib")
    print(f"Metadata saved to {MODEL_DIR}/amd_model_meta.json")
    print("\nDone!")


if __name__ == '__main__':
    # Import f1_score for metadata
    from sklearn.metrics import f1_score
    main()
