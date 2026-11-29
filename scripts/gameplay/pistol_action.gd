class_name PistolAction
extends Node3D
## Animation-timed firing and magazine state shared by the sidearms.

signal fired(muzzle_transform: Transform3D)
signal shell_ejected(eject_transform: Transform3D)
signal dry_fired
signal reload_started
signal reload_finished
signal ammo_changed(ammo: int, magazine_size: int)

@export var magazine_size := 15
## Minimum time between shots.
@export var semi_cooldown := 0.16
@export_range(0.25, 3.0, 0.01) var reload_speed: float = 1.0

var ammo := 0
var anim: AnimationPlayer
var muzzle: Node3D
var shell_eject: Node3D
var _cooldown := 0.0
var _reloading := false
var _muzzle_rest := Transform3D()      # muzzle relative to this node, measured at rest (no kick)
var _has_rest := false

const SHOT_TIME := 3.0 / 60.0
const EJECT_TIME := 6.0 / 60.0


func _ready() -> void:
	anim = find_child("AnimationPlayer", true, false)
	muzzle = find_child("Muzzle", true, false)
	shell_eject = find_child("ShellEject", true, false)
	assert(anim != null, "PistolAction requires an AnimationPlayer")
	ammo = magazine_size
	_add_event_tracks()
	anim.animation_finished.connect(_on_animation_finished)
	anim.play("Idle")
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	if is_inside_tree() and is_instance_valid(muzzle):
		_muzzle_rest = global_transform.affine_inverse() * muzzle.global_transform
		_has_rest = true


## Where bullets leave from and which way they go (-Z), ignoring the cosmetic muzzle kick.
func get_aim_transform() -> Transform3D:
	if _has_rest:
		return global_transform * _muzzle_rest
	return muzzle.global_transform if muzzle else global_transform


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)


# ------------------------------------------------------------------ public API
func reset_state() -> void:
	_reloading = false
	_cooldown = 0.0
	ammo = magazine_size
	anim.speed_scale = 1.0
	anim.stop()
	anim.play("Idle")


func fire() -> bool:
	if _reloading or _cooldown > 0.0:
		return false
	if ammo <= 0:
		anim.speed_scale = 1.0
		anim.stop()
		anim.play("DryFire")
		dry_fired.emit()
		_cooldown = 0.25
		return false
	_cooldown = semi_cooldown
	anim.speed_scale = 1.0
	anim.stop()
	anim.play("Shoot")
	return true


func reload() -> void:
	if _reloading or ammo == magazine_size:
		return
	_reloading = true
	anim.speed_scale = 1.0
	anim.stop()
	anim.play(_get_reload_clip(), -1.0, reload_speed)
	reload_started.emit()


func is_firing() -> bool:
	return anim.current_animation == &"Shoot"


func is_reloading() -> bool:
	return _reloading


func _get_reload_clip() -> StringName:
	return &"Reload"


func _on_shot() -> void:
	ammo -= 1
	ammo_changed.emit(ammo, magazine_size)
	fired.emit(get_aim_transform())


func _on_eject() -> void:
	if shell_eject:
		shell_ejected.emit(shell_eject.global_transform)


func _on_animation_finished(animation_name: StringName) -> void:
	if _reloading:
		_reloading = false
		ammo = magazine_size
		ammo_changed.emit(ammo, magazine_size)
		reload_finished.emit()
	if animation_name != "Idle":
		anim.play("Idle")


func _add_event_tracks() -> void:
	var shot := anim.get_animation(&"Shoot")
	if shot.has_meta("pistol_action_events"):
		return # Clips are shared between instances.
	shot.set_meta("pistol_action_events", true)
	var target := anim.get_node(anim.root_node).get_path_to(self)
	var track := shot.add_track(Animation.TYPE_METHOD)
	shot.track_set_path(track, target)
	shot.track_insert_key(track, SHOT_TIME, {"method": &"_on_shot", "args": []})
	shot.track_insert_key(track, EJECT_TIME, {"method": &"_on_eject", "args": []})
