"""
Sentence boundary detection buffer.

Accumulates LLM tokens and flushes complete chunks to TTS.
VibeVoice performs poorly with < 3 words, so we accumulate until
we have enough content at a sentence boundary.
"""

from __future__ import annotations
import re

# Sentence-ending punctuation followed by whitespace or end of string
SENTENCE_END = re.compile(r"(?<=[.!?;])\s+|(?<=[.!?;])$|\n+")

# Minimum words before we flush at a sentence boundary
MIN_WORDS = 6
# Force flush if buffer grows beyond this many words
MAX_WORDS = 50


class SentenceBuffer:
    def __init__(self, min_words: int = MIN_WORDS, max_words: int = MAX_WORDS):
        self._buf = ""
        self.min_words = min_words
        self.max_words = max_words

    def add(self, token: str) -> list[str]:
        """
        Add a token to the buffer.
        Returns a list of complete chunks ready for TTS (may be empty).
        """
        self._buf += token
        sentences = []

        # Force flush if buffer is too long (long run-on text)
        word_count = len(self._buf.split())
        if word_count >= self.max_words:
            sentences.append(self._buf.strip())
            self._buf = ""
            return sentences

        # Try to split at sentence boundaries
        parts = SENTENCE_END.split(self._buf)

        # parts[-1] is the incomplete trailing part (no sentence end yet)
        # Everything before the last part is complete sentences
        if len(parts) <= 1:
            return sentences  # No sentence boundary found yet

        # Join short fragments together until we have enough words
        pending = ""
        for part in parts[:-1]:
            pending = (pending + " " + part).strip() if pending else part.strip()
            if len(pending.split()) >= self.min_words:
                sentences.append(pending)
                pending = ""

        # If there's a leftover pending fragment that was too short, keep it
        self._buf = (pending + " " + parts[-1]).strip() if pending else parts[-1]

        return sentences

    def flush(self) -> str:
        """Return any remaining buffered text and reset."""
        remaining = self._buf.strip()
        self._buf = ""
        return remaining
