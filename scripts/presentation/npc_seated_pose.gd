extends Node
## Private seated variants preserve authored cash/face/hand tracks and bone lengths.

var actor: CharacterBody3D
var persona: Node3D
var chair: PhysicsBody3D
var collider: CollisionShape3D
var seated: bool = false
var amount: float = 0.0
var _skeleton: Skeleton3D
var _player: AnimationPlayer
var _variants: Dictionary = {}
var _height: float
var _radius: float
var _excluded: bool = false
var _root_offset: Vector3
var desk: PhysicsBody3D


func setup(body: CharacterBody3D, model: Node3D, seat: PhysicsBody3D, shape: CollisionShape3D, root_offset: Vector3) -> void:
	actor = body
	persona = model
	chair = seat
	collider = shape
	_root_offset = root_offset
	_skeleton = persona.find_child("Skeleton3D", true, false) as Skeleton3D
	_player = persona._animation_player
	_height = (collider.shape as CapsuleShape3D).height
	_radius = (collider.shape as CapsuleShape3D).radius
	_player.add_animation_library(&"_seated", AnimationLibrary.new())
	_player.animation_finished.connect(_on_animation_finished)


func _on_animation_finished(clip: StringName) -> void:
	if seated and String(clip).begins_with("_seated/") and not persona.is_dead() and not persona.is_knocked_out():
		_player.play(resolve(persona._prepare_animation(persona._resolve_animation(&"Idle"))), 0.15)


func set_seated(value: bool) -> void:
	seated = value
	if value and not _excluded:
		_excluded = true
		actor.add_collision_exception_with(chair)
		if chair is CarryableLoot:
			chair.set_contact_exception(actor, true)
		if desk != null:
			actor.add_collision_exception_with(desk)
			if desk is CarryableLoot:
				desk.set_contact_exception(actor, true)


func resolve(standing_clip: StringName) -> StringName:
	if not seated or chair is StaticBody3D:
		return standing_clip
	if _variants.has(standing_clip):
		return _variants[standing_clip]
	var clip := _player.get_animation(standing_clip).duplicate() as Animation
	var targets: Dictionary = {}
	for side: String in ["Left", "Right"]:
		var upper := _skeleton.find_bone(side + "UpperLeg")
		var lower := _skeleton.find_bone(side + "LowerLeg")
		var foot := _skeleton.find_bone(side + "Foot")
		var upper_rest := _skeleton.get_bone_global_rest(upper).basis
		var lower_rest := _skeleton.get_bone_global_rest(lower).basis
		var thigh := Vector3(0.14 if side == "Left" else -0.14, -0.36, 0.92).normalized()
		var upper_target := Basis(Quaternion(upper_rest.y.normalized(), thigh)) * upper_rest
		var lower_target := Basis(Quaternion(lower_rest.y.normalized(), Vector3.DOWN)) * lower_rest
		var hips := _skeleton.get_bone_global_rest(_skeleton.get_bone_parent(upper)).basis
		targets[side + "UpperLeg"] = (hips.inverse() * upper_target).get_rotation_quaternion()
		targets[side + "LowerLeg"] = (upper_target.inverse() * lower_target).get_rotation_quaternion()
		targets[side + "Foot"] = (lower_target.inverse() * _skeleton.get_bone_global_rest(foot).basis).get_rotation_quaternion()
	for track: int in clip.get_track_count():
		var bone := String(clip.track_get_path(track)).get_slice(":", 1)
		for key: int in clip.track_get_key_count(track):
			if bone == "Hips" and clip.track_get_type(track) == Animation.TYPE_POSITION_3D:
				var point: Vector3 = clip.track_get_key_value(track, key)
				point.y -= 0.197
				clip.track_set_key_value(track, key, point)
			elif targets.has(bone) and clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				clip.track_set_key_value(track, key, targets[bone])
	var name_in_library := StringName(String(standing_clip).replace("/", "_"))
	_player.get_animation_library(&"_seated").add_animation(name_in_library, clip)
	var resolved := StringName("_seated/" + String(name_in_library))
	_variants[standing_clip] = resolved
	return resolved


func _process(delta: float) -> void:
	if actor == null or persona.is_dead() or persona.is_knocked_out():
		return
	if not seated and amount == 0.0 and not _excluded:
		return # Do not rebuild a walking body's shape/contact cache every frame.
	amount = move_toward(amount, 1.0 if seated else 0.0, delta * 1.5)
	var weight := smoothstep(0.0, 1.0, amount)
	var seat_position := chair.global_position + Basis(Vector3.UP, chair.global_rotation.y) * _root_offset
	persona.position = actor.to_local(seat_position) * weight
	persona.rotation.y = lerp_angle(0.0, chair.global_rotation.y - actor.global_rotation.y, weight)
	var capsule := collider.shape as CapsuleShape3D
	var height := lerpf(_height, _height - 0.197, weight)
	var radius := lerpf(_radius, 0.28, weight)
	if not is_equal_approx(capsule.height, height):
		capsule.height = height
	if not is_equal_approx(capsule.radius, radius):
		capsule.radius = radius
	collider.position = persona.position + Vector3.UP * capsule.height * 0.5
	collider.position.y += weight * 0.03
	if not seated and amount == 0.0 and _excluded:
		_excluded = false
		actor.remove_collision_exception_with(chair)
		if chair is CarryableLoot:
			chair.set_contact_exception(actor, false)
		if desk != null:
			actor.remove_collision_exception_with(desk)
			if desk is CarryableLoot:
				desk.set_contact_exception(actor, false)
