class_name AR15Weapon
extends PistolWeapon

const MAGAZINE_SIZE := 20
const ROUNDS_PER_MINUTE := 800
const SHOT_INTERVAL := 60.0 / ROUNDS_PER_MINUTE
const SPRAY_STRENGTH := 0.70
const SPRAY_RISE_TIME := 0.060
const SPRAY_RECOVERY_START := 0.105
const SPRAY_RECOVERY_END := 0.34
# Cumulative yaw and pitch in degrees for each shot in a full magazine.
const SPRAY_PATTERN: Array[Vector2] = [
	Vector2(0.00, 0.00), Vector2(0.25, 0.58), Vector2(0.65, 1.15), Vector2(1.06, 1.82),
	Vector2(1.40, 2.50), Vector2(1.64, 3.12), Vector2(1.48, 3.66), Vector2(1.05, 4.07),
	Vector2(0.40, 4.36), Vector2(-0.40, 4.58), Vector2(-1.16, 4.75), Vector2(-1.76, 4.84),
	Vector2(-2.04, 4.92), Vector2(-1.93, 5.00), Vector2(-1.42, 5.06), Vector2(-0.70, 5.00),
	Vector2(0.12, 4.90), Vector2(0.88, 4.98), Vector2(1.42, 5.10), Vector2(1.64, 5.02),
]

@onready var _muzzle: Marker3D = $Recoil/CartoonAR15/Muzzle
@onready var _ejection: Marker3D = $Recoil/CartoonAR15/Ejection
@onready var _flash: AR15MuzzleFlash = $Recoil/CartoonAR15/Muzzle/Flash
@onready var _magazine: Node3D = _grips.find_child("Magazine", true, false) as Node3D
@onready var _magazine_detail: Node3D = _grips.get_node("MagazineVisual")
@onready var _magazine_rest: Vector3 = _magazine.position

var ammo: int = MAGAZINE_SIZE
var automatic: bool = false
var _held: bool = false
var _shot_requested: bool = false
var _cooldown: float = 0.0
var _reload: Tween
const RELOAD_DURATION := 1.16
const RELOAD_GRIP_BASIS := Basis(
	Vector3(0.9868067, 0.1360673, 0.0877395),
	Vector3(0.0951608, -0.0490192, -0.9942543),
	Vector3(-0.1309845, 0.9894861, -0.0613208))
var _spray_step: int = 0
var _spray_start := Vector2.ZERO
var _spray_elapsed: float = SPRAY_RECOVERY_END


func _ready() -> void:
	super._ready()
	ammo_changed.connect(func(rounds: int, _capacity: int) -> void:
		_magazine_detail.set_round_count(rounds)
	)


func activate(actor: CharacterBody3D) -> void:
	super.activate(actor)
	ammo = MAGAZINE_SIZE
	ammo_changed.emit(ammo, MAGAZINE_SIZE)


func capture_travel_state() -> TravelState:
	return TravelState.new(kind, ammo, automatic)


func restore_travel_state(state: TravelState) -> void:
	ammo = clampi(state.ammo, 0, MAGAZINE_SIZE)
	automatic = state.alternate_fire
	_reset_spray()
	ammo_changed.emit(ammo, MAGAZINE_SIZE)


func deactivate() -> void:
	super.deactivate()
	release_trigger()
	_shot_requested = false
	_cooldown = 0.0
	_reset_spray()
	automatic = false
	if _reload != null:
		_reload.kill()
	_reload = null
	sync_hand_grips()
	_flash.clear()


func pull_trigger() -> void:
	if is_active():
		_held = true
		_shot_requested = true


func release_trigger() -> void:
	_held = false


func is_firing_or_reloading() -> bool:
	return _shot_requested or _cooldown > 0.0 or _reload != null


func reload() -> void:
	if not is_active() or _reload != null or ammo == MAGAZINE_SIZE:
		return
	_play_cocking()
	_reload = create_tween()
	_reload.tween_interval(ReloadHandoff.RIFLE.z)
	_reload.tween_callback(loading_audio.play)
	_reload.tween_interval(RELOAD_DURATION - ReloadHandoff.RIFLE.z)
	_reload.tween_callback(_finish_reload)


func get_reload_hand_weight() -> float:
	return rifle_magazine_hand_weight(get_magazine_reload_time())


func get_magazine_reload_time() -> float:
	return _reload.get_total_elapsed_time() if _reload != null else _remote_reload_time


func sample_remote_reload(time: float) -> void:
	if _remote_reload_time < 0.0 and time < 0.0:
		return
	_remote_reload_time = time


func sync_hand_grips(pocket: Vector3 = Vector3.INF) -> void:
	var time := get_magazine_reload_time()
	if time < 0.0 and _magazine_handoff._last_time < 0.0:
		return
	_magazine.position = _magazine_rest + Vector3.DOWN * magazine_drop(time)
	_magazine_shift = Vector3.ZERO
	if pocket.is_finite() and time >= 0.0:
		_magazine_shift = (pocket - _nominal_magazine_wrist().origin) * ReloadHandoff.reach(time, ReloadHandoff.RIFLE)
	_magazine_handoff.present(_magazine, _grips, _magazine.transform,
		_grips.global_basis.inverse() * _magazine_shift, time, ReloadHandoff.RIFLE)
	_magazine_detail.set_round_count(MAGAZINE_SIZE if time >= ReloadHandoff.RIFLE.y else ammo)


static func rifle_magazine_hand_weight(time: float) -> float:
	return smoothstep(0.0, 0.10, time) * (1.0 - smoothstep(1.05, RELOAD_DURATION, time))


static func magazine_drop(time: float) -> float:
	var out := clampf(inverse_lerp(0.10, ReloadHandoff.RIFLE.x, time), 0.0, 1.0)
	var back := clampf(inverse_lerp(ReloadHandoff.RIFLE.z, 1.05, time), 0.0, 1.0)
	return 0.14 * (cos(PI * back) - cos(PI * out)) * 0.5


func _nominal_magazine_wrist() -> Transform3D:
	var grip_basis := Basis(Vector3.RIGHT, MAGAZINE_GRIP_PITCH) * RELOAD_GRIP_BASIS
	return Transform3D((_grips.global_basis * grip_basis).orthonormalized(),
		_magazine.get_parent_node_3d().to_global(_magazine_rest + Vector3.DOWN * magazine_drop(get_magazine_reload_time())
			+ _magazine.basis * Vector3(-0.049, -0.070, 0.025)))


func toggle_fire_mode() -> String:
	automatic = not automatic
	_play_cocking()
	return "AUTO" if automatic else "SEMI"


func _physics_process(delta: float) -> void:
	if not is_active():
		return
	if _spray_step > 0:
		_spray_elapsed += delta
		if _spray_elapsed >= SPRAY_RECOVERY_END or not is_visible_in_tree():
			_reset_spray()
		else:
			motion.aim_recoil = _get_spray_offset() * (PI / 180.0) * SPRAY_STRENGTH
	if _cooldown > 0.0:
		_cooldown -= delta
		if is_zero_approx(_cooldown):
			_cooldown = 0.0
	var wants_shot := _shot_requested or (automatic and _held)
	_shot_requested = false
	if wants_shot and ammo > 0 and _reload == null and _cooldown <= 0.0 and is_visible_in_tree():
		_fire()
	_cooldown = maxf(0.0, _cooldown)


func get_ballistic_transform(visible_muzzle: Transform3D) -> Transform3D:
	var shot := super.get_ballistic_transform(visible_muzzle)
	shot.basis = global_basis * motion.get_aim_recoil_basis() * global_basis.inverse() * shot.basis
	return shot


func _fire() -> void:
	var visible_muzzle := _muzzle.global_transform
	# Carry the fraction of a physics tick that elapsed after the shot was due.
	_cooldown += SHOT_INTERVAL
	_spray_start = _get_spray_offset()
	_spray_step = mini(_spray_step + 1, SPRAY_PATTERN.size() - 1)
	_spray_elapsed = 0.0
	ammo -= 1
	ammo_changed.emit(ammo, MAGAZINE_SIZE)
	_fire_from_view(visible_muzzle)
	_on_shell_ejected(_ejection.global_transform.orthonormalized())
	_flash.burst()


func _get_spray_offset() -> Vector2:
	var offset := _spray_start.lerp(SPRAY_PATTERN[_spray_step], smoothstep(0.0, SPRAY_RISE_TIME, _spray_elapsed))
	return offset * (1.0 - smoothstep(SPRAY_RECOVERY_START, SPRAY_RECOVERY_END, _spray_elapsed))


func _reset_spray() -> void:
	_spray_step = 0
	_spray_start = Vector2.ZERO
	_spray_elapsed = SPRAY_RECOVERY_END
	motion.aim_recoil = Vector2.ZERO


func _finish_reload() -> void:
	_reload = null
	ammo = MAGAZINE_SIZE
	ammo_changed.emit(ammo, MAGAZINE_SIZE)
