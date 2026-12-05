"""Finds where each letter of a text is heard in a recording of it."""

import torch
import torchaudio

from spoken import for_matching
from timing import character_times, packed

RATE = 16000
_HOP = 320  # samples to a frame
_CHUNK = 30 * RATE
_AROUND = 1 * RATE
_loaded = None


def _model():
    global _loaded
    if _loaded is None:
        bundle = torchaudio.pipelines.WAV2VEC2_ASR_BASE_960H
        labels = bundle.get_labels()
        _loaded = bundle.get_model().eval(), {c: i for i, c in enumerate(labels)}
    return _loaded


def _emissions(wave):
    """Frame by frame likelihoods, a stretch at a time to spare memory."""
    model, _ = _model()
    parts = []
    with torch.inference_mode():
        for start in range(0, len(wave), _CHUNK):
            lead = max(0, start - _AROUND)
            piece = wave[lead:start + _CHUNK + _AROUND]
            if len(piece) < 2 * _HOP:
                break
            out, _ = model(piece.unsqueeze(0))
            skip = (start - lead) // _HOP
            keep = min(_CHUNK, len(wave) - start) // _HOP
            parts.append(torch.log_softmax(out[0], -1)[skip:skip + keep])
    frames = torch.cat(parts)
    # A last column that matches whatever is there, for words not in the text:
    # chapter names, headings.
    any_sound = frames.amax(-1, keepdim=True) - 0.05
    return torch.cat([frames, any_sound], -1)


def align(wave, verses):
    """[wave] is mono at 16 kHz; [verses] is [(ord, text)] in the order read.

    Returns (timed verses, how sure of each from 0 to 1).
    """
    _, ids = _model()
    emissions = _emissions(wave)
    any_id = emissions.shape[1] - 1
    seconds = _HOP / RATE  # of one frame

    targets, owners = [any_id], [None]
    all_words = []
    for v, (_, text) in enumerate(verses):
        words = for_matching(text)
        all_words.append(words)
        for w, word in enumerate(words):
            if w:
                targets.append(ids["|"])
                owners.append(None)
            for n, (letter, _) in enumerate(word):
                targets.append(ids[letter])
                owners.append((v, w, n))
        if words:
            targets.append(any_id)
            owners.append(None)

    aligned, scores = torchaudio.functional.forced_align(
        emissions.unsqueeze(0), torch.tensor([targets]), blank=0)
    spans = torchaudio.functional.merge_tokens(aligned[0], scores[0].exp())
    if len(spans) != len(targets):
        raise RuntimeError(f"Matched {len(spans)} of {len(targets)} sounds")

    heard = [[[None] * len(word) for word in words] for words in all_words]
    sure = [[] for _ in verses]
    for owner, span in zip(owners, spans):
        if owner is None:
            continue
        v, w, n = owner
        heard[v][w][n] = (span.start * seconds, span.end * seconds)
        sure[v].append(span.score)

    timed, confidence = [], []
    for v, (ord_, text) in enumerate(verses):
        if not all_words[v]:
            continue
        times, end = character_times(text, all_words[v], heard[v])
        timed.append(packed(ord_, times, end))
        confidence.append(sum(sure[v]) / len(sure[v]))
    return timed, confidence
