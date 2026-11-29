## Cartoon pistol controller (Godot 4.x).
##
## Put this script on a Node3D and add the imported `cartoon_pistol.glb` as its child
## (or use "New Inherited Scene" on the .glb and attach the script to the root).
##
##   pull_trigger() / release_trigger()   -> one shot or one three-round burst per pull
##   fire()                               -> one shot (respects ammo, cooldown, reload)
##   reload()                             -> plays Reload, refills the magazine at the end
##
## Connect `fired(muzzle_transform)` to spawn your bullet / raycast. The transform's -Z axis
## is the shooting direction, its origin is the muzzle tip (measured at rest, so the cosmetic
## kick never throws your aim off). It is emitted on the animation frame where the flash appears.
class_name CartoonPistol
extends Node3D

signal fired(muzzle_transform: Transform3D)
signal shell_ejected(eject_transform: Transform3D)
signal dry_fired
signal reload_started
signal reload_finished
signal ammo_changed(ammo: int, magazine_size: int)

@export var magazine_size := 15
@export var burst_enabled := false
## Minimum time between semi-auto shots.
@export var semi_cooldown := 0.16
## Play the gun's own kick (muzzle flip). Turn off if your character's arm animation already kicks.
@export var gun_kick := true
## Make the flash glow (unshaded + additive, no shadows).
@export var bright_flash := true
## Body copies sample poses and never drive gameplay events.
@export var display_only := false

var ammo := 0
var anim: AnimationPlayer
var muzzle: Node3D
var shell_eject: Node3D
var _cooldown := 0.0
var _held := false
var _reloading := false
var _burst_rounds_left := 0
var _burst_delay := 0.0
var _muzzle_rest := Transform3D()      # muzzle relative to this node, measured at rest (no kick)
var _has_rest := false

const SHOT_TIME := 3.0 / 60.0
const EJECT_TIME := 6.0 / 60.0
const BURST_FLASH_TIME := 2.0 / 60.0
const BURST_ROUNDS := 3
const BURST_SHOT_INTERVAL := 0.12
const BURST_CYCLE_TIME := 0.50
const TIMING_EPSILON := 0.00001


func _ready() -> void:
	anim = find_child("AnimationPlayer", true, false)
	muzzle = find_child("Muzzle", true, false)
	shell_eject = find_child("ShellEject", true, false)
	assert(anim != null, "CartoonPistol: no AnimationPlayer found - add cartoon_pistol.glb as a child")
	ammo = magazine_size
	if display_only:
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	else:
		_add_event_tracks()
	if not gun_kick:
		_disable_tracks(":Recoil", ["Shoot", "ShootRapid", "DryFire"])
	if bright_flash:
		_setup_flash()
	anim.animation_finished.connect(_on_animation_finished)
	anim.play("Idle")
	if display_only:
		anim.seek(0.0, true, true)
	await get_tree().process_frame
	await get_tree().process_frame
	if muzzle:
		_muzzle_rest = global_transform.affine_inverse() * muzzle.global_transform
		_has_rest = true


## Where bullets leave from and which way they go (-Z), ignoring the cosmetic muzzle kick.
func get_aim_transform() -> Transform3D:
	if _has_rest:
		return global_transform * _muzzle_rest
	return muzzle.global_transform if muzzle else global_transform


func sample_pose(clip: StringName, time: float) -> void:
	if anim.current_animation != clip:
		anim.play(clip)
	anim.seek(time, true, true)


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _burst_rounds_left == 0:
		return
	if _burst_rounds_left == BURST_ROUNDS:
		_cooldown = BURST_CYCLE_TIME
	else:
		_burst_delay -= delta
		if _burst_delay > TIMING_EPSILON:
			return
	_burst_rounds_left -= 1
	_burst_delay += BURST_SHOT_INTERVAL
	anim.stop()
	var rapid_clip := anim.get_animation(&"ShootRapid")
	var cycle_speed := (rapid_clip.length - BURST_FLASH_TIME) / BURST_SHOT_INTERVAL
	anim.play(&"ShootRapid", -1.0, cycle_speed)
	anim.seek(BURST_FLASH_TIME, true)
	_emit_round(get_aim_transform())
	_on_eject()
	if ammo == 0:
		_burst_rounds_left = 0


# ------------------------------------------------------------------ public API
func pull_trigger() -> void:
	if _held:
		return
	_held = true
	if not burst_enabled or ammo <= 0:
		fire()
	elif not _reloading and _cooldown <= TIMING_EPSILON and _burst_rounds_left == 0:
		_burst_rounds_left = BURST_ROUNDS
		_burst_delay = 0.0


func release_trigger() -> void:
	_held = false


func cancel_burst() -> void:
	release_trigger()
	_burst_rounds_left = 0
	if anim.current_animation == &"ShootRapid":
		anim.stop()
		anim.play(&"Idle")


func reset_state() -> void:
	_held = false
	_reloading = false
	_cooldown = 0.0
	_burst_rounds_left = 0
	burst_enabled = false
	ammo = magazine_size
	anim.speed_scale = 1.0
	anim.stop()
	anim.play("Idle")


func fire() -> bool:
	if _reloading or _cooldown > TIMING_EPSILON or _burst_rounds_left > 0:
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
	_held = false
	_burst_rounds_left = 0
	anim.speed_scale = 1.0
	anim.stop()
	anim.play("Reload")
	reload_started.emit()


func is_reloading() -> bool:
	return _reloading


func is_firing() -> bool:
	return _burst_rounds_left > 0 or anim.current_animation in [&"Shoot", &"ShootRapid", &"DryFire"]


func _on_shot() -> void:
	if ammo > 0 and anim.current_animation == &"Shoot":
		_emit_round(get_aim_transform())


func _emit_round(muzzle_pose: Transform3D) -> void:
	ammo -= 1
	ammo_changed.emit(ammo, magazine_size)
	fired.emit(muzzle_pose)


func _on_eject() -> void:
	if shell_eject:
		shell_ejected.emit(shell_eject.global_transform)


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name == "Reload":
		_reloading = false
		ammo = magazine_size
		ammo_changed.emit(ammo, magazine_size)
		reload_finished.emit()
	if animation_name != "Idle":
		anim.play("Idle")


func _add_event_tracks() -> void:
	# The rapid clip is one cosmetic cycle. Burst ballistics run on the physics tick.
	if anim.has_animation(&"ShootRapid"):
		anim.get_animation(&"ShootRapid").loop_mode = Animation.LOOP_NONE
	if not anim.has_animation(&"Shoot"):
		return
	var shot := anim.get_animation(&"Shoot")
	if shot.has_meta("cartoon_pistol_events"):
		return # Imported clips are shared by the pistol instances.
	shot.set_meta("cartoon_pistol_events", true)
	var track := shot.add_track(Animation.TYPE_METHOD)
	var target := anim.get_node(anim.root_node).get_path_to(self)
	shot.track_set_path(track, target)
	shot.track_insert_key(track, SHOT_TIME, {"method": &"_on_shot", "args": []})
	shot.track_insert_key(track, EJECT_TIME, {"method": &"_on_eject", "args": []})


func _disable_tracks(suffix: String, clips: Array) -> void:
	var library := anim.get_animation_library(&"").duplicate() as AnimationLibrary
	for clip in clips:
		if not library.has_animation(clip):
			continue
		var a := library.get_animation(clip).duplicate() as Animation
		for t in a.get_track_count():
			if str(a.track_get_path(t)).ends_with(suffix):
				a.track_set_enabled(t, false)
		library.remove_animation(clip)
		library.add_animation(clip, a)
	anim.remove_animation_library(&"")
	anim.add_animation_library(&"", library)


func _setup_flash() -> void:
	for mi in find_children("MuzzleFlashFX*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.mesh.get_surface_count():
			var m: BaseMaterial3D = mi.mesh.surface_get_material(s).duplicate()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.no_depth_test = false
			mi.set_surface_override_material(s, m)
