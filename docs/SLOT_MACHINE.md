# Lucky Sevens

In Test Room, the slot machine stands on the south wall, east of the
extraction pad. Pick up cash from the showroom money display, aim at the
cabinet, and press **E**. Enter any whole-dollar wager from $1 through your
available pocket cash. **Max** fills in the full balance. Press **Spin** or
Enter. **Esc** closes the menu and returns movement and look controls.

The center line pays the following multiples of the wager. Payouts include
any returned stake.

| Result | Payout |
| --- | --- |
| 777 | 100× |
| Three diamonds | 60× |
| Three bars | 25× |
| Three bells | 12× |
| Three cherries | 8× |
| Three lemons | 5× |
| Any pair | 1× |
| Three different symbols | 0× |

The host debits the wager once, draws three independent stops using Godot's
cryptographic random bytes, and credits the payout after the reels stop.
Each reel has sixteen stops with five lemons, four cherries, three bells,
two bars, one diamond, and one seven. The payout table returns about 93.5%
of wagers on average across all possible draws. Winnings are pocket cash
with a balance ceiling of $999,999,999,999.

Closing the menu leaves the accepted spin running. A dead or disconnected
player forfeits an unpaid result under the room's unsecured cash rules.
Whole-room restart rebuilds the cabinet and clears the outstanding wager
with the rest of the round.

## Verification

Run the offline smoke test with Godot 4.7.2.

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/slot_machine_smoke.gd
```

Run two local Godot processes with the same script and append
`-- --slot-host` to one and `-- --slot-guest` to the other. For a packaged
co-op check, have the guest collect a note and spin a small portion of their
wallet. Confirm both players see the same reels, only the guest's wallet
changes, and a host restart during a spin closes the menu and clears cash.
