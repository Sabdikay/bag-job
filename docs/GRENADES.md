# Grenades

In Test Room, aim at an item on the west crate near the Arms Dealer and press
**E** to take it. The rack stays stocked. In Auirel, approach the Arms Dealer
behind the jewelry store and press **E** to open his menu. Select frag, smoke,
or flash and click **Buy** to order a grenade for $50. He opens his coat and
shows the selected grenade before handing it over. Stay close until the item
reaches your inventory and the sale charges you. A new Auirel visit starts
with $1,000, and returning from Test Room restores the balance from that visit.

Press **3** to equip, **3** again to cycle through the types you have, and
**left click** to throw. Press **0** to return to bare hands. The grenade slot
shows the selected type and its remaining count. The release consumes one and
starts a 1.8-second fuse. The torso winds up, the hand accelerates into the
release, and the arm follows through across the body. The projectile starts
at the throw pose, arcs in the aimed direction and inherits player movement.
Frags roll on a rounded shell, while the smoke and flash canisters
tumble and land on their sides or ends. Fast ricochets lose speed when they
hit a hard surface. Round restart clears thrown grenades
and clouds as well as inventory.

| Type | In-game effect |
| --- | --- |
| Frag | Deals up to 100 HP at close range and falls off to zero at 7 m. The brief fireball is followed by embers, smoke and a low sweep of dust near the ground. Exposed loose props are knocked away. Solid cover shields actors. |
| Smoke | Expands to about 3.8 m and clears after roughly 12 seconds. Dense smoke obscures the player’s view and blocks NPC sight checks. |
| Flash | Temporarily blinds players and NPCs out to 9 m. A strong direct hit makes the entire screen white for 1.25 seconds before fading. Looking away reduces the effect, and solid cover can block it. |

Frag shatters every breakable pane within 7 m. Flash shatters panes within
4.2 m. The range is measured to the nearest point on the glass, so one blast
can take out both front-door panes, the windows, sidelights and display
glazing in the same area. A blast near the restroom can also shatter its
mirror. The door and storefront frames stay in place.
Fragments scatter away from the blast and each pane plays the glass-break
sound. Each grenade type has its own throw prop, sound and burst effect.

## Verification

Run `tests/grenades_smoke.gd` for pickups, direct dealer handoffs, throw phases, physical
flight and impacts, restart, damage and cover, flash timing, and Auirel glass. Run
`tests/guard_ai_smoke.gd` for smoke and flash against combat guard vision.
Run `tests/grenades_network_smoke.gd` in two local Godot processes with
`-- --grenade-host` and `-- --grenade-client` for guest stock, a replicated
throw and smoke cloud, flash feedback, guest frag damage and death, and
restart cleanup.

For a packaged co-op check, use the same build on both peers and join a
private Test Room session as a guest. Have the guest take and throw smoke and
check the throw motion on both screens. Walk both players into the cloud and
watch it fade. Throw a flash while one player faces it and the other looks away.
Have the host restart while a grenade is in flight and check both clients for
cleared inventory and effects. Auirel’s merchant is in the offline level.
