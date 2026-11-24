# Grenades

In Test Room, aim at an item on the west crate near the Arms Dealer and press
**E** to take it. The rack stays stocked. In Auirel, approach the Arms Dealer
behind the jewelry store and press **E** to open his menu. Select frag, smoke,
or flash and click **Buy** to order a grenade for $50. He opens his coat and
shows the selected grenade before handing it over. Stay close until the item
reaches your inventory and the sale charges you. A new Auirel visit starts
with $1,000, and returning from Test Room restores the balance from that visit.

Press **4** to equip, then press **4** again or scroll to cycle through the
types you have. Hold **left mouse** to pull the pin. Release the button to throw. A quick
click finishes the pin pull before throwing. Press **3** before releasing to
holster without using one. The grenade group shows the remaining count for
each type you have. The off hand follows the pin ring, then the throwing arm
winds up and follows through across the body. The larger grenade keeps its
in-hand size in flight. It leaves the visible release point, sheds its lever,
and follows a longer arc in the aimed direction. Standing throws travel farther
than crouched throws, and both inherit player movement. The recorded pin sound
uses a short metal scrape and click from the supplied reload recording. The
scrape leads into the click as the pin clears. The off hand keeps hold of
the ring until it is stowed, then lowers out of view. The throwing hand
rolls palm-down into release and follows through across the view. The lever makes a
separate snap on release.
The throw consumes one grenade and starts the 1.8-second fuse.
Frags roll on a rounded shell, while the smoke and flash canisters
tumble and land on their sides or ends. The spent canisters keep moving and vent
after detonation. Fast ricochets lose speed when they
hit a hard surface. Round restart clears thrown grenades
and clouds as well as inventory.

The rack, dealer’s coat and handoffs, and player all use the same three GLBs
from the [Cartoon Grenades pack](../assets/weapons/cartoon_grenades/README.md).
Each uses the authored `Idle`, `PullPin`, and `Release` clips where applicable.
The project’s grenade controller owns the fuse, physics and gameplay effects.

| Type | In-game effect |
| --- | --- |
| Frag | Deals up to 100 HP at close range and falls off to zero at 8 m. The expanding fireball is followed by embers, smoke and a wide sweep of dust near the ground. Forward+ and Mobile show a short-lived scorch mark on the surface below the blast. Exposed loose props are knocked away. Solid cover shields actors. |
| Smoke | Expands to about 3.8 m and clears after roughly 17 seconds. Dense smoke obscures the player’s view and blocks NPC sight checks. |
| Flash | Temporarily blinds players and NPCs within 14 m of the detonation, even through walls and while facing away. The entire screen goes white for 1.25 seconds before fading. |

Glass has a separate damage range of 2.6 m for frag and 1.35 m for flash.
The range is measured to the nearest point on the glass. A blast at the
entrance can break both nearby door panes while distant storefront windows
stay intact. Display glazing and the restroom mirror can also break when a
grenade detonates close to them. The door and storefront frames stay in place.
Fragments scatter away from the blast and each pane plays the glass-break
sound. Each grenade type has its own throw prop, sound and burst effect.

## Verification

Run `tests/grenades_smoke.gd` for pickups, direct dealer handoffs, pin and release clips, physical
flight and impacts, restart, damage and cover, flash timing, and Auirel glass. Run
`tests/guard_ai_smoke.gd` for smoke and flash against combat guard vision.
Run `tests/grenades_network_smoke.gd` in two local Godot processes with
`-- --grenade-host` and `-- --grenade-client` for guest stock, a replicated
throw with both handling sounds, a smoke cloud, flash feedback, guest frag damage and death, and
restart cleanup.

For a packaged co-op check, use the same build on both peers and join a
private Test Room session as a guest. Have the guest take smoke, hold left
mouse through the pin pull, then release to throw. Check the hand motion
on both screens, listen for the pin and lever, and confirm the inventory drops
by one on release. Walk both players into the cloud and watch it fade. Throw
a flash with one player behind a wall and facing away. Both screens should
go fully white when both players are within 14 m of the detonation.
Have the host restart while a grenade is in flight and check both clients for
cleared inventory and effects. Auirel’s merchant is in the offline level.
