class_name SlotContentRandomizer
extends Node3D
## Decorative content only. Each direct Marker3D child holds at most one model.
## Model wrapper scenes own import-specific pivots, orientation and scale.

@export var model_scenes: Array[PackedScene] = []
## Missing entries default to weight 1; non-positive entries disable a model.
@export var model_weights: PackedFloat32Array = PackedFloat32Array()
@export_range(0, 256) var filled_slot_count: int = 12
## In this node's local units. Zero disables avoidance of neighbouring repeats.
@export var neighbour_distance: float = 0.66

var _spawned: Array[Node3D] = []
var _selection: PackedInt32Array = PackedInt32Array()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	regenerate()


## A non-negative seed reproduces a layout for inspection; default uses entropy.
func regenerate(generation_seed: int = -1) -> void:
	for instance: Node3D in _spawned:
		if is_instance_valid(instance):
			instance.free()
	_spawned.clear()
	_selection.clear()
	if generation_seed < 0:
		_rng.randomize()
	else:
		_rng.seed = generation_seed

	var slots: Array[Marker3D] = []
	for child: Node in get_children():
		if child is Marker3D:
			slots.append(child as Marker3D)
	_selection.resize(slots.size())
	_selection.fill(-1)
	for slot_index: int in range(mini(filled_slot_count, slots.size())):
		var candidates: Array[int] = []
		var preferred: Array[int] = []
		for model_index: int in range(model_scenes.size()):
			if model_scenes[model_index] == null or _weight(model_index) <= 0.0:
				continue
			candidates.append(model_index)
			var repeats_neighbour: bool = false
			for previous: int in range(slot_index):
				if _selection[previous] != model_index or neighbour_distance <= 0.0:
					continue
				if slots[previous].position.distance_to(slots[slot_index].position) <= neighbour_distance:
					repeats_neighbour = true
					break
			if not repeats_neighbour:
				preferred.append(model_index)
		var chosen: int = _choose(preferred if not preferred.is_empty() else candidates)
		if chosen < 0:
			continue
		var instance: Node = model_scenes[chosen].instantiate()
		if not instance is Node3D:
			instance.free()
			push_error("Slot content requires a Node3D model wrapper.")
			continue
		slots[slot_index].add_child(instance)
		_spawned.append(instance as Node3D)
		_selection[slot_index] = chosen


func get_selection() -> PackedInt32Array:
	return _selection.duplicate()


func _weight(index: int) -> float:
	return model_weights[index] if index < model_weights.size() else 1.0


func _choose(candidates: Array[int]) -> int:
	var total: float = 0.0
	for index: int in candidates:
		total += _weight(index)
	if total <= 0.0:
		return -1
	var roll: float = _rng.randf() * total
	for index: int in candidates:
		roll -= _weight(index)
		if roll < 0.0:
			return index
	return candidates.back()
