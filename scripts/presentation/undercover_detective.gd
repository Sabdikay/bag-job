class_name UndercoverDetective
extends "res://scripts/presentation/npc_animation_showcase.gd"
## Keeps the supplied prop cues aligned with the imported character clips.

signal quarter_turned(radians: float)

const REVOLVER := preload("res://scenes/objects/detective_revolver.tscn")
const CLIP_ORDER: Array[StringName] = [
	&"Idle", &"Walk", &"Run", &"TurnLeft", &"TurnRight", &"Draw", &"ArmedIdle", &"ArmedWalk",
	&"Aim", &"Fire", &"Holster", &"ShowBadge", &"Grab", &"HitReact", &"Knockout", &"KnockedOut", &"GetUp",
]
const HAND_OFFSET := Transform3D(
	Basis(Vector3(0.999261, 0.037951, -0.006077), Vector3(0.009361, -0.08695, 0.996168), Vector3(0.037277, -0.995489, -0.087241)),
	Vector3(-0.039855, 0.047538, -0.003562)
)
const HOLSTER_OFFSET := Transform3D(
	Basis(Vector3(0.994266, 0.017058, 0.105567), Vector3(0.0991, 0.223983, -0.969542), Vector3(-0.040183, 0.974444, 0.221008)),
	Vector3(0.1568, 0.00515, 0.018)
)
const BADGE_OFFSET := Transform3D(
	Basis(Vector3(-0.208201, -0.008561, 0.977277), Vector3(0, 1, 0), Vector3(-0.977277, -0.038844, -0.208201)),
	Vector3(0.088018, -0.81507, -0.022664)
)

@onready var _badge_belt: MeshInstance3D = find_child("CH_Badge", true, false)
var gun: DetectiveRevolver
var gun_drawn := false
var _hand: BoneAttachment3D
var _holster: BoneAttachment3D
var _badge_hand: MeshInstance3D
var _weapon_pose: PistolBodyAim
var _combat_aim := Vector3.ZERO
var _last_clip: StringName
var _last_time := 0.0
var _shot_cued := false
var _recover_when_down := false


func _ready() -> void:
	super._ready()
	_fit_coat()
	preview_clips.assign(CLIP_ORDER)
	var rig := ($DamageHitboxes as HumanoidHitboxController).get_skeleton()
	_hand = _mount(rig, &"RightHand", "DetectiveHand")
	_holster = _mount(rig, &"UpperChest", "ShoulderHolster")
	gun = REVOLVER.instantiate() as DetectiveRevolver
	_holster.add_child(gun)
	_place_revolver(false)
	_badge_hand = MeshInstance3D.new()
	_badge_hand.name = "BadgeInHand"
	_badge_hand.mesh = _badge_belt.mesh
	_badge_hand.transform = BADGE_OFFSET
	_hand.add_child(_badge_hand)
	_badge_hand.hide()
	_weapon_pose = PistolBodyAim.new()
	_weapon_pose.name = "DetectiveWeaponPose"
	_weapon_pose.active = false
	rig.add_child(_weapon_pose)
	_weapon_pose.setup(_hand, gun)
	_weapon_pose.setup_revolver(gun.revolver, gun)
	_place_revolver(false)


func _fit_coat() -> void:
	# The shoulder rig is under the jacket. Keep the draw and holster cues,
	# and hide the source mesh that was authored over the leather.
	var holster := find_child("CH_Holster", true, false) as MeshInstance3D
	holster.hide()
	var coat := find_child("CH_Coat", true, false) as MeshInstance3D
	for surface: int in coat.mesh.get_surface_count():
		var material := coat.mesh.surface_get_material(surface) as StandardMaterial3D
		if material == null or material.resource_name != "M_CoatLeather":
			continue
		var leather := material.duplicate() as StandardMaterial3D
		leather.metallic_specular = 0.36
		coat.set_surface_override_material(surface, leather)


func configure_revolver(actor: CharacterBody3D, aim: Callable) -> void:
	gun.activate(actor)
	gun.clear_aim = aim
	gun.visible = gun_drawn


func aim_weapon(direction: Vector3) -> void:
	_combat_aim = direction


func _process(delta: float) -> void:
	super._process(delta)
	var clip := active_clip()
	var position_in_clip := _animation_player.current_animation_position if clip != &"" else 0.0
	if clip != _last_clip or position_in_clip < _last_time:
		_shot_cued = false
	_last_clip = clip
	_last_time = position_in_clip
	if _dead or _knocked_out or is_flash_blind():
		_weapon_pose.active = false
		return
	_sync_props(clip, position_in_clip)
	_weapon_pose.active = gun_drawn and (gun.revolver.is_reloading() or clip in [&"Aim", &"Fire", &"ArmedIdle", &"ArmedWalk"])
	_weapon_pose.aim_direction = global_basis.z if _combat_aim.is_zero_approx() else _combat_aim
	_weapon_pose.ads_weight = move_toward(_weapon_pose.ads_weight, 1.0 if clip in [&"Aim", &"Fire"] else 0.0, delta * 8.0)
	if clip == &"Fire" and not _shot_cued and position_in_clip >= 4.0 / 30.0 - CartoonRevolver.SHOT_TIME:
		_shot_cued = true
		if _preview_active and gun.revolver.ammo == 0:
			gun.revolver.restore_load(CartoonRevolver.FULL_CYLINDER, 0)
		if _preview_active or gun.is_active():
			gun.revolver.fire()


func _sync_props(clip: StringName, time: float) -> void:
	var badge_out := clip == &"ShowBadge" and time >= 10.0 / 30.0 and time < 54.0 / 30.0
	_badge_belt.visible = not badge_out
	_badge_hand.visible = badge_out
	match clip:
		&"Draw":
			if time >= 7.0 / 30.0:
				_place_revolver(true)
		&"Holster":
			if time >= 13.0 / 30.0:
				_place_revolver(false)
		&"ArmedIdle", &"ArmedWalk", &"Aim", &"Fire":
			_place_revolver(true)
		&"Walk", &"Run", &"Grab", &"ShowBadge", &"TurnLeft", &"TurnRight":
			_place_revolver(false)


func active_clip() -> StringName:
	return StringName(String(_animation_player.current_animation).trim_suffix("_runtime"))


func is_action_playing() -> bool:
	return _animation_player.is_playing() and active_clip() in [
		&"Draw", &"Holster", &"Fire", &"ShowBadge", &"Grab", &"HitReact", &"TurnLeft", &"TurnRight",
	]


func _place_revolver(in_hand: bool) -> void:
	var mount := _hand if in_hand else _holster
	if gun.get_parent() != mount:
		gun.reparent(mount, false)
	var offset := HAND_OFFSET if in_hand else HOLSTER_OFFSET
	if (not in_hand or _weapon_pose == null or not _weapon_pose.active) and not gun.transform.is_equal_approx(offset):
		gun.transform = offset
	gun.visible = in_hand
	gun_drawn = in_hand


func _mount(rig: Skeleton3D, bone: StringName, mount_name: String) -> BoneAttachment3D:
	var mount := BoneAttachment3D.new()
	mount.name = mount_name
	mount.bone_name = bone
	rig.add_child(mount)
	return mount


func _on_preview_finished(clip: StringName) -> void:
	var action := StringName(String(clip).trim_suffix("_runtime"))
	match action:
		&"Draw":
			_place_revolver(true)
			if _preview_active:
				_play_local(&"ArmedIdle")
				return
		&"Fire":
			if _preview_active:
				_play_local(&"Aim")
				return
		&"Holster":
			_place_revolver(false)
		&"TurnLeft", &"TurnRight":
			var angle := PI * (0.5 if action == &"TurnLeft" else -0.5)
			if _preview_active:
				rotate_y(angle)
			else:
				quarter_turned.emit(angle)
		&"Knockout":
			_play_local(&"KnockedOut")
			if _recover_when_down:
				_recover_when_down = false
				recover.call_deferred()
			return
		&"GetUp":
			if _knocked_out:
				super.recover()
				return
		&"ShowBadge":
			_badge_belt.show()
			_badge_hand.hide()
	super._on_preview_finished(clip)


func _play_local(clip: StringName) -> void:
	_animation_player.play(_prepare_animation(_resolve_animation(clip)), 0.12)


func apply_weapon_damage(damage: float, body_part: String) -> void:
	var before := _health
	super.apply_weapon_damage(damage, body_part)
	if not _dead and not _knocked_out and _health < before:
		gun.cancel_trigger()
		_play_local(&"HitReact")


func apply_grenade_flash(strength: float) -> void:
	super.apply_grenade_flash(strength)
	if is_flash_blind():
		gun.cancel_trigger()


func knockout(duration: float = -1.0) -> void:
	if _dead or _knocked_out:
		return
	_knocked_out = true
	gun.cancel_trigger()
	_place_revolver(false)
	_sync_props(&"Knockout", 0.0)
	_disable_standing_collision()
	_play_local(&"Knockout")
	if duration > 0.0:
		var generation := _reset_generation
		var fall_length := _animation_player.current_animation_length
		get_tree().create_timer(fall_length + duration).timeout.connect(func() -> void:
			if generation == _reset_generation:
				recover())


func recover() -> void:
	if not _knocked_out or _dead:
		return
	if active_clip() == &"Knockout":
		_recover_when_down = true
	elif active_clip() != &"GetUp":
		_play_local(&"GetUp")


func _die() -> void:
	gun.cancel_trigger()
	_badge_belt.show()
	_badge_hand.hide()
	super._die()


func reset_for_round(authored_transform: Transform3D) -> void:
	super.reset_for_round(authored_transform)
	_combat_aim = Vector3.ZERO
	_recover_when_down = false
	gun.revolver.restore_load(CartoonRevolver.FULL_CYLINDER, 0)
	_place_revolver(false)
	_sync_props(&"Idle", 0.0)
