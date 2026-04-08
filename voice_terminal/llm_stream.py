"""
Claude API streaming — yields text tokens as they arrive.
"""

import anthropic
from typing import AsyncIterator


async def stream_llm(
    prompt: str,
    model: str = "claude-opus-4-6",
    system: str = "You are a helpful voice assistant. Speak in clear, natural sentences. Avoid markdown formatting, bullet points, or special characters since your response will be read aloud.",
) -> AsyncIterator[str]:
    """Stream tokens from Claude API one by one."""
    client = anthropic.AsyncAnthropic()

    async with client.messages.stream(
        model=model,
        max_tokens=1024,
        system=system,
        messages=[{"role": "user", "content": prompt}],
    ) as stream:
        async for text in stream.text_stream:
            yield text
