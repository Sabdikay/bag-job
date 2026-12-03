extends Node3D

const Interaction := preload("res://scripts/safehouse/interaction.gd")
const Terminal := preload("res://scripts/safehouse/mission_terminal.gd")
const AMBIENCE_BUS := &"SafehouseAmbience"

@onready var _world_environment: WorldEnvironment = $WorldEnvironment
@onready var _terminal: Terminal = $MissionTerminal
@onready var _flickering_light: SpotLight3D = $Garage/Practicals/RearPendant
@onready var _flicker_strength := _flickering_light.light_energy

var _shadow_lights: Array[Light3D] = []


func _ready() -> void:
	for node: Node in find_children("*", "Light3D", true, false):
		var light := node as Light3D
		if light.shadow_enabled:
			_shadow_lights.append(light)
	_world_environment.environment = _world_environment.environment.duplicate()
	GameSettings.graphics_settings_changed.connect(_apply_graphics)
	_apply_graphics()
	_setup_sound()
	_connect_interactables()


func _process(_delta: float) -> void:
	var phase := float(Time.get_ticks_msec()) * 0.001
	var dip := pow(maxf(0.0, sin(phase * 1.41) * sin(phase * 23.0)), 12.0)
	_flickering_light.light_energy = _flicker_strength * (1.0 - 0.19 * dip)


func _apply_graphics() -> void:
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	var quality: int = GameSettings.shadow_quality
	var environment := _world_environment.environment
	environment.ssao_enabled = forward and GameSettings.ssao_enabled
	environment.glow_enabled = forward and GameSettings.glow_enabled
	environment.volumetric_fog_enabled = forward and quality >= GameSettings.ShadowQuality.MEDIUM
	for light: Light3D in _shadow_lights:
		light.shadow_enabled = GameSettings.secondary_shadows_enabled and quality > GameSettings.ShadowQuality.OFF


func _setup_sound() -> void:
	var index := AudioServer.get_bus_index(AMBIENCE_BUS)
	if index == -1:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, AMBIENCE_BUS)
		AudioServer.set_bus_send(index, &"SFX")
	for audio: AudioStreamPlayer3D in $Audio.find_children("*", "AudioStreamPlayer3D", true, false):
		audio.bus = AMBIENCE_BUS
		(audio.stream as AudioStreamOggVorbis).loop = true
		audio.play()


func _connect_interactables() -> void:
	_connect_switch($Garage/LightSwitch, $Garage/Practicals)
	_connect_switch($Lounge/LightSwitch, $Lounge/Practicals)
	_connect_switch($Planning/LightSwitch, $Planning/Practicals)
	_connect_switch($Armory/LightSwitch, $Armory/Practicals)
	($Lounge/TVSwitch as Interaction).used.connect(_toggle_tv)
	($Planning/Computer as Interaction).used.connect(_terminal.open_for)
	_terminal.departure_requested.connect(func() -> void: get_node("/root/SettingsMenu").depart_safehouse())


func _connect_switch(button: Interaction, practicals: Node3D) -> void:
	button.used.connect(func(_actor: CharacterBody3D) -> void: practicals.visible = not practicals.visible)


func _toggle_tv(_actor: CharacterBody3D) -> void:
	var screen := $Lounge/Television/Screen as MeshInstance3D
	screen.visible = not screen.visible
	$Lounge/Television/ScreenGlow.visible = screen.visible
	($Lounge/TVSwitch as Interaction).label = "Выключить телевизор" if screen.visible else "Включить телевизор"
