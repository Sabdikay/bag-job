class_name AR15Weapon
extends PistolWeapon

const MAGAZINE_SIZE := 20
const SHOT_INTERVAL := 0.12

@onready var _muzzle: Marker3D = $Recoil/CartoonAR15/Muzzle
@onready var _ejection: Marker3D = $Recoil/CartoonAR15/Ejection
@onready var _flash: AR15MuzzleFlash = $Recoil/CartoonAR15/Muzzle/Flash
@onready var _magazine: Node3D = _grips.find_child("Magazine", true, false) as Node3D
@onready var _magazine_rest: Vector3 = _magazine.position

var ammo: int = MAGAZINE_SIZE
var automatic: bool = false
var _held: bool = false
var _shot_requested: bool = false
var _cooldown: float = 0.0
var _reload: Tween


func activate(actor: CharacterBody3D) -> void:
	super.activate(actor)
	ammo = MAGAZINE_SIZE
	ammo_changed.emit(ammo, MAGAZINE_SIZE)


func deactivate() -> void:
	super.deactivate()
	release_trigger()
	_shot_requested = false
	_cooldown = 0.0
	automatic = false
	if _reload != null:
		_reload.kill()
	_reload = null
	_magazine.position = _magazine_rest
	_flash.clear()


func pull_trigger() -> void:
	if is_active():
		_held = true
		_shot_requested = true


func release_trigger() -> void:
	_held = false


func reload() -> void:
	if not is_active() or _reload != null or ammo == MAGAZINE_SIZE:
		return
	_play_cocking()
	_reload = create_tween()
	_reload.tween_property(_magazine, "position", _magazine_rest + Vector3.DOWN * 0.20, 0.24)
	_reload.tween_interval(0.28)
	_reload.tween_callback(loading_audio.play)
	_reload.tween_property(_magazine, "position", _magazine_rest, 0.25)
	_reload.tween_callback(_finish_reload)


func toggle_automatic() -> bool:
	automatic = not automatic
	_play_cocking()
	return automatic


func _physics_process(delta: float) -> void:
	if not is_active():
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	var wants_shot := _shot_requested or (automatic and _held)
	_shot_requested = false
	if wants_shot and ammo > 0 and _reload == null and _cooldown <= 0.0 and is_visible_in_tree():
		_fire()


func _fire() -> void:
	var visible_muzzle := _muzzle.global_transform
	var shot := get_ballistic_transform(visible_muzzle).orthonormalized()
	var camera := _owner.get_node_or_null("Camera3D") as Camera3D
	if camera != null:
		var chamber := shot.origin + shot.basis.z * RIFLE_MUZZLE_TO_CHAMBER
		var cover := PhysicsRayQueryParameters3D.create(
			camera.global_position, chamber, EFFECT_COLLISION_MASK, [_owner.get_rid()]
		)
		if not _trace_cover(cover).is_empty():
			return
	_cooldown = SHOT_INTERVAL
	ammo -= 1
	ammo_changed.emit(ammo, MAGAZINE_SIZE)
	_on_fired(shot, visible_muzzle.origin)
	_on_shell_ejected(_ejection.global_transform.orthonormalized())
	_flash.burst()


func _finish_reload() -> void:
	_reload = null
	ammo = MAGAZINE_SIZE
	ammo_changed.emit(ammo, MAGAZINE_SIZE)
