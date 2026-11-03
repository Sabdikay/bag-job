class_name CarryableSafe
extends CharacterBody3D
## Host-owned two-person carry controller for the oversized safe.

signal carry_state_changed(is_carrying: bool)
signal handle_released(message: String)

@export var carry_speed: float = 1.5
@export var carrier_distance: float = 1.25
@export var release_distance: float = 1.6

var _carriers: Array[CharacterBody3D] = []
var _handle_carriers: Dictionary = {}
var _fixed_rotation: Basis


func _ready() -> void:
	_fixed_rotation = global_basis


func _physics_process(_delta: float) -> void:
	if not _has_authority():
		return
	global_basis = _fixed_rotation
	if _carriers.is_empty():
		velocity = Vector3.ZERO
		return
	if not _carriers_are_valid():
		for carrier: CharacterBody3D in _carriers.duplicate():
			if not _carrier_is_valid(carrier):
				_remove_carrier(carrier, "Safe handle released: you moved too far away.")
		return

	var direction: Vector3 = Vector3.ZERO
	for carrier: CharacterBody3D in _carriers:
		direction += carrier.velocity
	direction /= float(_carriers.size())
	direction.y = 0.0
	var speed: float = carry_speed if _carriers.size() == 2 else carry_speed * 0.5
	velocity = direction.limit_length(speed)
	move_and_collide(velocity * _delta)
	global_basis = _fixed_rotation


func request_handle(actor: CharacterBody3D, handle: Node3D) -> bool:
	if not _has_authority() or not _is_approved_handle(handle):
		return false
	if not is_instance_valid(actor) or actor in _carriers or not actor.has_method("set_safe_carrying"):
		return false
	if actor.global_position.distance_to(handle.global_position) > carrier_distance:
		return false
	if _handle_carriers.has(handle):
		return false
	_handle_carriers[handle] = actor
	_carriers.append(actor)
	if actor.has_method("set_safe_carrying"):
		actor.call("set_safe_carrying", true, self, handle)
	carry_state_changed.emit(true)
	return true


func release_carrier(actor: CharacterBody3D) -> bool:
	if not _has_authority() or actor not in _carriers:
		return false
	_remove_carrier(actor)
	return true


func release_all() -> void:
	if _has_authority():
		_release_all()


func is_being_carried() -> bool:
	return not _carriers.is_empty()


func get_carrier_count() -> int:
	return _carriers.size()


func get_handle(handle_name: StringName) -> Node3D:
	var handles: Node3D = get_node_or_null("Handles") as Node3D
	var handle_path: NodePath = NodePath(String(handle_name))
	if handles != null:
		handle_path = NodePath("Handles/" + String(handle_name))
	return get_node_or_null(handle_path) as Node3D


func _is_approved_handle(handle: Node3D) -> bool:
	if handle == null:
		return false
	var handles: Node3D = get_node_or_null("Handles") as Node3D
	return handle.get_parent() == handles if handles != null else handle.get_parent() == self


func _carriers_are_valid() -> bool:
	for carrier: CharacterBody3D in _carriers:
		if not _carrier_is_valid(carrier):
			return false
	return true


func _carrier_is_valid(carrier: CharacterBody3D) -> bool:
	if not is_instance_valid(carrier) or not carrier.is_inside_tree():
		return false
	var handle: Node3D = _handle_for_carrier(carrier)
	return is_instance_valid(handle) and carrier.global_position.distance_to(handle.global_position) <= release_distance


func _handle_for_carrier(carrier: CharacterBody3D) -> Node3D:
	for handle: Variant in _handle_carriers:
		if _handle_carriers[handle] == carrier:
			return handle as Node3D
	return self


func _remove_carrier(actor: CharacterBody3D, message: String = "") -> void:
	_carriers.erase(actor)
	for handle: Variant in _handle_carriers.keys():
		if _handle_carriers[handle] == actor:
			_handle_carriers.erase(handle)
			break
	if is_instance_valid(actor) and actor.has_method("set_safe_carrying"):
		actor.call("set_safe_carrying", false, null, null)
	if not message.is_empty():
		handle_released.emit(message)
		if is_instance_valid(actor) and actor.has_method("show_interaction_message"):
			actor.call("show_interaction_message", message)
	carry_state_changed.emit(not _carriers.is_empty())


func _release_all() -> void:
	for carrier: CharacterBody3D in _carriers.duplicate():
		_remove_carrier(carrier)
	_handle_carriers.clear()


func _exit_tree() -> void:
	_release_all()


func _has_authority() -> bool:
	return multiplayer.is_server() and is_multiplayer_authority()
