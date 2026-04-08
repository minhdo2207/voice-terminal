#!/usr/bin/env python3
"""
voice_terminal — Real-time Voice Assistant for Terminal/IDE

Pipeline:
  User prompt → Claude streaming → Sentence buffer → TTS → Speaker

Usage:
  python main.py "What is recursion?"
  python main.py --model claude-haiku-4-5 "Explain asyncio in Python"
  python main.py --fallback "Tell me a joke"          # use pyttsx3 instead of VibeVoice
  python main.py --no-tts "Explain generators"        # text only, no audio
  python main.py --voice-server ws://localhost:9090 "Hello"
  echo "What is Docker?" | python main.py             # piped input
"""

import asyncio
import argparse
import sys
import logging

from llm_stream import stream_llm
from text_buffer import SentenceBuffer
from tts_client import TTSClient


logging.basicConfig(
    level=logging.WARNING,
    format="%(levelname)s: %(message)s",
)


async def run(args):
    tts = TTSClient(
        server_url=args.voice_server,
        use_fallback=args.fallback,
        disabled=args.no_tts,
    )

    await tts.connect()

    buffer = SentenceBuffer()

    backend_name = "VibeVoice" if not args.fallback and not args.no_tts else (
        "pyttsx3 (fallback)" if not args.no_tts else "text-only"
    )
    print(f"[TTS: {backend_name}] [Model: {args.model}]")
    print(f"\nYou: {args.prompt}")
    print(f"\nClaude: ", end="", flush=True)

    try:
        async for token in stream_llm(args.prompt, model=args.model):
            print(token, end="", flush=True)

            sentences = buffer.add(token)
            for sentence in sentences:
                if sentence.strip():
                    asyncio.create_task(tts.speak(sentence))

        # Flush remaining text in buffer
        remaining = buffer.flush()
        if remaining.strip():
            await tts.speak(remaining)

        print("\n")

        # Wait for all audio to finish before exiting
        await tts.wait_done()

    except KeyboardInterrupt:
        print("\n\n[Interrupted]")
    finally:
        await tts.close()


def main():
    parser = argparse.ArgumentParser(
        description="Real-time Voice Assistant — streams Claude output to your speakers",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=__doc__,
    )
    parser.add_argument(
        "prompt",
        nargs="?",
        help="Prompt to send to Claude (reads from stdin if omitted)",
    )
    parser.add_argument(
        "--model",
        default="claude-opus-4-6",
        help="Claude model ID (default: claude-opus-4-6)",
    )
    parser.add_argument(
        "--voice-server",
        default="ws://localhost:3000",
        metavar="URL",
        help="VibeVoice WebSocket server URL (default: ws://localhost:8080)",
    )
    parser.add_argument(
        "--fallback",
        action="store_true",
        help="Skip VibeVoice, use pyttsx3 offline TTS directly",
    )
    parser.add_argument(
        "--no-tts",
        action="store_true",
        help="Disable TTS entirely — text only mode",
    )
    parser.add_argument(
        "--verbose",
        action="store_true",
        help="Show debug logs",
    )

    args = parser.parse_args()

    if args.verbose:
        logging.getLogger().setLevel(logging.DEBUG)

    # Read prompt from stdin if not provided as argument
    if not args.prompt:
        if sys.stdin.isatty():
            print("Enter your prompt: ", end="", flush=True)
        args.prompt = sys.stdin.readline().strip()

    if not args.prompt:
        parser.print_help()
        sys.exit(1)

    asyncio.run(run(args))


if __name__ == "__main__":
    main()
