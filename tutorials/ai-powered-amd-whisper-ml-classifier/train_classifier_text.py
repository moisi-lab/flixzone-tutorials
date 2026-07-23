#!/usr/bin/env python3
"""
train_classifier_text.py
Option A: Text-only AMD classifier using TF-IDF + LogisticRegression.
Simple, fast, ~90% accuracy.
"""

import os
import pandas as pd
import numpy as np
from sklearn.model_selection import cross_val_score, StratifiedKFold, train_test_split
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import (
    classification_report, confusion_matrix,
    precision_score, recall_score, f1_score
)
from sklearn.pipeline import Pipeline
import joblib

FEATURES_PATH = '/opt/amd-service/data/features/amd_features.csv'
MODEL_DIR = '/opt/amd-service/models'


def main():
    os.makedirs(MODEL_DIR, exist_ok=True)

    # Load features
    print("Loading feature data...")
    df = pd.read_csv(FEATURES_PATH)
    print(f"Total samples: {len(df)}")
    print(f"Class distribution:\n{df['label'].value_counts()}")

    # Prepare data
    X_text = df['transcript'].fillna('').values
    y = df['label_numeric'].values  # 0=human, 1=machine

    # Split train/test
    X_train, X_test, y_train, y_test = train_test_split(
        X_text, y, test_size=0.2, random_state=42, stratify=y
    )

    print(f"\nTrain: {len(X_train)} samples")
    print(f"Test:  {len(X_test)} samples")

    # Build pipeline
    pipeline = Pipeline([
        ('tfidf', TfidfVectorizer(
            max_features=5000,
            ngram_range=(1, 3),       # Unigrams, bigrams, trigrams
            min_df=2,                  # Must appear in at least 2 documents
            max_df=0.95,               # Ignore terms in >95% of documents
            sublinear_tf=True,         # Apply log normalization
            strip_accents='unicode',
            lowercase=True,
        )),
        ('clf', LogisticRegression(
            C=1.0,
            class_weight='balanced',   # Handle class imbalance
            max_iter=1000,
            random_state=42,
        )),
    ])

    # Cross-validation
    print("\nRunning 5-fold cross-validation...")
    cv = StratifiedKFold(n_splits=5, shuffle=True, random_state=42)
    cv_scores = cross_val_score(pipeline, X_train, y_train, cv=cv, scoring='f1')
    print(f"CV F1 scores: {cv_scores}")
    print(f"Mean F1: {cv_scores.mean():.4f} (+/- {cv_scores.std() * 2:.4f})")

    # Train final model
    print("\nTraining final model...")
    pipeline.fit(X_train, y_train)

    # Evaluate on test set
    y_pred = pipeline.predict(X_test)
    y_prob = pipeline.predict_proba(X_test)[:, 1]

    print("\n" + "=" * 60)
    print("TEST SET RESULTS")
    print("=" * 60)
    print(classification_report(
        y_test, y_pred, target_names=['HUMAN', 'MACHINE']
    ))

    cm = confusion_matrix(y_test, y_pred)
    print(f"Confusion Matrix:")
    print(f"                Predicted")
    print(f"                HUMAN  MACHINE")
    print(f"  Actual HUMAN   {cm[0][0]:5d}  {cm[0][1]:5d}")
    print(f"  Actual MACHINE {cm[1][0]:5d}  {cm[1][1]:5d}")

    # AMD-specific metrics
    false_positive_rate = cm[0][1] / (cm[0][0] + cm[0][1])  # Humans classified as machines
    false_negative_rate = cm[1][0] / (cm[1][0] + cm[1][1])  # Machines classified as humans
    print(f"\nFalse Positive Rate (humans hung up on): {false_positive_rate:.2%}")
    print(f"False Negative Rate (machines sent to agent): {false_negative_rate:.2%}")

    # Save model
    model_path = os.path.join(MODEL_DIR, 'amd_text_pipeline.joblib')
    joblib.dump(pipeline, model_path)
    print(f"\nModel saved to {model_path}")

    # Test with example phrases
    print("\n" + "=" * 60)
    print("EXAMPLE PREDICTIONS")
    print("=" * 60)
    test_phrases = [
        "Hello?",
        "Yes?",
        "Hi, who's this?",
        "Good morning, how can I help you?",
        "Hi you've reached John Smith. I'm not available right now. Please leave a message after the tone.",
        "The person you are calling is not available. Please leave a message.",
        "Thank you for calling. Our office hours are Monday through Friday.",
        "",  # Empty/silence
        "Yeah what do you want?",
        "The number you have dialed is not in service.",
    ]

    for phrase in test_phrases:
        pred = pipeline.predict([phrase])[0]
        prob = pipeline.predict_proba([phrase])[0]
        label = 'HUMAN' if pred == 0 else 'MACHINE'
        confidence = max(prob)
        print(f"  [{label} {confidence:.0%}] \"{phrase}\"")


if __name__ == '__main__':
    main()
