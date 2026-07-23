#!/usr/bin/env python3
"""
sentiment_service.py — Sentiment analysis for call transcription segments.

Analyzes each utterance for:
  - Sentiment polarity (-1.0 negative to +1.0 positive)
  - Sentiment label (positive, negative, neutral)
  - Keyword detection (alert words, profanity)
  - Rolling sentiment score per call

Supports three engines: VADER, TextBlob, and Transformer (DistilBERT).
"""

import re
import time
import json
import logging
import asyncio
from typing import Dict, List, Optional, Tuple
from dataclasses import dataclass, field
from collections import deque

import redis.asyncio as aioredis

logger = logging.getLogger(__name__)


@dataclass
class SentimentResult:
    """Result of sentiment analysis on a single utterance."""
    call_id: str
    text: str
    timestamp: float
    start_time: float
    end_time: float
    speaker: str

    # Sentiment scores
    sentiment_score: float = 0.0      # -1.0 to 1.0
    sentiment_label: str = "neutral"  # positive, negative, neutral
    confidence: float = 0.0

    # Keyword detection
    keywords_detected: List[str] = field(default_factory=list)
    profanity_detected: List[str] = field(default_factory=list)

    # Rolling average for this call
    rolling_sentiment: float = 0.0

    def to_dict(self) -> dict:
        return {
            "type": "sentiment",
            "call_id": self.call_id,
            "text": self.text,
            "timestamp": self.timestamp,
            "start_time": self.start_time,
            "end_time": self.end_time,
            "speaker": self.speaker,
            "sentiment_score": round(self.sentiment_score, 4),
            "sentiment_label": self.sentiment_label,
            "confidence": round(self.confidence, 4),
            "keywords_detected": self.keywords_detected,
            "profanity_detected": self.profanity_detected,
            "rolling_sentiment": round(self.rolling_sentiment, 4),
        }


class VADERAnalyzer:
    """
    Sentiment analysis using VADER (Valence Aware Dictionary and
    sEntiment Reasoner).

    VADER is specifically designed for social media and short texts.
    It works well for call center utterances because:
    - Handles capitalization (VERY ANGRY vs very angry)
    - Handles punctuation (great!!! vs great)
    - Handles negation (not happy)
    - Handles degree modifiers (extremely, slightly)
    - Fast enough for real-time use (~0.1ms per sentence)
    """

    def __init__(self):
        from vaderSentiment.vaderSentiment import SentimentIntensityAnalyzer
        self.analyzer = SentimentIntensityAnalyzer()

        # Add call-center-specific terms to VADER's lexicon
        custom_lexicon = {
            "cancel": -2.0,
            "cancellation": -1.5,
            "refund": -1.0,
            "escalate": -1.5,
            "supervisor": -0.5,
            "manager": -0.5,
            "complaint": -2.0,
            "unacceptable": -2.5,
            "resolved": 2.0,
            "thank you": 2.0,
            "thanks": 1.5,
            "appreciate": 2.0,
            "helpful": 2.5,
            "excellent": 3.0,
            "perfect": 3.0,
            "brilliant": 2.5,
            "sorted": 1.5,
            "wonderful": 3.0,
            "disgusting": -3.0,
            "incompetent": -3.0,
            "useless": -2.5,
            "ridiculous": -2.0,
            "waste of time": -2.5,
        }
        self.analyzer.lexicon.update(custom_lexicon)

    def analyze(self, text: str) -> Tuple[float, str, float]:
        """
        Analyze sentiment of text.

        Returns:
            Tuple of (score, label, confidence)
            - score: -1.0 to 1.0 (compound score)
            - label: "positive", "negative", or "neutral"
            - confidence: 0.0 to 1.0 (abs of compound)
        """
        scores = self.analyzer.polarity_scores(text)
        compound = scores["compound"]

        if compound >= 0.05:
            label = "positive"
        elif compound <= -0.05:
            label = "negative"
        else:
            label = "neutral"

        confidence = abs(compound)

        return compound, label, confidence


class TextBlobAnalyzer:
    """
    Sentiment analysis using TextBlob.

    Simpler than VADER, provides polarity and subjectivity scores.
    Polarity: -1.0 (negative) to 1.0 (positive)
    Subjectivity: 0.0 (objective) to 1.0 (subjective)
    """

    def __init__(self):
        from textblob import TextBlob
        self.TextBlob = TextBlob

    def analyze(self, text: str) -> Tuple[float, str, float]:
        """Analyze sentiment using TextBlob."""
        blob = self.TextBlob(text)
        polarity = blob.sentiment.polarity
        subjectivity = blob.sentiment.subjectivity

        if polarity > 0.1:
            label = "positive"
        elif polarity < -0.1:
            label = "negative"
        else:
            label = "neutral"

        # Use subjectivity as a proxy for confidence
        # (subjective statements have clearer sentiment)
        confidence = min(abs(polarity) + subjectivity * 0.3, 1.0)

        return polarity, label, confidence


class TransformerAnalyzer:
    """
    Sentiment analysis using a fine-tuned DistilBERT transformer.

    Model: distilbert-base-uncased-finetuned-sst-2-english
    Much more accurate than rule-based methods but ~500x slower.
    Best for batch processing or when you have GPU resources.
    """

    def __init__(self, model_name: str = "distilbert-base-uncased-finetuned-sst-2-english"):
        from transformers import pipeline
        logger.info(f"Loading transformer model: {model_name}")
        self.classifier = pipeline(
            "sentiment-analysis",
            model=model_name,
            device=-1,  # CPU (use 0 for GPU)
        )
        logger.info("Transformer model loaded")

    def analyze(self, text: str) -> Tuple[float, str, float]:
        """Analyze sentiment using transformer model."""
        result = self.classifier(text, truncation=True, max_length=512)[0]

        label = result["label"].lower()  # "POSITIVE" or "NEGATIVE"
        confidence = result["score"]

        # Convert to -1 to 1 scale
        if label == "positive":
            score = confidence
            label = "positive"
        else:
            score = -confidence
            label = "negative"

        # Mark low-confidence results as neutral
        if confidence < 0.6:
            label = "neutral"

        return score, label, confidence


class KeywordDetector:
    """
    Detect alert keywords and profanity in transcription text.

    Uses simple string matching with word boundary awareness.
    """

    def __init__(
        self,
        alert_keywords: Optional[List[str]] = None,
        profanity_words: Optional[List[str]] = None,
    ):
        self.alert_keywords = alert_keywords or [
            "cancel", "supervisor", "manager", "complaint", "legal",
            "lawyer", "sue", "report", "escalate", "unacceptable",
            "disgusting", "terrible", "worst", "refund", "fraud",
            "scam", "lie", "liar", "incompetent",
        ]
        self.profanity_words = profanity_words or [
            "fuck", "shit", "damn", "hell", "ass", "bitch",
            "bastard", "crap", "piss", "bloody",
        ]

        # Compile regex patterns for word boundary matching
        self._alert_pattern = re.compile(
            r"\b(" + "|".join(re.escape(w) for w in self.alert_keywords) + r")\b",
            re.IGNORECASE,
        )
        self._profanity_pattern = re.compile(
            r"\b(" + "|".join(re.escape(w) for w in self.profanity_words) + r")\b",
            re.IGNORECASE,
        )

    def detect(self, text: str) -> Tuple[List[str], List[str]]:
        """
        Detect keywords and profanity in text.

        Returns:
            Tuple of (alert_keywords_found, profanity_found)
        """
        alerts = list(set(m.group().lower() for m in self._alert_pattern.finditer(text)))
        profanity = list(set(m.group().lower() for m in self._profanity_pattern.finditer(text)))
        return alerts, profanity


@dataclass
class CallSentimentState:
    """Track rolling sentiment for a single call."""
    call_id: str
    scores: deque = field(default_factory=lambda: deque(maxlen=20))
    total_segments: int = 0
    total_positive: int = 0
    total_negative: int = 0
    total_neutral: int = 0
    consecutive_negative: int = 0
    all_keywords: List[str] = field(default_factory=list)
    all_profanity: List[str] = field(default_factory=list)

    def add_score(self, score: float, label: str):
        """Add a sentiment score and update counters."""
        self.scores.append(score)
        self.total_segments += 1

        if label == "positive":
            self.total_positive += 1
            self.consecutive_negative = 0
        elif label == "negative":
            self.total_negative += 1
            self.consecutive_negative += 1
        else:
            self.total_neutral += 1
            self.consecutive_negative = 0

    @property
    def rolling_average(self) -> float:
        """Calculate rolling average sentiment score."""
        if not self.scores:
            return 0.0
        return sum(self.scores) / len(self.scores)

    @property
    def overall_label(self) -> str:
        """Get overall sentiment label based on rolling average."""
        avg = self.rolling_average
        if avg > 0.1:
            return "positive"
        elif avg < -0.1:
            return "negative"
        return "neutral"


class SentimentService:
    """
    Main sentiment analysis service.

    Subscribes to transcription segments from Redis, analyzes them,
    and publishes enriched results back to Redis.
    """

    def __init__(
        self,
        engine: str = "vader",
        redis_url: str = "redis://127.0.0.1:6379/0",
        rolling_window: int = 10,
        alert_keywords: Optional[List[str]] = None,
        profanity_words: Optional[List[str]] = None,
    ):
        self.redis_url = redis_url
        self.rolling_window = rolling_window
        self.redis: Optional[aioredis.Redis] = None
        self.call_states: Dict[str, CallSentimentState] = {}

        # Initialize sentiment analyzer
        if engine == "vader":
            self.analyzer = VADERAnalyzer()
        elif engine == "textblob":
            self.analyzer = TextBlobAnalyzer()
        elif engine == "transformer":
            self.analyzer = TransformerAnalyzer()
        else:
            raise ValueError(f"Unknown sentiment engine: {engine}")

        # Initialize keyword detector
        self.keyword_detector = KeywordDetector(alert_keywords, profanity_words)

        logger.info(f"SentimentService initialized with engine={engine}")

    async def initialize(self):
        """Connect to Redis."""
        self.redis = aioredis.from_url(self.redis_url)

    async def start(self):
        """Start listening for transcription segments."""
        await self.initialize()

        pubsub = self.redis.pubsub()
        await pubsub.subscribe("calls:transcript:all", "calls:events")

        logger.info("SentimentService listening for transcription segments")

        async for message in pubsub.listen():
            if message["type"] != "message":
                continue

            channel = message["channel"]
            if isinstance(channel, bytes):
                channel = channel.decode()

            try:
                data = json.loads(message["data"])
            except (json.JSONDecodeError, TypeError):
                continue

            if channel == "calls:events":
                await self._handle_call_event(data)
            elif channel == "calls:transcript:all":
                await self._handle_transcript(data)

    async def _handle_call_event(self, data: dict):
        """Handle call start/end events."""
        event = data.get("event")
        call_id = data.get("call_id")

        if event == "call_start":
            self.call_states[call_id] = CallSentimentState(call_id=call_id)
            logger.info(f"Tracking sentiment for call: {call_id}")

        elif event == "call_end":
            state = self.call_states.pop(call_id, None)
            if state:
                logger.info(
                    f"Call {call_id} sentiment summary: "
                    f"avg={state.rolling_average:.2f}, "
                    f"pos={state.total_positive}, neg={state.total_negative}, "
                    f"neutral={state.total_neutral}, "
                    f"keywords={state.all_keywords}"
                )

    async def _handle_transcript(self, data: dict):
        """Analyze a transcription segment and publish results."""
        call_id = data.get("call_id", "")
        text = data.get("text", "").strip()

        if not text or len(text) < 3:
            return

        # Ensure call state exists
        if call_id not in self.call_states:
            self.call_states[call_id] = CallSentimentState(call_id=call_id)

        state = self.call_states[call_id]

        # Run sentiment analysis
        score, label, confidence = self.analyzer.analyze(text)

        # Run keyword detection
        keywords, profanity = self.keyword_detector.detect(text)

        # Update call state
        state.add_score(score, label)
        state.all_keywords.extend(keywords)
        state.all_profanity.extend(profanity)

        # Build result
        result = SentimentResult(
            call_id=call_id,
            text=text,
            timestamp=data.get("timestamp", time.time()),
            start_time=data.get("start_time", 0),
            end_time=data.get("end_time", 0),
            speaker=data.get("speaker", "unknown"),
            sentiment_score=score,
            sentiment_label=label,
            confidence=confidence,
            keywords_detected=keywords,
            profanity_detected=profanity,
            rolling_sentiment=state.rolling_average,
        )

        # Publish analyzed result
        result_json = json.dumps(result.to_dict())

        await self.redis.publish(f"calls:sentiment:{call_id}", result_json)
        await self.redis.publish("calls:sentiment:all", result_json)

        # Store in Redis stream for history
        await self.redis.xadd(
            f"calls:history:{call_id}",
            result.to_dict(),
            maxlen=500,
        )

        # Check for alerts
        if keywords or profanity or state.consecutive_negative >= 3:
            await self._publish_alert(result, state)

        if keywords:
            logger.info(
                f"Keywords detected in {call_id}: {keywords} — "
                f"text: '{text[:80]}...'"
            )

    async def _publish_alert(self, result: SentimentResult, state: CallSentimentState):
        """Publish an alert when thresholds are exceeded."""
        alert_level = "warning"
        reasons = []

        if result.profanity_detected:
            alert_level = "urgent"
            reasons.append(f"Profanity: {', '.join(result.profanity_detected)}")

        if result.keywords_detected:
            alert_level = "warning"
            reasons.append(f"Keywords: {', '.join(result.keywords_detected)}")

        if state.consecutive_negative >= 5:
            alert_level = "critical"
            reasons.append(
                f"Sustained negative sentiment ({state.consecutive_negative} utterances)"
            )
        elif state.consecutive_negative >= 3:
            alert_level = "urgent"
            reasons.append(
                f"Negative sentiment trend ({state.consecutive_negative} utterances)"
            )

        if result.sentiment_score < -0.7:
            alert_level = "critical"
            reasons.append(f"Very negative sentiment: {result.sentiment_score:.2f}")

        alert = {
            "type": "alert",
            "alert_level": alert_level,  # warning, urgent, critical
            "call_id": result.call_id,
            "timestamp": time.time(),
            "reasons": reasons,
            "text": result.text,
            "speaker": result.speaker,
            "sentiment_score": result.sentiment_score,
            "rolling_sentiment": state.rolling_average,
        }

        await self.redis.publish("calls:alerts", json.dumps(alert))
        logger.warning(f"ALERT [{alert_level}] call={result.call_id}: {reasons}")

    def get_call_sentiment(self, call_id: str) -> Optional[dict]:
        """Get current sentiment state for a call."""
        state = self.call_states.get(call_id)
        if not state:
            return None

        return {
            "call_id": call_id,
            "rolling_sentiment": state.rolling_average,
            "overall_label": state.overall_label,
            "total_segments": state.total_segments,
            "positive_count": state.total_positive,
            "negative_count": state.total_negative,
            "neutral_count": state.total_neutral,
            "consecutive_negative": state.consecutive_negative,
            "keywords": list(set(state.all_keywords)),
            "profanity": list(set(state.all_profanity)),
        }
