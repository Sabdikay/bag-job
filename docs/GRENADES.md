# Grenades

In Test Room, aim at an item on the west crate near the Arms Dealer and press
**E** to take it. The rack stays stocked. In Auirel, use **E** on the item at
the Arms Dealer’s stall behind the jewelry store. Each grenade costs $50 in
pocket cash. The banknote beside the pistol stand gives $150.

Press **3** to equip, **3** again to cycle through the types you have, and
**left click** to throw. Press **0** to return to bare hands. The grenade slot
shows the selected type and its remaining count. The release consumes one and
starts a 1.8-second fuse. Round restart clears thrown grenades and clouds as
well as inventory.

| Type | In-game effect |
| --- | --- |
| Frag | Deals up to 100 HP at close range and falls off to zero at 5.5 m. Solid cover can block the blast. |
| Smoke | Expands to about 3.8 m and clears after roughly 12 seconds. Dense smoke obscures the player’s view and blocks NPC sight checks. |
| Flash | Temporarily blinds players and NPCs out to 9 m. Looking toward the flash gives the strongest effect. Looking away reduces it, and solid cover can block it. |

Frag and flash can shatter exposed glass within 4.2 m. Fragments leave the
door and storefront frames in place. Each type has its own throw prop, sound,
and burst effect.

## Verification

Run `tests/grenades_smoke.gd` for pickups, shop pricing, the throw, restart,
damage and cover, smoke and flash, and Auirel glass. Run
`tests/guard_ai_smoke.gd` for smoke and flash against combat guard vision.
Run `tests/grenades_network_smoke.gd` in two local Godot processes with
`-- --grenade-host` and `-- --grenade-client` for guest stock, a replicated
throw and smoke cloud, flash feedback, guest frag damage and death, and
restart cleanup.

For a packaged co-op check, join a private Test Room session as a guest.
Have the guest take and throw smoke, then walk both players into it and watch
it fade. Throw a flash while one player faces it and the other looks away.
Have the host restart while a grenade is in flight and check both clients for
cleared inventory and effects. Auirel’s merchant is in the offline level.
