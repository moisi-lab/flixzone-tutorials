#!/usr/bin/env python3
"""
train_classifier_bert.py
Option C: Fine-tuned DistilBERT for AMD classification.
~97% accuracy, requires PyTorch. Slower inference (~50ms vs ~5ms).
"""

import os
import pandas as pd
import numpy as np
import torch
from torch.utils.data import Dataset, DataLoader
from transformers import (
    DistilBertTokenizer, DistilBertForSequenceClassification,
    AdamW, get_linear_schedule_with_warmup
)
from sklearn.model_selection import train_test_split
from sklearn.metrics import classification_report, confusion_matrix
import json

FEATURES_PATH = '/opt/amd-service/data/features/amd_features.csv'
MODEL_DIR = '/opt/amd-service/models/bert_amd'
EPOCHS = 5
BATCH_SIZE = 16
MAX_LENGTH = 64  # AMD transcripts are short
LEARNING_RATE = 2e-5
DEVICE = 'cuda' if torch.cuda.is_available() else 'cpu'


class AMDDataset(Dataset):
    """Dataset for AMD text classification."""

    def __init__(self, texts, labels, tokenizer, max_length):
        self.texts = texts
        self.labels = labels
        self.tokenizer = tokenizer
        self.max_length = max_length

    def __len__(self):
        return len(self.texts)

    def __getitem__(self, idx):
        text = str(self.texts[idx])
        label = self.labels[idx]

        encoding = self.tokenizer(
            text,
            max_length=self.max_length,
            padding='max_length',
            truncation=True,
            return_tensors='pt'
        )

        return {
            'input_ids': encoding['input_ids'].squeeze(),
            'attention_mask': encoding['attention_mask'].squeeze(),
            'label': torch.tensor(label, dtype=torch.long)
        }


def train_epoch(model, dataloader, optimizer, scheduler, device):
    """Train for one epoch."""
    model.train()
    total_loss = 0
    correct = 0
    total = 0

    for batch in dataloader:
        input_ids = batch['input_ids'].to(device)
        attention_mask = batch['attention_mask'].to(device)
        labels = batch['label'].to(device)

        outputs = model(
            input_ids=input_ids,
            attention_mask=attention_mask,
            labels=labels
        )

        loss = outputs.loss
        total_loss += loss.item()

        preds = torch.argmax(outputs.logits, dim=1)
        correct += (preds == labels).sum().item()
        total += len(labels)

        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        optimizer.step()
        scheduler.step()
        optimizer.zero_grad()

    return total_loss / len(dataloader), correct / total


def evaluate(model, dataloader, device):
    """Evaluate model on a dataset."""
    model.eval()
    all_preds = []
    all_labels = []
    all_probs = []
    total_loss = 0

    with torch.no_grad():
        for batch in dataloader:
            input_ids = batch['input_ids'].to(device)
            attention_mask = batch['attention_mask'].to(device)
            labels = batch['label'].to(device)

            outputs = model(
                input_ids=input_ids,
                attention_mask=attention_mask,
                labels=labels
            )

            total_loss += outputs.loss.item()
            probs = torch.softmax(outputs.logits, dim=1)
            preds = torch.argmax(probs, dim=1)

            all_preds.extend(preds.cpu().numpy())
            all_labels.extend(labels.cpu().numpy())
            all_probs.extend(probs[:, 1].cpu().numpy())

    return (
        np.array(all_preds),
        np.array(all_labels),
        np.array(all_probs),
        total_loss / len(dataloader)
    )


def main():
    os.makedirs(MODEL_DIR, exist_ok=True)

    print(f"Using device: {DEVICE}")

    # Load data
    df = pd.read_csv(FEATURES_PATH)
    df['transcript'] = df['transcript'].fillna('')

    texts = df['transcript'].values
    labels = df['label_numeric'].values

    # Split
    X_train, X_test, y_train, y_test = train_test_split(
        texts, labels, test_size=0.2, random_state=42, stratify=labels
    )

    X_train, X_val, y_train, y_val = train_test_split(
        X_train, y_train, test_size=0.1, random_state=42, stratify=y_train
    )

    print(f"Train: {len(X_train)}, Val: {len(X_val)}, Test: {len(X_test)}")

    # Tokenizer
    tokenizer = DistilBertTokenizer.from_pretrained('distilbert-base-uncased')

    # Datasets
    train_dataset = AMDDataset(X_train, y_train, tokenizer, MAX_LENGTH)
    val_dataset = AMDDataset(X_val, y_val, tokenizer, MAX_LENGTH)
    test_dataset = AMDDataset(X_test, y_test, tokenizer, MAX_LENGTH)

    train_loader = DataLoader(train_dataset, batch_size=BATCH_SIZE, shuffle=True)
    val_loader = DataLoader(val_dataset, batch_size=BATCH_SIZE)
    test_loader = DataLoader(test_dataset, batch_size=BATCH_SIZE)

    # Model
    model = DistilBertForSequenceClassification.from_pretrained(
        'distilbert-base-uncased',
        num_labels=2,
        problem_type='single_label_classification'
    )
    model.to(DEVICE)

    # Optimizer
    optimizer = AdamW(model.parameters(), lr=LEARNING_RATE, weight_decay=0.01)
    total_steps = len(train_loader) * EPOCHS
    scheduler = get_linear_schedule_with_warmup(
        optimizer, num_warmup_steps=total_steps // 10, num_training_steps=total_steps
    )

    # Training loop
    best_val_f1 = 0

    for epoch in range(EPOCHS):
        train_loss, train_acc = train_epoch(
            model, train_loader, optimizer, scheduler, DEVICE
        )

        val_preds, val_labels, val_probs, val_loss = evaluate(
            model, val_loader, DEVICE
        )
        val_acc = (val_preds == val_labels).mean()

        from sklearn.metrics import f1_score
        val_f1 = f1_score(val_labels, val_preds)

        print(f"Epoch {epoch+1}/{EPOCHS}")
        print(f"  Train Loss: {train_loss:.4f}, Train Acc: {train_acc:.4f}")
        print(f"  Val Loss:   {val_loss:.4f}, Val Acc:   {val_acc:.4f}, Val F1: {val_f1:.4f}")

        if val_f1 > best_val_f1:
            best_val_f1 = val_f1
            model.save_pretrained(MODEL_DIR)
            tokenizer.save_pretrained(MODEL_DIR)
            print(f"  Saved best model (F1: {val_f1:.4f})")

    # Final evaluation on test set
    print("\n" + "=" * 60)
    print("TEST SET RESULTS (Fine-tuned DistilBERT)")
    print("=" * 60)

    # Load best model
    model = DistilBertForSequenceClassification.from_pretrained(MODEL_DIR)
    model.to(DEVICE)

    test_preds, test_labels, test_probs, test_loss = evaluate(
        model, test_loader, DEVICE
    )

    print(classification_report(
        test_labels, test_preds, target_names=['HUMAN', 'MACHINE']
    ))

    cm = confusion_matrix(test_labels, test_preds)
    print(f"Confusion Matrix:")
    print(f"                Predicted")
    print(f"                HUMAN  MACHINE")
    print(f"  Actual HUMAN   {cm[0][0]:5d}  {cm[0][1]:5d}")
    print(f"  Actual MACHINE {cm[1][0]:5d}  {cm[1][1]:5d}")

    false_positive_rate = cm[0][1] / (cm[0][0] + cm[0][1])
    print(f"\nFalse Positive Rate: {false_positive_rate:.2%}")

    # Save metadata
    meta = {
        'model_type': 'DistilBERT',
        'epochs': EPOCHS,
        'best_val_f1': float(best_val_f1),
        'test_accuracy': float((test_preds == test_labels).mean()),
        'false_positive_rate': float(false_positive_rate),
    }
    with open(os.path.join(MODEL_DIR, 'training_meta.json'), 'w') as f:
        json.dump(meta, f, indent=2)

    print(f"\nModel saved to {MODEL_DIR}/")


if __name__ == '__main__':
    main()
