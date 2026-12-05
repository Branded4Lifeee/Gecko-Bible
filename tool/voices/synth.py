"""Reads text aloud with the Kokoro speech engine."""

import torch
from kokoro import KPipeline

RATE = 24000
_pipelines = {}


def speak(text, voice):
    """Mono sound at 24 kHz. The first letter of [voice] is its English."""
    accent = voice[0]
    if accent not in _pipelines:
        _pipelines[accent] = KPipeline(lang_code=accent, repo_id="hexgrad/Kokoro-82M")
    parts = [
        result.audio
        for result in _pipelines[accent](text, voice=voice, split_pattern=r"\n+")
        if result.audio is not None
    ]
    if not parts:
        raise RuntimeError(f"Nothing was said for {text[:60]!r}")
    return torch.cat(parts)


def silence(seconds):
    return torch.zeros(round(seconds * RATE))
