"""Turns the moments letters are heard into a time for every character.

Plain Python, so that it can be tested without the speech libraries.
"""


def character_times(text, words, heard):
    """When each character of [text] is reached, in seconds.

    [words] is for_matching(text); [heard] has, for each of those words, a list
    of (start, end) of each letter. Returns (times, end).
    """
    times = [None] * len(text)
    ends = []
    for i, (word, spans) in enumerate(zip(words, heard)):
        start, stop = spans[0][0], spans[-1][1]
        following = heard[i + 1][0][0] if i + 1 < len(heard) else None
        # The last letter is marked where it is first heard, not where it dies
        # away: let the word run on a little, but not into the next one.
        stop += 0.12
        if following is not None:
            stop = min(stop, following)
        stop = max(stop, start + 0.04)
        ends.append(stop)

        first, last = word[0][1], word[-1][1]
        # What follows the word (spaces, marks) is reached as the word ends, so
        # that its last letter has time to fill like the others.
        after = words[i + 1][0][1] if i + 1 < len(words) else len(text)
        for index in range(last + 1, after):
            times[index] = stop
        count = last - first + 1
        marked = {}
        for (_, index), (begin, _) in zip(word, spans):
            marked.setdefault(index, begin)
        for offset in range(count):
            even = start + (stop - start) * offset / count
            at = marked.get(first + offset, even)
            # Half what was heard, half an even pace, so the fill runs smoothly.
            times[first + offset] = (at + even) / 2

    if not ends:
        return [], 0.0
    previous = heard[0][0][0]
    for i, at in enumerate(times):
        if at is None:
            at = previous
        previous = times[i] = max(at, previous)
    return times, max(ends[-1], previous)


def packed(ord_, times, end):
    """One verse as it is stored: centiseconds, each character after the last."""
    marks = [round(t * 100) for t in times]
    return {
        "o": ord_,
        "s": marks[0],
        "d": [b - a for a, b in zip([marks[0]] + marks, marks)],
        "e": max(round(end * 100), marks[-1]),
    }
