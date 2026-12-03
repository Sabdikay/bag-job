class_name PoliceEmergency
extends Node3D
## Instance-local lightbar and spatial siren for the imported cruisers.

const WAIL := preload("res://assets/vehicles/police/siren_wail.wav")
const YELP := preload("res://assets/vehicles/police/siren_yelp.wav")
const WHOOP := preload("res://assets/vehicles/police/siren_whoop.wav")
const HORN := preload("res://assets/vehicles/police/siren_horn.wav")
const RED := Color(1.0, 0.04, 0.03)
const BLUE := Color(0.06, 0.24, 1.0)

var lights_on := false
var responding := false
var siren: AudioStreamPlayer3D
var _cue: AudioStreamPlayer3D
var _car: StreetCar
var _clock := 0.0
var _siren_mode_time := 0.0
var _wail: AudioStreamWAV
var _yelp: AudioStreamWAV
var _lamp_materials: Dictionary[String, StandardMaterial3D] = {}
var _beacons: Array[OmniLight3D] = []


func setup(car: StreetCar) -> void:
	_car = car
	var lightbar := car.visuals.model.get_node("Lightbar") as Node3D
	position = car.to_local(lightbar.global_position)
	for mesh: MeshInstance3D in car.visuals.model.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(surface) as StandardMaterial3D
			if original == null or not original.resource_name.begins_with("M_LB_"):
				continue
			var label := original.resource_name.trim_prefix("M_LB_")
			if not _lamp_materials.has(label):
				_lamp_materials[label] = original.duplicate() as StandardMaterial3D
			mesh.set_surface_override_material(surface, _lamp_materials[label])
	for color: Color in [RED, BLUE]:
		var lamp := OmniLight3D.new()
		lamp.light_color = color
		lamp.omni_range = 9.5
		lamp.position.x = 0.54 if color == RED else -0.54
		lamp.hide()
		add_child(lamp)
		_beacons.append(lamp)
	siren = _spatial_audio("Siren", 95.0)
	_cue = _spatial_audio("SirenCue", 70.0)
	_wail = _looped(WAIL)
	_yelp = _looped(YELP)
	_set_lamps(0)


func _spatial_audio(label: String, distance: float) -> AudioStreamPlayer3D:
	var emitter := AudioStreamPlayer3D.new()
	emitter.name = label
	emitter.bus = &"SFX"
	emitter.unit_size = 14.0
	emitter.max_distance = distance
	emitter.volume_db = -10.0
	add_child(emitter)
	return emitter


func _looped(asset: AudioStreamWAV) -> AudioStreamWAV:
	var sample := asset.duplicate() as AudioStreamWAV
	sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sample.loop_end = roundi(sample.get_length() * sample.mix_rate)
	return sample


func set_response(active: bool, keep_lights: bool = false) -> void:
	lights_on = active or keep_lights
	responding = active
	if active:
		siren.stream = _wail
		siren.play()
		_cue.stream = WHOOP
		_cue.play()
	else:
		siren.stop()
		_cue.stop()
	_set_lamps(0)


func warn_clearance() -> void:
	if responding and not _cue.playing:
		_cue.stream = HORN
		_cue.play()


func _process(delta: float) -> void:
	if not lights_on:
		return
	_clock += delta
	_set_lamps(int(_clock * 12.0))
	if responding:
		_siren_mode_time += delta
		if _siren_mode_time >= 1.4:
			_siren_mode_time = 0.0
			var target := _yelp if _car.forward_speed() < 4.3 or absf(_car.steering) > 0.14 else _wail
			if siren.stream != target:
				siren.stream = target
				siren.play()


func _set_lamps(step: int) -> void:
	var red_active := lights_on and step % 8 in [0, 1, 3]
	var blue_active := lights_on and step % 8 in [4, 5, 7]
	for label: String in _lamp_materials:
		var red_lamp := label.begins_with("R") or label.ends_with("R")
		var blue_lamp := label.begins_with("B") or label.ends_with("B")
		var lit := (red_lamp and red_active) or (blue_lamp and blue_active)
		_lamp_materials[label].emission_energy_multiplier = 8.0 if lit else 0.0
	_beacons[0].visible = red_active
	_beacons[1].visible = blue_active
