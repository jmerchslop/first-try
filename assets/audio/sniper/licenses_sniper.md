# First Try sniper keepers

File map: sniper_fire_01 = take A, sniper_fire_02 = take B, sniper_fire_03 = take C (randomize all three per shot). sniper_bolt_01 plays after each shot; sniper_dryfire_01 when the gun can't fire.
All 48 kHz stereo, 24-bit WAV + OGG q6. In-game path: res://assets/audio/sniper/

---

# First Try sniper rifle sounds: licenses and processing notes

Task: FOL-11 (First Try, Godot 4.7). Built 2026-12-15 (America/New_York). In-game path: res://assets/audio/sniper/.

**Rules followed:** every recorded source is a Freesound page that I opened and confirmed shows the CC0 1.0 link (https://creativecommons.org/publicdomain/zero/1.0/). No CC BY, no NC, no game audio, no copyrighted recordings. Recorded layers are Freesound HQ MP3 previews (the sounds' own download needs a login), saved under `sources/previews/`; page HTML under `sources/pages/`. Everything else is original synthesis (Python/numpy/scipy). No sound is a straight copy of any source: every file is a layered, filtered, re-timed or pitched mix with synthesized crack/boom/tail layers.

## Sources actually used
- **Mosin Nagant Bolt Action Cycle** — Zott820 — https://freesound.org/people/Zott820/sounds/370345/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/370345.html`, HQ preview: `sources/previews/370345_hq.mp3`
  - Used in: sniper_bolt_01 (four bolt-cycle events: lift ~0.11 s, pull-back ~0.40/0.49 s, push-forward ~0.88 s, lock-down ~1.16 s; each cut with 5 ms pre-roll and re-timed to a 0.76 s cycle; band-limited 110 Hz-10.5 kHz)
- **Centerfire Rifle Gun Shot 01.wav** — LilMati — https://freesound.org/people/LilMati/sounds/411567/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/411567.html`, HQ preview: `sources/previews/411567_hq.mp3`
  - Used in: sniper_fire_b (long tail from 0.22 s, pitched down 0.85x) and sniper_fire_c (tail layer from 0.2 s, 220 Hz-7 kHz)
- **gun lee enfield 303 rifle fire shot loud badass crispy.wav** — kyles — https://freesound.org/people/kyles/sounds/450852/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/450852.html`, HQ preview: `sources/previews/450852_hq.mp3`
  - Used in: sniper_fire_c (crisp mid/top crack layer, 0.205-0.755 s, high-passed 700 Hz)
- **Centerfire Rifle Gun Shot 02.wav** — LilMati — https://freesound.org/people/LilMati/sounds/483536/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/483536.html`, HQ preview: `sources/previews/483536_hq.mp3`
  - Used in: sniper_fire_a (long smooth decay tail layer from 0.30 s, 120 Hz-3.8 kHz)
- **Rifle Gun Shot 02.wav** — LilMati — https://freesound.org/people/LilMati/sounds/484036/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/484036.html`, HQ preview: `sources/previews/484036_hq.mp3`
  - Used in: sniper_fire_a (chest body layer, 35-685 ms, low-passed 3.2 kHz)
- **50 cal shot.wav** — ajhartman42295 — https://freesound.org/people/ajhartman42295/sounds/668071/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/668071.html`, HQ preview: `sources/previews/668071_hq.mp3`
  - Used in: sniper_fire_b (front 0-0.55 s pitched down to 0.80x as heavy body; 0.70-1.10 s reflection pitched down as canyon slap)
- **A rifle being dry fired once** — serøutōnin--deprivəd — https://freesound.org/people/ser%C3%B8ut%C5%8Dnin--depriv%C9%99d/sounds/725402/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/725402.html`, HQ preview: `sources/previews/725402_hq.mp3`
  - Used in: sniper_dryfire_01 (firing-pin click body, 36-216 ms, 250 Hz-9.5 kHz)
- **Pulling and Releasing Barrett M82A1 Charging Handle to Load Round 2** — qubodup — https://freesound.org/people/qubodup/sounds/855599/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/855599.html`, HQ preview: `sources/previews/855599_hq.mp3`
  - Used in: sniper_bolt_01 (quiet slide-friction texture between events, two slices of the Barrett charging-handle recording, 400 Hz-6 kHz)
- **Sniper Shot in Field 2 (M2010 Enhanced Sniper Rifle ESR)** — qubodup — https://freesound.org/people/qubodup/sounds/855607/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/855607.html`, HQ preview: `sources/previews/855607_hq.mp3`
  - Used in: sniper_fire_a (first 120 ms bright front-end layer, 0.14-1.54 s field reflections/valley tail)
- **An automatic rifle being shot once // punchy sounding** — serøutōnin--deprivəd — https://freesound.org/people/ser%C3%B8ut%C5%8Dnin--depriv%C9%99d/sounds/855654/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/855654.html`, HQ preview: `sources/previews/855654_hq.mp3`
  - Used in: sniper_fire_c (punchy body layer, 0-0.8 s, high-passed 150 Hz)

## Screened but NOT used (also CC0 per page; kept for reference)
- **A rifle gun shot** — 1234Thekrebwgus — https://freesound.org/people/1234Thekrebwgus/sounds/686074/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/686074.html`, HQ preview: `sources/previews/686074_hq.mp3`
- **Sniper Rifle Instant Kill Shots 01** — LilMati — https://freesound.org/people/LilMati/sounds/524739/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/524739.html`, HQ preview: `sources/previews/524739_hq.mp3`
- **Sniper Rifle M24 SFX.mp3** — kennysvoice — https://freesound.org/people/kennysvoice/sounds/351777/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/351777.html`, HQ preview: `sources/previews/351777_hq.mp3`
- **a loud gunshot in the woods** — florianreichelt — https://freesound.org/people/florianreichelt/sounds/563015/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/563015.html`, HQ preview: `sources/previews/563015_hq.mp3`
- **Rifle Shots** — bananplyte — https://freesound.org/people/bananplyte/sounds/452154/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/452154.html`, HQ preview: `sources/previews/452154_hq.mp3`
- **Bolt Action Rifle Reload** — AugustSandberg — https://freesound.org/people/AugustSandberg/sounds/508747/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/508747.html`, HQ preview: `sources/previews/508747_hq.mp3`
- **Remington 700 Bolt .mp3** — Pjkasinski3 — https://freesound.org/people/Pjkasinski3/sounds/171703/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/171703.html`, HQ preview: `sources/previews/171703_hq.mp3`
- **GUNRif_M1 GARAND DRY FIRE_MP.wav** — MPierluissi — https://freesound.org/people/MPierluissi/sounds/460852/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/460852.html`, HQ preview: `sources/previews/460852_hq.mp3`
- **gun empty shoot.wav** — martian — https://freesound.org/people/martian/sounds/182235/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/182235.html`, HQ preview: `sources/previews/182235_hq.mp3`
- **Winchester 1873, cock and dry fire.wav** — SpliceSound — https://freesound.org/people/SpliceSound/sounds/218319/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/218319.html`, HQ preview: `sources/previews/218319_hq.mp3`
- **Mosin Nagant Bolt.wav** — rammbostein — https://freesound.org/people/rammbostein/sounds/263459/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/263459.html`, HQ preview: `sources/previews/263459_hq.mp3`
- **Mosin Nagant Bolt (fast).wav** — rammbostein — https://freesound.org/people/rammbostein/sounds/267895/ — License: CC0 1.0 (page shows http://creativecommons.org/publicdomain/zero/1.0/) — page HTML: `sources/pages/267895.html`, HQ preview: `sources/previews/267895_hq.mp3`

## Original synthesis (no source)
- **Crack**: high-passed noise burst (1-3 ms + 6-12 ms decay stages) with a 3.8 kHz decaying sine "snap" spike; per take: A hp 3 kHz, B hp 1.8 kHz/lp 10 kHz (thicker), C hp 3.5 kHz (hardest, then tanh-saturated).
- **Boom**: decaying sine sweep + low-passed noise. A 175->62 Hz (tau 110 ms), B 105->40 Hz (tau 220 ms) plus a 120 Hz-lowpassed noise sub rumble, C 150->58 Hz (tau 60 ms, tight).
- **Mid pop** (500 Hz-2.2 kHz noise burst) on A and B; **1-2.8 kHz presence thump** on C.
- **Tails**: 4-band decorrelated stereo noise with per-band decay (low bands ring longest) layered with the recorded tails; A has two valley slaps (0.43 s, 0.86 s), B has four low-passed canyon echo taps (0.62/0.93/1.27/1.62 s) plus the pitched-down 668071 slap at 0.34 s, C has one tight early slap at 0.11 s.
- **Bolt/dry-fire**: modal (inharmonic sine) metal rings per event (up 2.4/4.1/6.7 kHz, back 1.7/3.1/5.3 kHz, forward 2.0/3.6/6.0 kHz, down 1.25/2.7/4.4 kHz) and a short low thunk on the lock-down and the dry-fire (3.1/5.6/8.4 kHz ping + 210->120 Hz thunk).

## Takes
- **sniper_fire_a** (2.00 s): tight bright crack, big chest boom, medium valley tail.
- **sniper_fire_b** (2.30 s): heaviest anti-materiel feel (pitched-down 50-cal body, deep sweep + sub), long rolling canyon tail.
- **sniper_fire_c** (1.75 s): punchiest/most arcade-hyped crack, tight boom, shorter cleaner tail.
- **sniper_bolt_01** (0.757 s): up (0.00 s), back (~0.19 pre-rattle / 0.27 rear stop), forward (~0.41 s), down (~0.58 s lock + 0.63 s seat). Sits about 8-9 LU under the shots.
- **sniper_dryfire_01** (0.20 s): short firing-pin click.

## Processing notes
- All files 48 kHz, stereo (transient is mono/centered, tails widened via mid/side), WAV 24-bit and OGG Vorbis q6 (libvorbis, 48 kHz).
- Fire takes: 4th-order high-pass at 35 Hz; pre-gain into a tanh soft clipper (threshold 0.5) then a 4x-oversampled lookahead limiter (1.5 ms look-ahead, 60 ms release) so inter-sample peaks stay under control; drive picked per take to land near -13 LUFS integrated (A 19 dB, B 19 dB, C 11 dB); 1.2 ms fade-in; natural decay then a cosine fade to silence (A 350 ms, B 500 ms, C 300 ms) and 20 ms of digital zero at the end; peak scaled so WAV true peak sits near -1.0 to -1.4 dBTP and the OGG decode stays at or under -0.67 dBTP.
- Bolt and dry-fire: 40/60 Hz high-pass, loudness-set (bolt -21.5 LUFS, dry-fire -24 LUFS, peaks -6.3 / -7.5 dBFS) so they sit lower than the shot. Raise the gain in-engine if you want them hotter.
- Reference levels measured from /workspace/audio/first_try/approved/combo/ (unmodified): combo_a_01-03 peaks -6.5 to -7.5 dBFS, -16.1 to -16.9 LUFS; combo_h_01-03 peaks -4.7 to -6.6 dBFS, -17.6 to -19.1 LUFS; max 400 ms momentary about -15 LUFS for both. Shots land about 3-5 dB hotter in peak and 3-7 LU hotter integrated.
- Previews: preview_sniper_fire_abc.mp3 (A, 1.0 s, B, 1.0 s, C) and preview_sniper_extras.mp3 (bolt, 0.8 s, dry-fire, 1.2 s, fire A then bolt starting 0.9 s after the shot, when the tail is about 28 dB down). Both dry: no crowd, music or ambience. 256 kbps MP3, 48 kHz.
- Scripts: /workspace/audio/tools/first_try_sniper*.py.
- Not auditioned by ear; all checks are numeric and spectrogram-based.
