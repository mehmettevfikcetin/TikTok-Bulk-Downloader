"""Makes the sounds of the app: python tool/make_sounds.py

Like the rings on the screen they consist of two layers, one for each ear. While
something is going on the layers are a little out of tune; when it is done they
meet on the same note.
"""

import math
import os
import struct
import wave

RATE = 32000
FOLDER = os.path.join(os.path.dirname(__file__), '..', 'android', 'app', 'src', 'main', 'res', 'raw')


def note(start, length, pitch, volume, apart=0.0, meets=False, glide=0.0):
    """`apart` is how far each layer is from `pitch`, in semitones."""
    return dict(start=start, length=length, pitch=pitch, volume=volume,
                apart=apart, meets=meets, glide=glide)


def render(notes):
    end = max(n['start'] + n['length'] for n in notes)
    ears = [[0.0] * int(end * RATE) for _ in range(2)]
    for n in notes:
        for ear, side in zip(ears, (-1, 1)):
            phase = 0.0
            for i in range(int(n['length'] * RATE)):
                t = i / RATE
                done = t / n['length']
                apart = n['apart'] * (max(0.0, 1 - done * 3.5) ** 2 if n['meets'] else 1)
                semitones = n['pitch'] + side * apart + n['glide'] * (1 - math.exp(-t * 18))
                phase += 2 * math.pi * 440 * 2 ** ((semitones - 69) / 12) / RATE
                # A soft mallet: quickly there, then fading.
                loudness = min(1.0, t / 0.004) * math.exp(-5.5 * done) * min(1.0, (1 - done) * 12)
                tone = math.sin(phase) + 0.22 * math.sin(2 * phase) * math.exp(-12 * done)
                ear[int(n['start'] * RATE) + i] += n['volume'] * loudness * tone
    return ears


# Pitches are MIDI numbers: 72 is the C above middle C.
CUES = {
    'select': [note(0, 0.07, 88, 0.20)],
    'deselect': [note(0, 0.07, 81, 0.16)],
    'found': [note(0, 0.22, 76, 0.26, apart=0.12), note(0.08, 0.34, 83, 0.28, apart=0.12)],
    'start': [note(0, 0.34, 79, 0.30, apart=0.35, glide=-7)],
    'done': [
        note(0, 0.55, 72, 0.26, apart=0.9, meets=True),
        note(0.13, 0.60, 79, 0.26, apart=0.6, meets=True),
        note(0.26, 0.95, 84, 0.32, apart=0.4, meets=True),
    ],
    'problem': [note(0, 0.20, 65, 0.34, apart=0.5), note(0.15, 0.36, 60, 0.34, apart=0.5)],
}


def main():
    os.makedirs(FOLDER, exist_ok=True)
    for name, notes in CUES.items():
        left, right = render(notes)
        assert max(map(abs, left + right)) < 1, name
        with wave.open(os.path.join(FOLDER, 'cue_{}.wav'.format(name)), 'wb') as file:
            file.setnchannels(2)
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes(b''.join(
                struct.pack('<hh', int(l * 32767), int(r * 32767)) for l, r in zip(left, right)))


if __name__ == '__main__':
    main()
