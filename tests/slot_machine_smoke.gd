extends SceneTree
## Offline: --fixed-fps 60. ENet: run two processes with -- --slot-host and -- --slot-guest.

const PORT := 17965
const BANKROLL := 137
const NET_WAGER := 37

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/greybox_test_room.tscn")
	await scene_changed
	var world := current_scene as NetworkWorld
	var args := OS.get_cmdline_user_args()
	if "--slot-host" in args or "--slot-guest" in args:
		await _network(world, "--slot-host" in args)
	else:
		await _offline(world)
	world.leave_session(false)
	world.queue_free()
	await process_frame
	print("Slot machine smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _offline(world: NetworkWorld) -> void:
	world.play_offline()
	var slot := world.get_node("Props/SlotMachine") as SlotMachine
	var actor := world.get_node("TestPlayer") as CharacterBody3D
	var menu := world.get_node("SlotMachineMenu") as CanvasLayer
	actor.set_physics_process(false)
	var note := world.get_node("Props/MoneyDisplay/BanknoteSingle") as LooseCashPickup
	actor.position = Vector3(5.7, 0, -4.6)
	actor.camera.look_at(note.global_position)
	await physics_frame
	actor._request_interaction()
	var bankroll: int = actor.pocket_cash
	_check(bankroll == note.cash_amount and bankroll > 0, "Ordinary loose cash funds the slot machine")
	slot.request_spin(1)
	_check(actor.pocket_cash == bankroll and not slot.busy, "Host rejects a wager away from the cabinet")
	_aim_at_slot(actor, slot)
	await physics_frame
	actor._request_interaction()
	_check(menu.visible and actor._interaction_menu_open, "E on the physical cabinet opens the wager menu")
	if not menu.visible:
		return
	slot.request_spin(0)
	slot.request_spin(-1)
	slot.request_spin(bankroll + 1)
	_check(not slot.busy and actor.pocket_cash == bankroll, "Host rejects zero, negative, and unaffordable wagers")
	menu._max.pressed.emit()
	_check(menu._amount.text == str(bankroll), "Max enters the complete pocket balance")
	menu._spin.pressed.emit()
	slot.request_spin(bankroll)
	_check(slot.busy and actor.pocket_cash == 0 and slot._wager == bankroll, "An all-in spin charges exactly once")
	var stops := slot._stops
	await create_timer(0.42).timeout
	_check(slot.busy and float(slot.get_node("Cabinet")._reels[0].stop) > 11.0, "The physical reels move before the result")
	menu.close_menu()
	await create_timer(SlotMachine.SPIN_TIME).timeout
	var payout := bankroll * SlotMachine.payout_multiplier(stops)
	_check(not slot.busy and actor.pocket_cash == payout, "Closing the menu preserves the accepted spin and settles the exact payout")
	_check(_display_stops(slot) == stops, "Visible reels stop on the drawn symbols")
	_check(SlotMachine.payout_multiplier(Vector3i(11, 11, 11)) == 100
		and SlotMachine.payout_multiplier(Vector3i(0, 3, 1)) == 1
		and SlotMachine.payout_multiplier(Vector3i(11, 0, 1)) == 0,
		"The jackpot, pair refund, and unmatched line use the published payouts")
	actor.pocket_cash = bankroll
	actor._request_interaction()
	menu._spin.pressed.emit()
	var old_id := slot.get_instance_id()
	_check(slot.busy and world.restart_round(), "Restart can interrupt the cabinet animation")
	await create_timer(SlotMachine.SPIN_TIME + 0.2).timeout
	var fresh := world.get_node("Props/SlotMachine") as SlotMachine
	_check(fresh.get_instance_id() != old_id and not fresh.busy and not menu.visible and actor.pocket_cash == 0,
		"Round restart rebuilds the cabinet, closes its menu, and clears the pending payout")


func _network(world: NetworkWorld, host: bool) -> void:
	var result := world.host_enet(PORT) if host else world.join_enet("127.0.0.1", PORT)
	_check(result == OK, "ENet starts")
	if result != OK:
		return
	var slot := world.get_node("Props/SlotMachine") as SlotMachine
	var menu := world.get_node("SlotMachineMenu") as CanvasLayer
	var guest := await _wait_for_guest(world)
	_check(is_instance_valid(guest), "Both peers see the guest")
	if not is_instance_valid(guest):
		return
	if host:
		_aim_at_slot(guest, slot)
		guest.pocket_cash = BANKROLL
	else:
		for frame: int in 240:
			await physics_frame
			if guest.pocket_cash == BANKROLL and slot.can_reach(guest):
				break
		world.submit_player_input(Vector2.ZERO, false, false, PI, 0.0)
		await create_timer(0.2).timeout
		world.request_interaction(slot)
		for frame: int in 150:
			if menu.visible:
				break
			await physics_frame
		_check(menu.visible, "Guest interaction opens its own menu through the host")
		if not menu.visible:
			return
		slot.request_spin(BANKROLL + 999)
		await create_timer(0.18).timeout
		_check(guest.pocket_cash == BANKROLL and not slot.busy, "Host rejects an over-budget guest request sent outside the menu")
		menu._amount.text = str(NET_WAGER)
		menu._spin.pressed.emit()
		slot.request_spin(NET_WAGER)
	for frame: int in 360:
		await physics_frame
		if slot.busy and guest.pocket_cash == BANKROLL - NET_WAGER:
			break
	_check(slot.busy and guest.pocket_cash == BANKROLL - NET_WAGER, "Both peers see a single guest wager deducted")
	var stops := slot._stops
	var expected := BANKROLL - NET_WAGER + NET_WAGER * SlotMachine.payout_multiplier(stops)
	for frame: int in 240:
		await physics_frame
		if not slot.busy and guest.pocket_cash == expected:
			break
	_check(not slot.busy and guest.pocket_cash == expected and _display_stops(slot) == stops,
		"Host and guest agree on the settled reels and wallet")
	if host:
		_check(not menu.visible and int(world.get_node("TestPlayer").pocket_cash) == 0, "Guest requests do not open or charge the host's player")
		await create_timer(0.5).timeout
	else:
		_check(menu.visible and not menu._pending, "Guest receives its final result")


func _wait_for_guest(world: NetworkWorld) -> CharacterBody3D:
	for frame: int in 420:
		for actor: CharacterBody3D in world._peer_players.values():
			actor.set_physics_process(false)
			if actor.owner_peer_id != 1:
				return actor
		await physics_frame
	return null


func _aim_at_slot(actor: CharacterBody3D, slot: SlotMachine) -> void:
	actor.global_position = slot.to_global(Vector3(0, 0, 1.85))
	actor._look_yaw = PI
	actor.rotation.y = PI
	actor.camera.look_at(slot.focus_point())
	actor._look_pitch = actor.camera.rotation.x


func _display_stops(slot: SlotMachine) -> Vector3i:
	var reels: Array[Control] = slot.get_node("Cabinet")._reels
	return Vector3i(roundi(reels[0].stop), roundi(reels[1].stop), roundi(reels[2].stop))


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
