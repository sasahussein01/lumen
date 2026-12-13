"""Synthesises Lumen's notification tones.

Every sound the app plays is generated here, from sine waves and envelopes, so
there is no third-party audio in the build and no licence to track. Run it with
python3 tool/make_sounds.py and convert the .wav files to .ogg for res/raw:

  ffmpeg -y -i out/reminder_soft.wav -c:a libvorbis -q:a 4 reminder_soft.ogg

The design is deliberate: short, warm, and different enough that a reminder, an
adhan and a finished reply cannot be confused for one another.
"""
import math
import os
import struct
import wave

RATE = 44100


def note(freq, seconds, amp=0.5, attack=0.012, decay=3.2, harmonic=0.22,
         release=0.045):
    """One struck tone: a soft attack, an exponential fall, a little body.

    The tail is faded to true zero. Cutting an exponential off at 9% amplitude
    is an audible click, and a click is what makes a phone sound cheap.
    """
    out = []
    n = int(RATE * seconds)
    hold = max(1, int(RATE * release))
    for i in range(n):
        t = i / RATE
        env = math.exp(-decay * t)
        if t < attack:
            env *= t / attack
        left = n - i
        if left < hold:
            env *= left / hold
        s = math.sin(2 * math.pi * freq * t)
        s += harmonic * math.sin(4 * math.pi * freq * t)
        s += 0.08 * math.sin(6 * math.pi * freq * t)
        out.append(amp * env * s)
    return out


def mix(*parts):
    """Lays tones end to end, each one starting before the last has died."""
    total = []
    for idx, (samples, start) in enumerate(parts):
        need = start + len(samples)
        if len(total) < need:
            total.extend([0.0] * (need - len(total)))
        for i, v in enumerate(samples):
            total[start + i] += v
    return total


def write(path, samples):
    peak = max(1e-9, max(abs(v) for v in samples))
    scale = 0.85 / peak if peak > 0.85 else 1.0
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        frames = b''.join(
            struct.pack('<h', int(max(-1.0, min(1.0, v * scale)) * 32767))
            for v in samples
        )
        w.writeframes(frames)


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, 'sounds', 'out')

    # Reminder, the quiet one: two notes, a fifth apart, gone in under a second.
    write(os.path.join(out, 'reminder_soft.wav'), mix(
        (note(784.0, 0.75, amp=0.42), 0),
        (note(1046.5, 0.85, amp=0.34), int(RATE * 0.16)),
    ))

    # Reminder, the clearer one: three rising notes, still soft on the fifth
    # one in an hour.
    write(os.path.join(out, 'reminder_clear.wav'), mix(
        (note(659.3, 0.55, amp=0.40), 0),
        (note(880.0, 0.55, amp=0.36), int(RATE * 0.13)),
        (note(1174.7, 0.95, amp=0.30), int(RATE * 0.26)),
    ))

    # The adhan's tone: a low, slow bell. Deliberately not an imitation of a
    # muezzin, because inventing one would be worse than a plain tone.
    write(os.path.join(out, 'adhan_tone.wav'), mix(
        (note(329.6, 1.9, amp=0.46, decay=1.6, harmonic=0.30), 0),
        (note(246.9, 2.2, amp=0.34, decay=1.4, harmonic=0.26), int(RATE * 0.30)),
    ))

    # A reply that finished while he was somewhere else: one short note.
    write(os.path.join(out, 'reply_ready.wav'), note(987.8, 0.34, amp=0.34, decay=7.0))

    print('wrote', out)


if __name__ == '__main__':
    main()
