extends "res://scripts/presentation/npc_animation_showcase.gd"
## The separate carbine is posed on the same timeline as the cast previews.

const PREVIEW_ORDER: Array[StringName] = [
	&"Idle", &"Walk", &"Run", &"Aim", &"Fire", &"Reload", &"HandSignal", &"KneelAim", &"DoorKick",
]
const CARBINE := preload("res://assets/characters/swat/cartoon_carbine.glb")
const HAND_OFFSET := Transform3D(
	Basis(Vector3(0.999261, 0.037951, -0.006077), Vector3(0.009361, -0.086950, 0.996168), Vector3(0.037277, -0.995489, -0.087241)),
	Vector3(-0.039855, 0.047538, -0.003562)
)
const FLASH_CUES: Array[float] = [0.20, 0.40, 0.60]
const FLASH_IN_CLIP := 2.0 / 60.0
const COLLAPSED_STOCK_TRAVEL := 0.08

var _carbine: Node3D
var _carbine_player: AnimationPlayer
var _carbine_skeleton: Skeleton3D
var _recoil_bone: int
var _stock_bone: int
var _stock_position: Vector3
var _shot_length: float
var _reload_length: float


func _ready() -> void:
	super._ready()
	var imported := preview_clips.duplicate()
	preview_clips.clear()
	for clip: StringName in PREVIEW_ORDER:
		if imported.has(clip):
			preview_clips.append(clip)
	for clip: StringName in imported:
		if not preview_clips.has(clip):
			preview_clips.append(clip)
	_mount_carbine()
	_update_carbine()


func _process(delta: float) -> void:
	super._process(delta)
	_update_carbine()


func _mount_carbine() -> void:
	var hitboxes := $DamageHitboxes as HumanoidHitboxController
	var mount := BoneAttachment3D.new()
	mount.name = "CarbineGrip"
	mount.bone_name = &"RightHand"
	hitboxes.get_skeleton().add_child(mount)
	_carbine = CARBINE.instantiate() as Node3D
	mount.add_child(_carbine)
	_carbine.transform = HAND_OFFSET
	_carbine_player = _carbine.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_carbine_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_carbine_skeleton = _carbine.find_child("Skeleton3D", true, false) as Skeleton3D
	_recoil_bone = _carbine_skeleton.find_bone(&"Recoil")
	_stock_bone = _carbine_skeleton.find_bone(&"Stock")
	var stock_parent := _carbine_skeleton.get_bone_parent(_stock_bone)
	var rig_in_carbine := _carbine.global_transform.affine_inverse() * _carbine_skeleton.global_transform
	var parent_in_carbine := rig_in_carbine * _carbine_skeleton.get_bone_global_rest(stock_parent)
	var stock_shift := (parent_in_carbine.basis.inverse() * Vector3.FORWARD).normalized() * COLLAPSED_STOCK_TRAVEL
	_stock_position = _carbine_skeleton.get_bone_rest(_stock_bone).origin + stock_shift
	_shot_length = _carbine_player.get_animation(&"Shoot").length
	_reload_length = _carbine_player.get_animation(&"Reload").length
	for flash: MeshInstance3D in _carbine.find_children("MuzzleFlashFX*", "MeshInstance3D", true, false):
		flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface: int in flash.mesh.get_surface_count():
			var material := flash.mesh.surface_get_material(surface).duplicate() as StandardMaterial3D
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			flash.set_surface_override_material(surface, material)


func _update_carbine() -> void:
	if _carbine_player == null:
		return
	var clip := &"Idle"
	var sample := 0.0
	if not _dead and not _knocked_out:
		var time := _animation_player.current_animation_position
		match String(_animation_player.current_animation).trim_suffix("_runtime"):
			"Fire":
				for cue: float in FLASH_CUES:
					var shot_time := time - cue + FLASH_IN_CLIP
					if shot_time >= 0.0 and shot_time < _shot_length:
						clip = &"Shoot"
						sample = shot_time
			"Reload":
				clip = &"Reload"
				sample = minf(time, _reload_length)
	if _carbine_player.current_animation != clip:
		_carbine_player.play(clip)
		_carbine_player.advance(0.0)
	elif clip == &"Idle":
		return
	_carbine_player.seek(sample, true)
	# The operator's pose already includes the prop motion. Keep the local
	# stock collapsed and the frame fixed in his palm while the parts animate.
	_carbine_skeleton.reset_bone_pose(_recoil_bone)
	_carbine_skeleton.set_bone_pose_position(_stock_bone, _stock_position)


func _on_preview_finished(clip: StringName) -> void:
	if String(clip).trim_suffix("_runtime") == "Fire" and not _dead and not _knocked_out:
		_animation_player.play(_prepare_animation(&"Aim"), 0.15)
		return
	super._on_preview_finished(clip)


func reset_for_round(authored_transform: Transform3D) -> void:
	super.reset_for_round(authored_transform)
	_update_carbine()
