# Character footsteps

`Footsteps` in both player scenes is an `AudioStreamPlayer3D` with
`scripts/presentation/footstep_controller.gd`. Movement, collisions and input
are unchanged. The component runs after character physics. Only the host
detects steps; an authority-only, unreliable RPC renders the selected sample,
pitch and gain locally on each peer. This adds no replicated gameplay state.

The imported animation libraries are copied per character before adding method
tracks to Walk/Run (including their `_loop` aliases). Contact phases 0.15 and
0.65 match the low foot positions measured in the available Walk cycle.
Locomotion playback speed follows smoothed actual horizontal speed, so contacts
remain aligned as cadence changes. Idle and airborne animation selection and
movement are unchanged. Characters without locomotion animations use actual
horizontal distance instead. No animation source asset is edited.

## Tuning in the Inspector

- `footstep_volume_db`: overall level, default -14 dB; lower is quieter.
- `volume_variation_db`: random gain variation, default +/-1 dB.
- `step_distance`: ground distance per contact, default 1.6 m. Smaller is faster.
- `cadence_scale`: frequency multiplier, default 1.0. Larger is faster.
- `minimum_speed`: ignores idle drift below 0.25 m/s.
- `contact_phases`: normalized foot contact times; retune for replacement rigs.
- `use_animation_contacts`: disable before scene creation to use distance only.
- Standard AudioStreamPlayer3D `bus`, `unit_size` and `max_distance` control
  routing and attenuation (2 m unit size and 18 m maximum by default).

Pitch always stays between 0.95 and 1.05. One voice plus a sample-duration
cooldown prevents overlapping/restarted steps. Excess contacts are discarded,
never queued. Adjacent samples differ when at least two are available.
Maximum cadence is capped by the longest recording at pitch 0.95 plus 20 ms
headroom, so long variants do not cause uneven skipped sprint contacts.
Ground contact, real displacement and a velocity threshold gate playback;
stopping, airborne movement, wall pushing and teleports do not accumulate steps.

Future surface sets go in `surface_steps`, e.g. keys `wood`, `concrete`, `metal`,
`carpet` with AudioStream arrays. Set the component's `surface` from a future
surface detector. Missing/empty sets use `default_steps`; no detector is needed
for the current single set.

## Recordings

The active default set is `assets/audio/footsteps/clips/footstep00.ogg` through
`footstep09.ogg`, copied byte-for-byte from the supplied `C:/sounds/Audio` files.
All ten are short individual contacts (0.215–0.323 s). They play directly without
re-encoding; the existing volume, pitch, cadence and non-repetition settings
apply to the replacement set, with the recording-length cadence cap described
above. The earlier WAVs below are retained but unused.

`assets/audio/footsteps/originals/steps1.wav` through `steps4.wav` are byte-for-byte
copies of the supplied FL Studio WAVs. Each is already a short single contact
(0.107–0.321 s), so no artificial splitting was needed. Archived `clips/step_*.wav`
are 44.1 kHz mono PCM16 derivatives: outer silence trimmed at -50 dB, 5 ms attack
and 15 ms release padding, 2 ms/4 ms edge fades. Internal transients are kept.
Gains of +15.5/+13.1/+13.8/+12.1 dB bring their mean levels to roughly -24 dBFS,
with peaks below -4 dBFS, before the quiet runtime gain and 3D attenuation.

## Verification

Run Godot 4.7.2 headless import, then:

```
godot --headless --path . --fixed-fps 60 --script res://tests/footstep_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/greybox_smoke.gd
```

The footstep test uses real character movement and floor physics to cover all
four directions, sprint cadence, stopping, jumping, falling, drift, pitch/gain,
no immediate repeats, animation contacts, distance fallback and a busy voice.
Fixed-fps tests release the audio voice after each observed start because the
audio mixer clock does not accelerate with simulation time.

Manually listen with W/A/S/D, Shift and Space; stop, push into a wall and step
off a ledge. Adjust the gain against music and effects on the intended speakers.
Two-machine RPC audibility remains a separate multiplayer playtest.

The available cached character has Idle/Walk and no Run animation; the existing
player emits `Player animation 'Run_loop' was not found` while sprinting. Audio
still follows actual sprint speed. This component does not replace that asset
or hide its existing warning. Restricted Windows runs may also report a system
root-certificate-store error unrelated to audio.

Verified 2026-11-05 with Godot `4.7.2.stable.steam.ed1daf0bf`: headless import
completed without script errors; `footstep_smoke.gd` passed. The greybox test
reported two failures: missing Run and its expectation of a separate
`TestPlayer/CollisionBody`. Running it against a saved copy of the original
HEAD player scene reproduced both failures. Original WAV SHA-256 hashes match
all four supplied files. No listening or two-machine session was performed.

Replacement OGG set verified 2026-11-05: all ten copied files match source
SHA-256 hashes, import completed with looping disabled, and the footstep smoke
test passed with the recording-length cadence cap. The existing Run warning
and restricted Windows certificate-store error remain unchanged.
