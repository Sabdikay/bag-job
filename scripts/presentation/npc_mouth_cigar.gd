extends Node
## Hands-free cigar for the boss's authored cash and conversation gestures.

# Head-local lip centre at the right side of M_MouthLine, with the unlit end
# inserted about 9 mm behind the lip surface. The moustache is above this line.
@export var mouth_position := Vector3(0.012, 0.077, 0.105)
var _prop: SmokingProp
var _exhale: CPUParticles3D
var _breath_clock: float = 0.0


func _ready() -> void:
	var skeleton := get_parent().find_child("Skeleton3D", true, false) as Skeleton3D
	var attachment := BoneAttachment3D.new()
	attachment.name = "BossCigarMouth"
	attachment.bone_name = &"Head"
	skeleton.add_child(attachment)
	_prop = preload("res://scenes/objects/smoking_cigar.tscn").instantiate() as SmokingProp
	attachment.add_child(_prop)
	_prop.position = mouth_position
	_prop.rotation_degrees.x = 100.0
	_prop.set_lit(true)
	_exhale = preload("res://scripts/presentation/smoking_plume.gd").new() as CPUParticles3D
	_exhale.configure(1, SmokingProp._smoke_texture(), true)
	attachment.add_child(_exhale)
	_exhale.position = mouth_position + Vector3(0, 0, 0.02)
	_exhale.rotation.y = PI


func _process(delta: float) -> void:
	var alive: bool = not get_parent().is_dead() and not get_parent().is_knocked_out()
	_prop.set_lit(alive)
	if not alive:
		_exhale.emitting = false
		_breath_clock = 0
		return
	_breath_clock += delta
	if _breath_clock >= 8.0:
		_breath_clock = 0
		_prop.pulse_draw()
		_exhale.burst()
