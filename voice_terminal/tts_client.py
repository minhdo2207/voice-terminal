"""
TTS Client with two backends:

1. VibeVoice  — connects to a local VibeVoice-Realtime-0.5B WebSocket server.
               Expects the server to accept text frames and stream back PCM audio.
               Server URL: ws://localhost:8080  (or --voice-server flag)

2. Fallback   — uses pyttsx3 (offline, no GPU) when VibeVoice is unavailable.
               Activated automatically on connection failure or --fallback flag.
"""

import asyncio
import logging
from typing import Optional

logger = logging.getLogger(__name__)


class VibeVoiceClient:
    """
    WebSocket client for VibeVoice-Realtime-0.5B.

    Real API (from demo/web/app.py):
      Connect to: ws://host:port/stream?text=<url-encoded-text>
      Receives:   binary frames (PCM int16, 24kHz mono)
                  JSON text frames (log messages — ignored)
    """

    def __init__(self, base_url: str, player):
        # base_url = "ws://localhost:3000"
        self.base_url = base_url.rstrip("/")
        self.player = player

    async def connect(self) -> bool:
        # Just test that the server is reachable with a quick probe
        try:
            import websockets
            # Try a tiny probe connection (empty text returns immediately)
            probe_url = f"{self.base_url}/stream?text=test"
            ws = await websockets.connect(probe_url, open_timeout=3)
            await ws.close()
            logger.info("VibeVoice server reachable at %s", self.base_url)
            return True
        except Exception as e:
            logger.warning("VibeVoice not reachable at %s: %s", self.base_url, e)
            return False

    async def speak(self, text: str):
        """Open a new WebSocket connection per sentence (VibeVoice API design)."""
        import urllib.parse
        import websockets
        encoded = urllib.parse.quote(text)
        url = f"{self.base_url}/stream?text={encoded}"
        try:
            async with websockets.connect(url, open_timeout=10) as ws:
                async for message in ws:
                    if isinstance(message, bytes) and len(message) > 0:
                        self.player.enqueue(message)
                    # JSON log messages are ignored
        except Exception as e:
            logger.error("VibeVoice speak error: %s", e)

    async def close(self):
        pass  # No persistent connection to close


class FallbackTTSClient:
    """
    pyttsx3-based offline TTS fallback.
    Runs synthesis in a thread pool to avoid blocking the event loop.
    """

    def __init__(self):
        self._engine = None
        self._lock = asyncio.Lock()

    def _init_engine(self):
        if self._engine is None:
            import pyttsx3
            self._engine = pyttsx3.init()
            self._engine.setProperty("rate", 175)  # words per minute

    async def connect(self) -> bool:
        try:
            loop = asyncio.get_event_loop()
            await loop.run_in_executor(None, self._init_engine)
            logger.info("pyttsx3 fallback TTS initialized")
            return True
        except Exception as e:
            logger.error("pyttsx3 init failed: %s", e)
            return False

    async def speak(self, text: str):
        async with self._lock:
            loop = asyncio.get_event_loop()
            await loop.run_in_executor(None, self._say, text)

    def _say(self, text: str):
        self._engine.say(text)
        self._engine.runAndWait()

    async def close(self):
        if self._engine:
            self._engine.stop()


class TTSClient:
    """
    Unified TTS client: tries VibeVoice first, falls back to pyttsx3.
    """

    def __init__(
        self,
        server_url: str = "ws://localhost:3000",
        use_fallback: bool = False,
        disabled: bool = False,
    ):
        self.server_url = server_url
        self.use_fallback = use_fallback
        self.disabled = disabled
        self._backend = None
        self._player = None

    async def connect(self):
        if self.disabled:
            return

        if not self.use_fallback:
            # Try to start audio player for VibeVoice
            try:
                from audio_player import AudioPlayer
                self._player = AudioPlayer()
                self._player.start()

                client = VibeVoiceClient(self.server_url, self._player)  # server_url = ws://localhost:3000
                ok = await client.connect()
                if ok:
                    self._backend = client
                    return
            except ImportError:
                logger.warning("sounddevice not available for VibeVoice audio playback")
            except Exception as e:
                logger.warning("VibeVoice setup failed: %s", e)

            # Stop player if VibeVoice failed
            if self._player:
                self._player.stop()
                self._player = None

        # Fallback to pyttsx3
        logger.info("Using pyttsx3 fallback TTS")
        client = FallbackTTSClient()
        ok = await client.connect()
        if ok:
            self._backend = client
        else:
            logger.error("No TTS backend available. Running in text-only mode.")

    async def speak(self, text: str):
        if self.disabled or self._backend is None:
            return
        await self._backend.speak(text)

    async def wait_done(self):
        """Wait for all queued audio to finish playing."""
        if self._player:
            loop = asyncio.get_event_loop()
            await loop.run_in_executor(None, self._player.wait_empty)

    async def close(self):
        if self._backend:
            await self._backend.close()
        if self._player:
            self._player.stop()
