class_name ZombieModeController
extends Node3D
## Manages Night Zombie Mode waves, starter Glock + flashlight loadout, barricade resets, and HUD.

const GLOCK_SCENE: PackedScene = preload("res://scenes/objects/glock_weapon.tscn")
const WALKER_SCENE: PackedScene = preload("res://scenes/characters/zombie_walker.tscn")
const RUNNER_SCENE: PackedScene = preload("res://scenes/characters/zombie_runner.tscn")
const BRUTE_SCENE: PackedScene = preload("res://scenes/characters/zombie_brute.tscn")
const BARREL_SCENE: PackedScene = preload("res://scenes/objects/zombie_bio_barrel.tscn")
const WAVE_START_SOUNDS: Array[AudioStream] = [
	preload("res://assets/audio/zombie/wave_hit_bassy.wav"),
	preload("res://assets/audio/zombie/wave_hit_deep.wav"),
]

const MAX_ALIVE_ZOMBIES: int = 12
const MAX_CORPSES: int = 6
const BREAK_DURATION: float = 25.0
const STARTING_CASH: int = 250

enum Phase { WARMUP, ACTIVE, BREAK, GAME_OVER }

@onready var _player: CharacterBody3D = $TestPlayer
@onready var _world_env: WorldEnvironment = $WorldEnvironment
@onready var _moon_light: DirectionalLight3D = $MoonLight
@onready var _nav_region: NavigationRegion3D = $NavigationRegion3D
@onready var _spawns_root: Node3D = $ZombieSpawns
@onready var _zombies_root: Node3D = $Zombies
@onready var _barricades_root: Node3D = $Barricades
@onready var _barrels_root: Node3D = $BioBarrels

var hud: ZombieModeHUD
var current_wave: int = 0
var phase: Phase = Phase.WARMUP
var kills: int = 0
var headshots: int = 0
var _spawn_queue: Array[int] = []
var _alive_zombies: Array[ZombieController] = []
var _corpses: Array[ZombieController] = []
var _phase_timer: float = 1.6
var _spawn_timer: float = 0.0
var _spawn_index: int = 0
var _barrel_transforms: Array[Transform3D] = []
var _alarm_audio: AudioStreamPlayer
var _warmup_rig: Node3D
var _warmup_frames_left: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if _world_env != null and _world_env.environment != null:
		_world_env.environment = _world_env.environment.duplicate()
	var gs := get_node_or_null("/root/GameSettings")
	if gs != null and gs.has_signal(&"graphics_settings_changed"):
		gs.connect(&"graphics_settings_changed", _apply_graphics_settings)
	_apply_graphics_settings()

	_alarm_audio = AudioStreamPlayer.new()
	_alarm_audio.bus = &"SFX"
	_alarm_audio.volume_db = -8.0
	add_child(_alarm_audio)

	for child: Node in _barrels_root.get_children():
		if child is Node3D:
			_barrel_transforms.append((child as Node3D).transform)

	hud = ZombieModeHUD.new()
	hud.name = "ZombieModeHUD"
	add_child(hud)
	hud.restart_requested.connect(restart_mode)
	hud.menu_requested.connect(_open_settings_menu)

	_bake_navigation()
	ZombieVisual.prewarm()
	BulletWound._ensure_resources()
	_equip_starter_gear.call_deferred()
	_start_shader_warmup.call_deferred()


func _apply_graphics_settings() -> void:
	var gs := get_node_or_null("/root/GameSettings")
	if gs == null or _world_env == null or _world_env.environment == null:
		return
	var env := _world_env.environment
	var renderer := RenderingServer.get_current_rendering_method()
	env.ssao_enabled = gs.ssao_enabled and renderer != "mobile"
	# Skip SSIL in Zombie Night: moon + flashlight lighting preserves mood without
	# the ~15 ms Forward+ screen-space indirect bounce pass.
	env.ssil_enabled = false
	env.glow_enabled = gs.glow_enabled
	if _moon_light != null:
		_moon_light.shadow_enabled = gs.shadow_quality != gs.ShadowQuality.OFF


func _bake_navigation() -> void:
	if _nav_region == null or _nav_region.navigation_mesh == null:
		return
	# Exclude barricades and barrels so paths route cleanly through all 4 doorways.
	_nav_region.navigation_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	_nav_region.navigation_mesh.geometry_source_group_name = &"zombie_nav_static"
	_nav_region.bake_navigation_mesh(false)


func _equip_starter_gear() -> void:
	if not is_instance_valid(_player):
		return
	_player.set("allow_shoulder_flashlight", true)
	_player.set("suppress_cash_pocket_reach", true)
	_player.set("_cash_reach_time", 0.0)
	_player.set("flashlight_on", true)
	_player.set("starting_pocket_cash", STARTING_CASH)
	_player.set("pocket_cash", STARTING_CASH)
	_player.set("_restart_input_blocked", false)
	var player_hb := _player.get_node_or_null(^"DamageHitboxes") as HumanoidHitboxController
	if player_hb != null:
		player_hb.rebuild_skin_wounds = false
	var packing_hud := _player.get_node_or_null(^"CashPackingHUD") as CanvasLayer
	if packing_hud != null:
		packing_hud.visible = false
	if not _player.owns_weapon(PistolWeapon.Kind.GLOCK):
		var glock := GLOCK_SCENE.instantiate() as GlockWeapon
		if _player.equip_pistol(glock, false):
			_player.server_set_weapon_module(HK416Model.Module.FLASHLIGHT, true)
			_player.call("_update_pistol_presentation", 0.0)
		else:
			glock.queue_free()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show_banner("НОЧНОЙ КАРАНТИН · [V] Фонарь  ·  [T] Глушитель", 3.6)
	_refresh_hud()


func _process(delta: float) -> void:
	if _warmup_frames_left > 0:
		_warmup_frames_left -= 1
		if _warmup_frames_left <= 0 and is_instance_valid(_warmup_rig):
			_warmup_rig.queue_free()
			_warmup_rig = null
	if not is_instance_valid(_player):
		return
	if _player.get("_is_dead") and phase != Phase.GAME_OVER:
		_enter_game_over()
		return
	_refresh_hud()
	if not multiplayer.is_server():
		return

	match phase:
		Phase.WARMUP, Phase.BREAK:
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				start_next_wave()
		Phase.ACTIVE:
			_process_active_wave(delta)


func _process_active_wave(delta: float) -> void:
	if not _spawn_queue.is_empty() and _alive_zombies.size() < MAX_ALIVE_ZOMBIES:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			var kind := _spawn_queue.pop_front() as int
			spawn_zombie(kind)
			_spawn_timer = maxf(0.55, 1.35 - float(current_wave - 1) * 0.10)
	if _spawn_queue.is_empty() and _alive_zombies.is_empty():
		phase = Phase.BREAK
		_phase_timer = BREAK_DURATION
		hud.show_banner("Волна %d отражена! Закупка [E] и починка (%.0f сек)" % [current_wave, BREAK_DURATION], 4.5)


func start_next_wave() -> void:
	current_wave += 1
	phase = Phase.ACTIVE
	_spawn_timer = 0.25
	_spawn_queue = _build_wave_roster(current_wave)
	if current_wave > 1 and current_wave % 2 == 1:
		_respawn_missing_barrels()
	if _alarm_audio != null:
		_alarm_audio.stream = WAVE_START_SOUNDS[(current_wave - 1) % WAVE_START_SOUNDS.size()]
		if DisplayServer.get_name() != "headless":
			_alarm_audio.play()
	hud.show_banner("ВОЛНА %d" % current_wave, 2.8)
	_refresh_hud()


func _build_wave_roster(wave: int) -> Array[int]:
	var roster: Array[int] = []
	var total := 6 if wave == 1 else (10 if wave == 2 else mini(28, 8 + wave * 3))
	for i: int in total:
		if wave >= 3 and (i + 1) % 5 == 0:
			roster.append(ZombieController.Archetype.BRUTE)
		elif wave == 1:
			roster.append(ZombieController.Archetype.RUNNER if i == total - 1 else ZombieController.Archetype.WALKER)
		else:
			var roll := _rng.randf()
			roster.append(ZombieController.Archetype.RUNNER if roll < 0.42 else ZombieController.Archetype.WALKER)
	return roster


func spawn_zombie(archetype: int, custom_transform: Transform3D = Transform3D.IDENTITY) -> ZombieController:
	var scene: PackedScene = WALKER_SCENE
	match archetype:
		ZombieController.Archetype.RUNNER:
			scene = RUNNER_SCENE
		ZombieController.Archetype.BRUTE:
			scene = BRUTE_SCENE
	var zombie := scene.instantiate() as ZombieController
	zombie.archetype = archetype as ZombieController.Archetype
	var wave_num := maxi(1, current_wave)
	zombie.health_scale = minf(1.0 + float(wave_num - 1) * 0.12, 2.2)
	zombie.speed_scale = minf(1.0 + float(wave_num - 1) * 0.04, 1.35)
	_zombies_root.add_child(zombie)
	if custom_transform != Transform3D.IDENTITY:
		zombie.global_transform = custom_transform
	else:
		var spawn_node := _next_spawn_marker()
		if spawn_node != null:
			var jitter := Vector3(_rng.randf_range(-0.6, 0.6), 0.0, _rng.randf_range(-0.6, 0.6))
			zombie.global_position = spawn_node.global_position + jitter
			zombie.look_at_from_position(zombie.global_position, Vector3.ZERO, Vector3.UP)
			zombie.rotate_y(PI)
	zombie.zombie_killed.connect(_on_zombie_killed)
	_alive_zombies.append(zombie)
	return zombie


func _next_spawn_marker() -> Node3D:
	if _spawns_root == null or _spawns_root.get_child_count() == 0:
		return null
	var count := _spawns_root.get_child_count()
	var idx := _spawn_index % count
	_spawn_index += 1
	return _spawns_root.get_child(idx) as Node3D


func _on_zombie_killed(zombie: ZombieController, headshot: bool) -> void:
	_alive_zombies.erase(zombie)
	_corpses.append(zombie)
	while _corpses.size() > MAX_CORPSES:
		var oldest := _corpses.pop_front() as ZombieController
		if is_instance_valid(oldest):
			oldest.queue_free()
	kills += 1
	if headshot:
		headshots += 1
	if is_instance_valid(_player):
		var reward := zombie.cash_reward + (zombie.headshot_bonus if headshot else 0)
		_player.set("pocket_cash", int(_player.get("pocket_cash")) + reward)
	_refresh_hud()


func _respawn_missing_barrels() -> void:
	var barrels: Array[ZombieBioBarrel] = []
	for child: Node in _barrels_root.get_children():
		var barrel := child as ZombieBioBarrel
		if barrel != null:
			barrels.append(barrel)
	if barrels.size() == _barrel_transforms.size():
		for i: int in barrels.size():
			barrels[i].transform = _barrel_transforms[i]
			barrels[i].reset_barrel()
		return
	for barrel: ZombieBioBarrel in barrels:
		barrel.queue_free()
	for xf: Transform3D in _barrel_transforms:
		var barrel := BARREL_SCENE.instantiate() as ZombieBioBarrel
		barrel.transform = xf
		_barrels_root.add_child(barrel)


func _enter_game_over() -> void:
	phase = Phase.GAME_OVER
	var crate := get_node_or_null(^"ArmoryCrate") as ZombieArmoryCrate
	if crate != null:
		crate.close_menu()
	hud.show_game_over(current_wave, kills, headshots)


func restart_mode() -> void:
	var settings := get_node_or_null("/root/SettingsMenu")
	if settings != null and settings.has_method("_load_offline_level"):
		settings.call("_load_offline_level", "res://scenes/levels/zombie_night.tscn", true)


func _open_settings_menu() -> void:
	var settings := get_node_or_null("/root/SettingsMenu")
	if settings != null and settings.has_method("open_settings"):
		settings.call("open_settings")


func _refresh_hud() -> void:
	if hud == null or not is_instance_valid(_player):
		return
	var remaining := _alive_zombies.size() + _spawn_queue.size()
	hud.update_stats(
		current_wave,
		remaining,
		kills,
		headshots,
		int(_player.get("pocket_cash")),
		bool(_player.get("flashlight_on")),
		int(phase),
		_phase_timer
	)


func _unhandled_input(event: InputEvent) -> void:
	if phase != Phase.BREAK or not multiplayer.is_server():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				_phase_timer = 0.0
				start_next_wave()


func _start_shader_warmup() -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(_player):
		return
	var cam := _player.get_node_or_null(^"Camera3D") as Camera3D
	if cam == null:
		return
	_warmup_rig = Node3D.new()
	_warmup_rig.name = "ShaderWarmupRig"
	_warmup_rig.position = Vector3(0.0, 0.0, -1.5)
	_warmup_rig.scale = Vector3.ONE * 0.002
	cam.add_child(_warmup_rig)
	for entry: Dictionary in ZombieVisual.collect_warmup_entries():
		if entry.has("bones"):
			var sk := Skeleton3D.new()
			var bnames: Array = entry["bones"]
			var brests: Array = entry["rests"]
			for bi: int in bnames.size():
				var idx := sk.add_bone(bnames[bi])
				if idx >= 0:
					sk.set_bone_rest(idx, brests[bi])
			_warmup_rig.add_child(sk)
			var mi := MeshInstance3D.new()
			mi.mesh = entry["mesh"] as Mesh
			mi.skin = entry["skin"] as Skin
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			sk.add_child(mi)
		else:
			var mi := MeshInstance3D.new()
			mi.mesh = entry["mesh"] as Mesh
			var mat := entry.get("material") as Material
			if mat != null:
				mi.set_surface_override_material(0, mat)
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			_warmup_rig.add_child(mi)
	var wound := BulletWound.new()
	wound.show_stain = true
	_warmup_rig.add_child(wound)
	wound.start(false)
	var burst := GrenadeBurst.new()
	burst.kind = GrenadeModel.Kind.FRAG
	burst.vehicle_blast = true
	_warmup_rig.add_child(burst)
	var burst_sound := burst.get_child(0) as AudioStreamPlayer3D
	if burst_sound != null:
		burst_sound.stop()
		burst_sound.volume_db = -80.0
	_warmup_frames_left = 3


func _exit_tree() -> void:
	ZombieVisual.clear_caches()
	BulletWound.clear_shared_resources()
