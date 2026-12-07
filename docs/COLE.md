# Cole

Select **Cole** in **Esc → Персонаж (Character)**. The choice saves locally
and applies to the Safehouse, Test Room, and Auirel. Changing characters
retains the player's inventory and rebuilds the body hitboxes and hand rig.

The character scene wraps the supplied GLB, which contains 43 animation clips
and embedded materials. Cole uses his jacket, cuffs, gloves, and watch in
first person. Leather roughness and collar and undershirt clearance are
adjusted for the game's lighting and weapon poses.

The game uses Cole's authored locomotion, airborne poses, weapon actions,
grenade throw, hit reactions, and car animations through the shared player
controller. Each gun retains its own grip and reload timing. The support
hand follows the magazine, cylinder, or other reload target in first person
and on the body seen in mirrors and by other players.

The sedan uses Cole's driver-side entry and exit, wheel grips, relaxed
cruising pose, and look-back pose when reversing. Phone use, hands-up and
search poses, idle turns, glove tug, leaning, punching, carjacking, and
drive-by clips are available in the imported animation library for future
gameplay.

## Verification

- Run `tests/dex_smoke.gd` with `--fixed-fps 60` to sample all 43 Cole clips
  and exercise character switching, movement, weapons, grenades, and restart.
- Run `tests/weapon_handoff_smoke.gd` and `tests/body_fire_pose_smoke.gd`
  for grip, reload, and mirrored firing poses across the weapon roster.
- Run `tests/auirel_vehicle_smoke.gd` for the sedan entry, wheel grips,
  driving styles, and exit.
- To check a packaged Steam session, start two builds with lobby protocol
  v25. Host a Test Room session and join from the second build. Select Cole
  on the guest, draw and reload a gun, and check the host's view of Cole.
  Repeat with the host selecting Cole and the guest observing.
