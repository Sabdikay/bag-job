class_name ZombieVisual
extends Node
## Stylized undead skinning, glowing eyes, riot helmet (Brute), and procedural shamble pose.

const HELMET_SCENE: PackedScene = preload("res://assets/props/zombie_mode/zombie_riot_helmet.glb")

const PROPS_TO_HIDE: PackedStringArray = [
	"CH_PropCup", "CH_PropPhone", "CH_PropBottle", "CH_Glasses", "CH_Earpiece", "Prop_Radio",
]

const SKIN_NAMES: PackedStringArray = ["CH_Head", "CH_Hands", "CH_Face"]

var _pose_modifier: SkeletonModifier3D
var _skeleton: Skeleton3D
var _helmet_attachment: BoneAttachment3D


class ZombieBodyPose extends SkeletonModifier3D:
	var alive := true
	var archetype := 0
	var move_weight := 0.0
	var attack_weight := 0.0
	var hit_twitch := 0.0
	var phase := 0.0

	var _upper_chest := -1
	var _neck := -1
	var _head := -1
	var _left_upper := -1
	var _left_lower := -1
	var _left_hand := -1
	var _right_upper := -1
	var _right_lower := -1
	var _right_hand := -1

	func bind_bones(skeleton: Skeleton3D) -> void:
		_upper_chest = skeleton.find_bone(&"UpperChest")
		_neck = skeleton.find_bone(&"Neck")
		_head = skeleton.find_bone(&"Head")
		_left_upper = skeleton.find_bone(&"LeftUpperArm")
		_left_lower = skeleton.find_bone(&"LeftLowerArm")
		_left_hand = skeleton.find_bone(&"LeftHand")
		_right_upper = skeleton.find_bone(&"RightUpperArm")
		_right_lower = skeleton.find_bone(&"RightLowerArm")
		_right_hand = skeleton.find_bone(&"RightHand")

	func _process_modification_with_delta(_delta: float) -> void:
		if not alive:
			return
		var sk := get_skeleton()
		if sk == null:
			return
		var reach := clampf(lerpf(0.75, 1.0, move_weight) + attack_weight * 0.25, 0.0, 1.0)
		if _upper_chest >= 0:
			var hunch := 0.16 if archetype == 1 else (0.10 if archetype == 2 else 0.12)
			hunch += hit_twitch * -0.18 + sin(phase * 1.3) * 0.04 * move_weight
			var twist := sin(phase * 0.9) * 0.10 * (0.4 + move_weight)
			var torso_rot := sk.get_bone_pose_rotation(_upper_chest)
			torso_rot *= Quaternion(Vector3.RIGHT, hunch) * Quaternion(Vector3.UP, twist)
			sk.set_bone_pose_rotation(_upper_chest, torso_rot.normalized())
		if _head >= 0:
			var cant := (-0.24 if archetype == 0 else 0.14) + sin(phase * 1.7) * 0.07
			var nod := hit_twitch * -0.28 + sin(phase * 2.1) * 0.06
			var head_rot := sk.get_bone_pose_rotation(_head)
			head_rot *= Quaternion(Vector3.FORWARD, cant) * Quaternion(Vector3.RIGHT, nod)
			sk.set_bone_pose_rotation(_head, head_rot.normalized())
		if _neck >= 0 and hit_twitch > 0.01:
			var neck_rot := sk.get_bone_pose_rotation(_neck)
			sk.set_bone_pose_rotation(_neck, (neck_rot * Quaternion(Vector3.RIGHT, hit_twitch * -0.22)).normalized())

		_pose_arm(sk, _left_upper, _left_lower, _left_hand, 1.0, reach, phase)
		_pose_arm(sk, _right_upper, _right_lower, _right_hand, -1.0, reach, phase + 1.35)

	func _pose_arm(sk: Skeleton3D, upper_idx: int, lower_idx: int, hand_idx: int, side: float, reach: float, sway_t: float) -> void:
		if upper_idx < 0 or lower_idx < 0 or hand_idx < 0:
			return
		var upper := sk.get_bone_global_pose(upper_idx)
		var lower := sk.get_bone_global_pose(lower_idx)
		var hand := sk.get_bone_global_pose(hand_idx)
		var upper_vec := lower.origin - upper.origin
		var forearm_vec := hand.origin - lower.origin
		var arm_len := upper_vec.length()
		var fore_len := forearm_vec.length()
		if arm_len < 0.001 or fore_len < 0.001:
			return
		var swing := sin(sway_t * 2.1) * (0.12 + 0.16 * move_weight)
		var attack_lift := sin(attack_weight * PI) * 0.55
		var target_upper_dir := Vector3(
			side * (0.12 if archetype == 2 else 0.08),
			-0.06 + swing * 0.5 + attack_lift + hit_twitch * 0.25,
			0.95
		).normalized()
		var blended_upper := upper_vec.normalized().slerp(target_upper_dir, 0.85 * reach).normalized()
		var q_upper := Quaternion(upper_vec.normalized(), blended_upper)
		upper.basis = (Basis(q_upper) * upper.basis).orthonormalized()
		sk.set_bone_global_pose(upper_idx, upper)

		lower = sk.get_bone_global_pose(lower_idx)
		lower.origin = upper.origin + blended_upper * arm_len
		var cur_fore := (sk.get_bone_global_pose(hand_idx).origin - lower.origin)
		if cur_fore.length_squared() < 0.00001:
			return
		var target_fore_dir := Vector3(
			side * (-0.06 if archetype == 1 else 0.03),
			0.05 + swing * 0.7 - attack_lift * 0.9,
			0.96
		).normalized()
		var blended_fore := cur_fore.normalized().slerp(target_fore_dir, 0.88 * reach).normalized()
		var q_fore := Quaternion(cur_fore.normalized(), blended_fore)
		lower.basis = (Basis(q_fore) * lower.basis).orthonormalized()
		sk.set_bone_global_pose(lower_idx, lower)


static func hide_ambient_props(persona: Node3D) -> void:
	for prop_name: String in PROPS_TO_HIDE:
		var node := persona.find_child(prop_name, true, false)
		if node != null:
			if node is CanvasItem or node is Node3D:
				node.hide()


func setup(persona: Node3D, archetype: int) -> void:
	hide_ambient_props(persona)
	_skeleton = persona.find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton == null:
		return
	_apply_undead_materials(_skeleton, archetype)
	if archetype == 2:
		_attach_riot_helmet(_skeleton)
	_pose_modifier = ZombieBodyPose.new()
	_pose_modifier.name = "ZombieBodyPose"
	_pose_modifier.archetype = archetype
	_pose_modifier.phase = float(abs(persona.get_instance_id() % 97)) * 0.13
	_pose_modifier.bind_bones(_skeleton)
	_skeleton.add_child(_pose_modifier)


func update_pose(delta: float, move_weight: float, attack_weight: float, hit_twitch: float) -> void:
	if _pose_modifier == null:
		return
	var mod := _pose_modifier as ZombieBodyPose
	mod.move_weight = move_weight
	mod.attack_weight = attack_weight
	mod.hit_twitch = hit_twitch
	mod.phase += delta * (3.6 if mod.archetype == 1 else (1.8 if mod.archetype == 2 else 2.2))


func set_alive(is_alive: bool) -> void:
	if _pose_modifier != null:
		var mod := _pose_modifier as ZombieBodyPose
		mod.alive = is_alive
		mod.active = is_alive


func _attach_riot_helmet(skeleton: Skeleton3D) -> void:
	if skeleton.find_bone(&"Head") < 0:
		return
	_helmet_attachment = BoneAttachment3D.new()
	_helmet_attachment.name = "ZombieHelmetAttachment"
	_helmet_attachment.bone_name = &"Head"
	skeleton.add_child(_helmet_attachment)
	var helmet := HELMET_SCENE.instantiate() as Node3D
	helmet.name = "RiotHelmet"
	helmet.position = Vector3(0.0, 0.138, 0.012)
	helmet.rotation_degrees = Vector3(4.0, 0.0, 0.0)
	helmet.scale = Vector3.ONE * 1.03
	_helmet_attachment.add_child(helmet)


func _apply_undead_materials(skeleton: Skeleton3D, archetype: int) -> void:
	var skin_tint := Color(0.56, 0.66, 0.52) if archetype == 0 else (Color(0.50, 0.56, 0.48) if archetype == 1 else Color(0.45, 0.54, 0.43))
	var cloth_tint := Color(0.52, 0.56, 0.52) if archetype == 0 else (Color(0.45, 0.46, 0.50) if archetype == 1 else Color(0.42, 0.44, 0.48))
	var eye_glow := Color(0.85, 1.0, 0.25) if archetype == 0 else Color(1.0, 0.24, 0.14)
	for node: Node in skeleton.find_children("*", "MeshInstance3D", true, false):
		var mesh_inst := node as MeshInstance3D
		if mesh_inst == null or mesh_inst.mesh == null:
			continue
		var is_skin := SKIN_NAMES.has(mesh_inst.name)
		for idx: int in mesh_inst.mesh.get_surface_count():
			var base_mat := mesh_inst.get_active_material(idx) as StandardMaterial3D
			if base_mat == null:
				continue
			var mat := base_mat.duplicate() as StandardMaterial3D
			var mat_name := base_mat.resource_name.to_lower()
			if "eyewhite" in mat_name:
				mat.albedo_color = Color(0.14, 0.04, 0.04)
				mat.roughness = 0.35
			elif "pupil" in mat_name:
				mat.albedo_color = eye_glow
				mat.emission_enabled = true
				mat.emission = eye_glow
				mat.emission_energy_multiplier = 2.6
				mat.roughness = 0.2
			elif is_skin or "skin" in mat_name:
				mat.albedo_color = mat.albedo_color * skin_tint
				mat.roughness = maxf(mat.roughness, 0.78)
			elif not ("glass" in mat_name or "clear" in mat_name):
				mat.albedo_color = mat.albedo_color * cloth_tint
				mat.roughness = maxf(mat.roughness, 0.85)
			mesh_inst.set_surface_override_material(idx, mat)
