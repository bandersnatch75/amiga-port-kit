"""Helpers to write our arrangements: chords, drums, bass lines, arpeggios, melodies, filled
into modlib patterns (64 rows = 4 bars of 16 sixteenths)."""
from modlib import Pattern, note_index, note_name

TRIADS = {"": (0, 4, 7), "m": (0, 3, 7), "sus": (0, 5, 7), "7": (0, 4, 10)}


def chord(name):
    """'Dm' -> (root index in octave 0 (C = 0), intervals)."""
    root = name[:2] if len(name) > 1 and name[1] == "#" else name[:1]
    kind = name[len(root):]
    names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
    return names.index(root), TRIADS[kind]


def at(root, octave):
    """A note name from a pitch class and a ProTracker octave (1..3)."""
    return note_name(root + 12 * (octave - 1))


def drums(p, ch, song, style, bar_from=0, bars=4, fill=False):
    """style: 'hats' (off-beat hats), 'full' (kick + clap on 2 and 4, hats), 'half' (kick on
    1 and 3), 'none'. fill: a snare roll in the last bar."""
    k, kc, h, oh, sn = (song.inst(x) for x in ("kick", "kickclap", "hat", "ohat", "snare"))
    for b in range(bar_from, bar_from + bars):
        r0 = 16 * b
        last = fill and b == bar_from + bars - 1
        for s in range(16):
            r = r0 + s
            if last:
                if s % 2 == 0 or s >= 8:
                    p.put(r, ch, "A-2", sn, 0xC, 24 + 2 * s)
                continue
            if style == "full":
                if s in (4, 12):
                    p.put(r, ch, "C-3", kc)
                elif s in (0, 8):
                    p.put(r, ch, "C-3", k)
                elif s in (2, 6, 10):
                    p.put(r, ch, "C-3", h)
                elif s == 14:
                    p.put(r, ch, "C-3", oh)
            elif style == "half":
                if s in (0, 8):
                    p.put(r, ch, "C-3", k)
                elif s in (4, 12):
                    p.put(r, ch, "C-3", h, 0xC, 40)
                elif s % 2 == 0:
                    p.put(r, ch, "C-3", h, 0xC, 24)
            elif style == "hats":
                if s % 4 == 2:
                    p.put(r, ch, "C-3", h)
                elif s % 2 == 0:
                    p.put(r, ch, "C-3", h, 0xC, 20)


def bass(p, ch, song, chords, style="octave", inst="bass", vol=None):
    """One chord a bar. style: 'octave' (eighths, root low / high), 'pulse' (eighths on the
    root), 'long' (a note a bar)."""
    i = song.inst(inst)
    for b, c in enumerate(chords):
        root, _ = chord(c)
        r0 = 16 * b
        if style == "long":
            p.put(r0, ch, at(root, 1), i)
        else:
            for s in range(0, 16, 2):
                n = at(root, 2 if style == "octave" and s % 4 == 2 else 1)
                p.put(r0 + s, ch, n, i)
                p.put(r0 + s + 1, ch, None, 0, 0xE, 0xC0 | 4)   # short notes: cut
        if vol is not None:
            p.effect(r0, ch, 0xC, vol)


def arp(p, ch, song, chords, inst="pluck", octave=2, pattern=(0, 1, 2, 3, 2, 1), vol=None,
        step=1):
    """Sixteenths over the chord tones (degrees 0, 1, 2 = the triad, 3 = the root an octave
    up)."""
    i = song.inst(inst)
    for b, c in enumerate(chords):
        root, iv = chord(c)
        tones = [root + iv[0], root + iv[1], root + iv[2], root + 12]
        for s in range(0, 16, step):
            d = pattern[(s // step) % len(pattern)]
            p.put(16 * b + s, ch, at(tones[d], octave), i)
            if vol is not None:
                p.effect(16 * b + s, ch, 0xC, vol)


def pad(p, ch, song, chords, inst="pad", octave=2, vol=None):
    """A chord a bar on one channel: the arpeggio effect (root, third, fifth each tick)."""
    i = song.inst(inst)
    for b, c in enumerate(chords):
        root, iv = chord(c)
        prm = (iv[1] << 4) | iv[2]
        p.put(16 * b, ch, at(root, octave), i, 0, prm)
        if vol is not None:
            p.effect(16 * b, ch, 0xC, vol)
        for s in range(1, 16):
            p.effect(16 * b + s, ch, 0, prm)


def melody(p, ch, song, notes, inst="lead", vib_after=4):
    """notes: (row, note, length in sixteenths) ; a long note gets a vibrato after
    vib_after rows; the end of a note is cut unless the next one follows."""
    i = song.inst(inst)
    for k, (r, n, ln) in enumerate(notes):
        p.put(r, ch, n, i)
        if ln > vib_after:
            for s in range(r + vib_after, min(64, r + ln)):
                p.effect(s, ch, 4, 0x34)
        nxt = notes[k + 1][0] if k + 1 < len(notes) else 64
        if r + ln < min(nxt, 64):
            p.put(r + ln, ch, None, 0, 0xC, 0)
