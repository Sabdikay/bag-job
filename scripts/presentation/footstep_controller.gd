class_name FootstepController
extends AudioStreamPlayer3D
## Presentation only. Host detects contacts; each peer renders one spatial voice.

signal step_played(index: int)

@export var default_steps: Array[AudioStream] = [
	preload("res://assets/audio/footsteps/clips/footstep00.ogg"),
	preload("res://assets/audio/footsteps/clips/footstep01.ogg"),
	preload("res://assets/audio/footsteps/clips/footstep02.ogg"),
	preload("res://assets/audio/footsteps/clips/footstep03.ogg"),
	preload("res://assets/audio/footsteps/clips/footstep04.ogg"),
	preload("res://assets/audio/footsteps/clips/footstep05.ogg"),
	preload("res://assets/audio/footsteps/clips/footstep06.ogg"),
	preload("res://assets/audio/footsteps/clips/footstep07.ogg"),
	preload("res://assets/audio/footsteps/clips/footstep08.ogg"),
	preload("res://assets/audio/footsteps/clips/footstep09.ogg"),
]
@export_range(-60.0, 0.0, 0.5) var footstep_volume_db: float = -14.0
@export_range(0.0, 2.0, 0.1) var volume_variation_db: float = 1.0
@export_range(0.3, 4.0, 0.05) var step_distance: float = 1.6
@export_range(0.25, 2.0, 0.05) var cadence_scale: float = 1.0
@export_range(0.1, 1.0, 0.05) var minimum_speed: float = 0.25
## Phases of the two foot contacts in a full imported locomotion cycle.
@export var contact_phases: PackedFloat32Array = PackedFloat32Array([0.15, 0.65])
@export var use_animation_contacts: bool = true
## Future surface names map to stream arrays; unknown names use default_steps.
@export var surface_steps: Dictionary[StringName, Array] = {}
var surface: StringName = &"default"

var _body: CharacterBody3D
var _animation_player: AnimationPlayer
var _contact_animations: Array[StringName] = []
var _previous_position: Vector3
var _distance: float = 0.0
var _smoothed_speed: float = 0.0
var _moving_on_floor: bool = false
var _last_stream: AudioStream
var _cooldown: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	bus = &"SFX"
	_body = get_parent() as CharacterBody3D
	assert(_body != null, "FootstepController must be a child of CharacterBody3D")
	process_physics_priority = 101
	max_polyphony = 1
	_previous_position = _body.global_position
	_rng.randomize()
	bind_animation_player(_body.find_child("AnimationPlayer", true, false) as AnimationPlayer)


func bind_animation_player(animator: AnimationPlayer) -> void:
	if _animation_player == animator:
		return
	_animation_player = animator
	_contact_animations.clear()
	if use_animation_contacts and _animation_player != null:
		_install_contact_tracks()


func _install_contact_tracks() -> void:
	# Imported resources are shared. Only edit private copies for this actor.
	for library_name: StringName in _animation_player.get_animation_library_list():
		var original: AnimationLibrary = _animation_player.get_animation_library(library_name)
		var library := original.duplicate() as AnimationLibrary
		for animation_name: StringName in original.get_animation_list():
			var short_name: String = String(animation_name).get_slice("/", String(animation_name).get_slice_count("/") - 1).to_lower()
			if short_name.trim_suffix("_loop") not in ["walk", "run", "crouchwalk", "armedwalk"]:
				continue
			var animation := original.get_animation(animation_name).duplicate(true) as Animation
			var track: int = animation.add_track(Animation.TYPE_METHOD)
			var animation_root: Node = _animation_player.get_node(_animation_player.root_node)
			animation.track_set_path(track, animation_root.get_path_to(self))
			for phase: float in contact_phases:
				animation.track_insert_key(track, clampf(phase, 0.0, 0.999) * animation.length,
					{"method": &"animation_contact", "args": []})
			library.remove_animation(animation_name)
			library.add_animation(animation_name, animation)
			_contact_animations.append(StringName((String(library_name) + "/" if library_name != &"" else "") + String(animation_name)))
		_animation_player.remove_animation_library(library_name)
		_animation_player.add_animation_library(library_name, library)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	var displacement: Vector3 = _body.global_position - _previous_position
	_previous_position = _body.global_position
	var distance: float = Vector2(displacement.x, displacement.z).length()
	var speed: float = distance / maxf(delta, 0.00001)
	# Reject teleports, wall pushing, idle jitter, jumps and moving platforms.
	_moving_on_floor = (_body.is_on_floor() and _body.velocity.y <= 0.1
		and Vector2(_body.velocity.x, _body.velocity.z).length() >= minimum_speed
		and speed >= minimum_speed and distance < maxf(1.0, 20.0 * delta))
	if not _moving_on_floor:
		_distance = 0.0
		_smoothed_speed = 0.0
		return
	_smoothed_speed = lerpf(_smoothed_speed, speed, 1.0 - exp(-12.0 * delta))
	if _animation_player != null and _contact_animations.has(_animation_player.current_animation):
		var animation: Animation = _animation_player.get_animation(_animation_player.current_animation)
		# Two contacts per loop; match animation contacts to actual ground speed.
		var contact_rate: float = minf(_smoothed_speed * cadence_scale / step_distance,
			1.0 / _minimum_step_interval())
		_animation_player.speed_scale = maxf(0.05,
			contact_rate * animation.length / max(1, contact_phases.size()))
		_distance = 0.0
		return
	_distance += minf(distance * cadence_scale, delta * step_distance / _minimum_step_interval())
	if _distance >= step_distance:
		_distance = fmod(_distance, step_distance)
		_request_step()


func _minimum_step_interval() -> float:
	# Reserve enough time for any variant at the lowest pitch. Otherwise long
	# recordings discard alternate sprint contacts and make running sound slower.
	var samples: Array = surface_steps.get(surface, default_steps)
	if samples.is_empty():
		samples = default_steps
	var interval: float = 0.12
	for sample: Variant in samples:
		if sample is AudioStream:
			interval = maxf(interval, (sample as AudioStream).get_length() / 0.95)
	return interval + 0.02


func animation_contact() -> void:
	if multiplayer.is_server() and _moving_on_floor and _body.is_on_floor() and _body.velocity.y <= 0.1:
		_request_step()


func _request_step() -> void:
	if _cooldown > 0.0 or playing:
		return
	var samples: Array = surface_steps.get(surface, default_steps)
	if samples.is_empty():
		samples = default_steps
	var candidates: Array[int] = []
	for index: int in range(samples.size()):
		if samples[index] is AudioStream and samples[index] != _last_stream:
			candidates.append(index)
	if candidates.is_empty():
		for index: int in range(samples.size()):
			if samples[index] is AudioStream:
				candidates.append(index)
	if candidates.is_empty():
		return
	var index: int = candidates[_rng.randi_range(0, candidates.size() - 1)]
	_last_stream = samples[index] as AudioStream
	var pitch: float = _rng.randf_range(0.95, 1.05)
	var gain: float = _rng.randf_range(-volume_variation_db, volume_variation_db)
	_cooldown = maxf(0.12, _last_stream.get_length() / pitch)
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_play_step(surface, index, pitch, gain)
	else:
		_play_step.rpc(surface, index, pitch, gain)


@rpc("authority", "call_local", "unreliable")
func _play_step(surface_name: StringName, index: int, pitch: float, gain: float) -> void:
	var samples: Array = surface_steps.get(surface_name, default_steps)
	if samples.is_empty():
		samples = default_steps
	if playing or index < 0 or index >= samples.size() or not samples[index] is AudioStream:
		return
	stream = samples[index] as AudioStream
	pitch_scale = clampf(pitch, 0.95, 1.05)
	volume_db = footstep_volume_db + clampf(gain, -volume_variation_db, volume_variation_db)
	play()
	step_played.emit(index)
