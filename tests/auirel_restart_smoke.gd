extends SceneTree
## Godot --headless --path . --fixed-fps 60 --script res://tests/auirel_restart_smoke.gd

const AUIREL := "res://scenes/levels/auirel.tscn"
const WINDOW := "StorefrontWindows/WestOuter"
const DISPLAY := "Furniture/Showroom/WestRingIsland"
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if change_scene_to_file(AUIREL) != OK:
		push_error("Could not load Auirel")
		quit(1)
		return
	await scene_changed
	var settings := root.get_node("SettingsMenu") as CanvasLayer
	var preferences := root.get_node("GameSettings")
	var previous_volume: float = preferences.master_volume
	preferences.master_volume = 0.37
	var restart := settings.get_node("%RestartRoundButton") as Button
	var dialog := settings.get_node("RestartConfirmation") as ConfirmationDialog
	var loading := settings.get_node("LoadingOverlay") as Control
	for cycle: int in 2:
		var old_level := current_scene
		var player := old_level.get_node("TestPlayer") as CharacterBody3D
		var spawn: Transform3D = player._spawn_transform
		await _dirty_round(old_level, player)
		settings.open_settings()
		_check(not restart.disabled, "Auirel enables restart from the menu after player death")
		restart.pressed.emit()
		_check(dialog.visible and dialog.dialog_text.contains("Auirel"), "Restart opens the Auirel confirmation")
		if cycle == 0:
			dialog.get_cancel_button().pressed.emit()
			await process_frame
			_check(not dialog.visible and current_scene == old_level and player._is_dead
				and old_level.get_node(WINDOW).broken and old_level.rings > 0,
				"Cancel keeps the dead player, broken glass and collected jewelry")
			restart.pressed.emit()
		dialog.get_ok_button().pressed.emit()
		_check(loading.visible and paused, "Confirm shows the loading overlay and pauses the old round")
		# Duplicate signals must not enqueue another reload.
		dialog.confirmed.emit()
		var deadline := Time.get_ticks_msec() + 60000
		while loading.visible and Time.get_ticks_msec() < deadline:
			await process_frame
		if not is_instance_valid(current_scene) or current_scene == old_level or current_scene.scene_file_path != AUIREL:
			_check(false, "Confirm replaces the scene with a fresh Auirel instance")
			break
		var fresh := current_scene
		var fresh_player := fresh.get_node("TestPlayer") as CharacterBody3D
		_check(not is_instance_valid(old_level) and not settings.visible and not loading.visible and not paused,
			"Restart frees the old round and returns to gameplay")
		_check(fresh_player.global_position.distance_to(spawn.origin) < 0.12 and not fresh_player._is_dead
			and fresh_player._health == fresh_player.maximum_health and not fresh_player._collision_shape().disabled,
			"The player comes back healthy at the Auirel spawn")
		_check(fresh_player.pocket_cash == 1000 and fresh_player._owned_weapons.is_empty()
			and fresh_player.grenade_stock == Vector3i.ZERO and fresh_player.joint_stock == 0
			and not fresh.get_node("PistolStand").taken, "Starting cash and equipment stands are restored")
		_check(fresh.rings == 0 and fresh.necklaces == 0 and fresh.get_node("JewelryBags").get_child_count() == 0
			and not fresh.get_node(DISPLAY).broken and not fresh.get_node(WINDOW).broken
			and not fresh.get_node(WINDOW).get_glass_collision().disabled
			and fresh.get_node("FrontDoors").open_fraction == 0.0, "Loot, glazing and doors reset")
		var population := fresh.get_node("Population")
		_check(population.ready_to_live and population.actors.size() == 18,
			"Restart finishes loading with the ambient NPCs already present")
		if not population.ready_to_live:
			break
		var dispatch := fresh.get_node("PoliceDispatch") as AuirelPoliceDispatch
		var guard := population.actors[&"security"] as AuirelAmbientActor
		_check(not guard.persona.is_dead() and dispatch.calls_sent == 0 and dispatch.units.size() == 2
			and dispatch.units.all(func(unit: AuirelPoliceUnit) -> bool: return not unit.is_responding()),
			"NPCs and police response start fresh")
		_check(is_equal_approx(preferences.master_volume, 0.37), "Personal settings survive restart")
	preferences.master_volume = previous_volume
	if is_instance_valid(current_scene):
		current_scene.queue_free()
		await process_frame
	print("Auirel restart smoke: %d failures" % _failures)
	quit(0 if _failures == 0 else 1)


func _dirty_round(level: Node, player: CharacterBody3D) -> void:
	player.set_physics_process(false)
	var population := level.get_node("Population")
	if not population.ready_to_live:
		await population.population_ready
	var doors := level.get_node("FrontDoors") as AuirelRearDoors
	_check(doors.request_toggle(player), "The player opens the entrance before restarting")
	_check(level.get_node(WINDOW).break_glass(), "A storefront window breaks before restarting")
	var display := level.get_node(DISPLAY) as AuirelDisplayCase
	player.global_position = display.global_position + Vector3(0, 0.025, 1.12)
	_check(display.break_glass(), "A case can be opened before restarting")
	for child: Node in display.get_children():
		if child is AuirelJewelryPickup and child.interact(player):
			break
	_check(level.rings > 0 and level.get_node("JewelryBags").get_child_count() == 1, "The old round has collected jewelry")
	_check(level.get_node("PistolStand").interact(player), "The old round has a taken weapon")
	player.pocket_cash = 250
	player.grenade_stock = Vector3i(2, 0, 0)
	player.joint_stock = 1
	var guard := population.actors[&"security"] as AuirelAmbientActor
	guard.apply_weapon_damage(1000.0, "head")
	population.gunfire_reported.emit(player.global_position + Vector3.UP, player)
	_check(guard.persona.is_dead() and level.get_node("PoliceDispatch").calls_sent == 1,
		"The old round has a dead NPC and a radio call")
	await physics_frame
	await physics_frame
	_check(doors.open_fraction > 0.0, "The entrance starts opening in the old round")
	player.apply_weapon_damage(1000.0, "head")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
