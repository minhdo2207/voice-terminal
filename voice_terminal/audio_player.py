"""
Real-time audio playback for streamed PCM/WAV chunks from VibeVoice.
Uses sounddevice for low-latency output.
"""

import io
import wave
import asyncio
import threading
import queue
from typing import Optional
import sounddevice as sd
import numpy as np


class AudioPlayer:
    """Thread-safe audio player that streams chunks as they arrive."""

    def __init__(self, sample_rate: int = 24000, channels: int = 1):
        self.sample_rate = sample_rate
        self.channels = channels
        self._queue: queue.Queue = queue.Queue()
        self._stop_event = threading.Event()
        self._thread: Optional[threading.Thread] = None
        self._stream: Optional[sd.OutputStream] = None

    def start(self):
        """Start the background playback thread."""
        self._stop_event.clear()
        self._thread = threading.Thread(target=self._play_loop, daemon=True)
        self._thread.start()

    def stop(self):
        """Signal stop and wait for the thread to finish."""
        self._stop_event.set()
        self._queue.put(None)  # Sentinel
        if self._thread:
            self._thread.join(timeout=5)

    def enqueue(self, audio_bytes: bytes):
        """Add a PCM audio chunk to the playback queue."""
        self._queue.put(audio_bytes)

    def wait_empty(self):
        """Block until the queue is drained."""
        self._queue.join()

    def _play_loop(self):
        with sd.OutputStream(
            samplerate=self.sample_rate,
            channels=self.channels,
            dtype="int16",
        ) as stream:
            while not self._stop_event.is_set():
                try:
                    chunk = self._queue.get(timeout=0.5)
                except queue.Empty:
                    continue

                if chunk is None:
                    self._queue.task_done()
                    break

                # Convert bytes to numpy int16 array and play
                audio_array = np.frombuffer(chunk, dtype=np.int16)
                stream.write(audio_array)
                self._queue.task_done()


def decode_wav_chunk(data: bytes) -> bytes:
    """Strip WAV header from a chunk if present, returning raw PCM."""
    if data[:4] == b"RIFF":
        with wave.open(io.BytesIO(data)) as w:
            return w.readframes(w.getnframes())
    return data
