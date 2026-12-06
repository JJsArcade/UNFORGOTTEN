SWORD SLASH PIXEL FX v2: SOUNDS
===============================================================================

Four sound effects for four of v2's eight slashes, each made to its animation's
own frames. Mono WAV, 48 kHz, 16-bit. Free for any game, commercial or not
(CC0, below). The art is in the v2 download; v1's own swing sound is in v1's.

WHICH SOUND GOES WITH WHICH ANIMATION
  sounds/fx-slash2-flick.wav
    slash-flick (7 frames, 271 ms): two short, light whooshes, one a cut. The
    first peaks at 19 ms, inside frame 0 (0-30 ms); the second, 2 dB louder on
    the file's 8 ms envelope, at 53 ms, inside frame 1 (30-60 ms). Length 271
    ms (13008 samples), the same as the animation.
  sounds/fx-slash2-cleave.wav
    slash-cleave (10 frames, 511 ms): a low whoosh, then a soft thud where the
    blow lands. The whoosh peaks at 53 ms, inside frame 1 (40-80 ms); the thud,
    5 dB louder than the whoosh (the loudest 100 ms before the hit frame's
    start against the loudest 100 ms from it), starts on the atlas's points.hit
    frame and peaks at 144 ms, inside frame 3 (120-161 ms). Length 511 ms
    (24528 samples), the same as the animation.
  sounds/fx-slash2-thrust.wav
    slash-thrust (8 frames, 411 ms): one narrow whoosh, quick in and gone. It
    peaks at 52 ms, inside frame 1 (40-80 ms), and the last 162 ms of the file
    are under -60 dBFS. Length 411 ms (19728 samples), the same as the
    animation.
  sounds/fx-slash2-sweep.wav
    slash-sweep (9 frames, 462 ms): one long, low whoosh that sinks as the
    blade runs out. It peaks at 72 ms, inside frame 1 (40-80 ms). Length 462 ms
    (22176 samples), the same as the animation.

  Start the sound on the same tick as frame 0: its first sample is frame 0's
  start. It is the same for violet, ember and frost and for the no-halo sheets,
  because their frame times are the same. Each peak time above was read from
  the file's own envelope (8 ms window), as its highest point inside the frame
  named, against the atlas's frame durations. slash-arc, slash-diag,
  slash-cross and slash-uppercut have no sound of their own here.

LEVEL
  Loudest 100 ms (K-weighted, as LUFS, of the one mono channel): flick -28,
  cleave -26.5, thrust -27, sweep -27. No 4x-oversampled true peak is above -16
  dBTP, and over each whole file the energy above 2 kHz is at least 67 dB under
  the total. A mono file played at full gain in both speakers reads 3 LU louder
  on a stereo meter; one panned to the centre at 0.707 a side (-3 dB) keeps
  these numbers.
  They are made soft, to sit under music: start at 100 % and turn them down,
  not up. On small speakers (measured through a 2nd-order 300 Hz high-pass) the
  cleave loses 2.4 LU, the most of the four.

HOW OFTEN
  Start a sound again when its animation has ended, not sooner. We measured it
  with our own harshness score (0 is calm; our limit is 30): each file started
  over every S for 6 s, S the animation's length and then 1 ms steps up to 1.2
  s, scores 22.1 at most. Started much sooner, the score can pass 30. The
  shortest S from which every S up to 1.2 s stays under it, on a 1 ms grid:
  flick 188 ms, cleave 400 ms, thrust 177 ms, sweep 286 ms. Played one after
  another, each when the one before has ended, all 24 orders of the four score
  17.2 at most, and 200 random runs of 8 attacks, each starting 0-200 ms after
  the one before has ended, score 18.3 at most.

LICENCE
  CC0 1.0 Universal (public domain dedication): see LICENSE.txt. Use the sounds
  in any project, commercial or not, change them, no permission needed. Credit
  isn't required.

HOW IT WAS MADE (AI DISCLOSURE)
  Made by AI agents. A language model (Anthropic's Claude) designed the sounds
  and wrote the Python (NumPy and SciPy) that makes them, timing each one to
  the animation's frames. They are filtered noise and sine tones. No samples,
  recordings or AI audio model were used, and no person played or recorded
  anything.
