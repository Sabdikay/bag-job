class_name AR15Weapon
extends PistolWeapon

const MAGAZINE_SIZE := 30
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

@export_range(1, 1800) var rounds_per_minute: int = 800
@export_range(1, 99) var magazine_capacity := MAGAZINE_SIZE
@export_range(0.0, 2.0) var spray_scale := 1.0
@export_range(0.01, 0.3) var reload_travel := 0.14
@export var reload_hand_offset := Vector3(-0.045, -0.045, 0.025)

@onready var _muzzle: Marker3D = _grips.get_node("Muzzle") as Marker3D
@onready var _ejection: Marker3D = _grips.get_node("Ejection") as Marker3D
@onready var _flash: AR15MuzzleFlash = _grips.get_node("Muzzle/Flash") as AR15MuzzleFlash
@onready var _magazine := _grips.get_node(^"Model/MagazinePivot") as Node3D
@onready var _magazine_detail := _grips.get_node_or_null(^"MagazineVisual") as Node3D
@onready var _magazine_rest: Vector3 = _magazine.position

var ammo: int = MAGAZINE_SIZE
var automatic: bool = false
var _held: bool = false
var _shot_requested: bool = false
var _cooldown: float = 0.0
var _reload: Tween
const RELOAD_DURATION := 0.77
const RELOAD_GRIP_BASIS := Basis(
	Vector3(0.9868067, 0.1360673, 0.0877395),
	Vector3(0.0951608, -0.0490192, -0.9942543),
	Vector3(-0.1309845, 0.9894861, -0.0613208))
var _spray_step: int = 0
var _spray_start := Vector2.ZERO
var _spray_elapsed: float = SPRAY_RECOVERY_END


func _ready() -> void:
	super._ready()
	ammo = get_magazine_capacity()
	if _magazine_detail != null:
		ammo_changed.connect(func(rounds: int, _capacity: int) -> void:
			_magazine_detail.set_round_count(rounds)
		)


func activate(actor: CharacterBody3D) -> void:
	super.activate(actor)
	var capacity := get_magazine_capacity()
	ammo = capacity
	ammo_changed.emit(ammo, capacity)


func get_magazine_capacity() -> int:
	return magazine_capacity


func capture_travel_state() -> TravelState:
	return TravelState.new(kind, ammo, automatic)


func restore_travel_state(state: TravelState) -> void:
	var capacity := get_magazine_capacity()
	ammo = clampi(state.ammo, 0, capacity)
	automatic = state.automatic
	_reset_spray()
	ammo_changed.emit(ammo, capacity)


func deactivate() -> void:
	super.deactivate()
	release_trigger()
	_shot_requested = false
	_cooldown = 0.0
	_reset_spray()
	automatic = false
	_cancel_reload()
	_flash.clear()


func _cancel_reload() -> void:
	if _reload != null:
		_reload.kill()
	_reload = null
	_magazine.position = _magazine_rest


func pull_trigger() -> void:
	if is_active():
		_held = true
		_shot_requested = true


func release_trigger() -> void:
	_held = false


func reload() -> void:
	var capacity := get_magazine_capacity()
	if not is_active() or _reload != null or ammo == capacity:
		return
	_play_cocking()
	_reload = create_tween()
	_reload.tween_interval(0.10) # Reach the magazine before it leaves the well.
	_reload.tween_property(_magazine, "position", _magazine_rest + Vector3.DOWN * reload_travel, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_reload.tween_interval(0.18)
	_reload.tween_callback(loading_audio.play)
	if _magazine_detail != null:
		_reload.tween_callback(func() -> void: _magazine_detail.set_round_count(capacity))
	_reload.tween_property(_magazine, "position", _magazine_rest, 0.19).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_reload.tween_interval(0.10) # Release the seated magazine and recover support.
	_reload.tween_callback(_finish_reload)


func get_reload_hand_weight() -> float:
	if _reload == null:
		return 0.0
	var time := _reload.get_total_elapsed_time()
	return smoothstep(0.0, 0.10, time) * (1.0 - smoothstep(0.67, RELOAD_DURATION, time))


func get_reload_hand_target() -> Transform3D:
	return Transform3D((_grips.global_basis * RELOAD_GRIP_BASIS).orthonormalized(),
		_magazine.global_transform * reload_hand_offset)


func toggle_automatic() -> bool:
	automatic = not automatic
	_play_cocking()
	return automatic


func _physics_process(delta: float) -> void:
	if not is_active():
		return
	if _spray_step > 0:
		_spray_elapsed += delta
		if _spray_elapsed >= SPRAY_RECOVERY_END or not is_visible_in_tree():
			_reset_spray()
		else:
			motion.aim_recoil = _get_spray_offset() * motion.recoil_scale * (PI / 180.0) * SPRAY_STRENGTH * spray_scale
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
	_cooldown += 60.0 / rounds_per_minute
	_spray_start = _get_spray_offset()
	_spray_step = mini(_spray_step + 1, SPRAY_PATTERN.size() - 1)
	_spray_elapsed = 0.0
	ammo -= 1
	ammo_changed.emit(ammo, get_magazine_capacity())
	_fire_from_view(visible_muzzle)
	_on_shell_ejected(_ejection.global_transform.orthonormalized())
	_show_muzzle_flash()


func _show_muzzle_flash() -> void:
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
	var capacity := get_magazine_capacity()
	ammo = capacity
	ammo_changed.emit(ammo, capacity)
