@tool
extends "res://scripts/presentation/decorative_gems.gd"
## Original watch presentation only: crystal reflections, running hands and exposed movement.
@export var real_time := true
@export var start_time := Vector3i(10, 9, 36)
@export var chronograph_running := false

const GLASS := preload("res://assets/models/jewelry/watches/collection/watch_crystal.gdshader")
const WHEELS := {"CentreWheel": 1.0 / 60.0, "ThirdWheel": -1.0 / 8.0, "FourthWheel": 1.0, "Barrel1": -1.0 / 720.0, "Barrel2": 1.0 / 720.0}
static var _glass: ShaderMaterial
var _hands: Dictionary[String, Node3D] = {}
var _time := 0.0
var _chrono := 0.0

func _ready() -> void:
	super._ready()
	var source := get_node_or_null("Model")
	if source == null:
		set_process(false)
		return
	for part: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		var key := String(part.name)
		if key == "Crystal":
			if _glass == null:
				_glass = ShaderMaterial.new()
				_glass.shader = GLASS
				_glass.set_shader_parameter("studio", STUDIO)
			part.material_override = _glass
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif key == "Dial":
			for i in part.mesh.get_surface_count():
				var mat := part.mesh.surface_get_material(i) as BaseMaterial3D
				if mat and mat.resource_name.begins_with("M_Dial"):
					var dial := mat.duplicate() as BaseMaterial3D
					dial.clearcoat_enabled = false
					dial.roughness = 0.5
					part.set_surface_override_material(i, dial)
		if key.ends_with("Hand") or key.ends_with("Counter") or WHEELS.has(key) or key in ["Balance", "Tourbillon"]:
			_hands[key] = part
	_time = start_time.x * 3600.0 + start_time.y * 60.0 + start_time.z
	set_process(not _hands.is_empty())

func _process(delta: float) -> void:
	_time += delta
	if real_time and not Engine.is_editor_hint():
		_time = fposmod(Time.get_unix_time_from_system() + Time.get_time_zone_from_system().bias * 60.0, 86400.0)
	if chronograph_running:
		_chrono += delta
	set_clock(_time)

func _turn(part: String, turns: float) -> void:
	if _hands.has(part):
		_hands[part].rotation.y = -fposmod(turns, 1.0) * TAU

## Update the movement for a given number of seconds since midnight.
func set_clock(seconds: float) -> void:
	var beat := floorf(seconds * 8.0) / 8.0
	_turn("HourHand", seconds / 43200.0)
	_turn("MinuteHand", seconds / 3600.0)
	_turn("SecondHand", beat / 60.0)
	_turn("ChronoHand", floorf(_chrono * 8.0) / 480.0)
	_turn("MinuteCounter", _chrono / 1800.0)
	_turn("HourCounter", _chrono / 43200.0)
	_turn("Tourbillon", beat / 60.0)
	for wheel: String in WHEELS:
		_turn(wheel, beat / 60.0 * WHEELS[wheel])
	if _hands.has("Balance"):
		_hands["Balance"].rotation.y = sin(seconds * TAU * 4.0) * 2.4

func chronograph_reset() -> void:
	chronograph_running = false
	_chrono = 0.0
