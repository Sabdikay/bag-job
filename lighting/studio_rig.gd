@tool
extends Node3D
## Instance in a showroom; use the Environment resources alone in a level.
## Changing preset resets its tuning values. Other exports override that preset.

enum Preset { CHARACTER, PROP_SHOWCASE }

const CHARACTER_ENVIRONMENT: Environment = preload("res://lighting/studio_environment.tres")
const PROP_ENVIRONMENT: Environment = preload("res://lighting/studio_environment_prop.tres")

@export var preset: Preset = Preset.CHARACTER:
	set(value):
		preset = value
		var is_prop: bool = preset == Preset.PROP_SHOWCASE
		key_energy = 1.3 if is_prop else 1.15
		fill_energy = 0.35 if is_prop else 0.30
		rim_energy = 1.2 if is_prop else 0.85
		sky_energy = 0.6 if is_prop else 0.55
		top_energy = 0.35
		exposure = 0.85 if is_prop else 0.95
		saturation = 1.25 if is_prop else 1.18
		_apply_settings()
		notify_property_list_changed()

@export_group("Light energies")
@export_range(0.0, 8.0, 0.01) var key_energy: float = 1.15:
	set(value):
		key_energy = value
		_apply_settings()
@export_range(0.0, 8.0, 0.01) var fill_energy: float = 0.30:
	set(value):
		fill_energy = value
		_apply_settings()
@export_range(0.0, 8.0, 0.01) var rim_energy: float = 0.85:
	set(value):
		rim_energy = value
		_apply_settings()
## Sky-sourced ambient energy; the sky remains the reflection source.
@export_range(0.0, 8.0, 0.01) var sky_energy: float = 0.55:
	set(value):
		sky_energy = value
		_apply_settings()
@export_range(0.0, 8.0, 0.01) var top_energy: float = 0.35:
	set(value):
		top_energy = value
		_apply_settings()

@export_group("Look")
@export_range(0.01, 4.0, 0.01) var exposure: float = 0.95:
	set(value):
		exposure = value
		_apply_settings()
@export_range(0.0, 2.0, 0.01) var saturation: float = 1.18:
	set(value):
		saturation = value
		_apply_settings()
## Optional showroom reflections. Only supported by Forward+.
@export var enable_ssr: bool = false:
	set(value):
		enable_ssr = value
		_apply_settings()
## Optional dynamic GI; meshes must use GI Mode Static to contribute.
@export var enable_sdfgi: bool = false:
	set(value):
		enable_sdfgi = value
		_apply_settings()

@export_group("Shadows")
## Gameplay enclosures need every direct light occluded, including fill and rim.
## Leave off only for the isolated studio preset's cheaper, artistic fill.
@export var occlude_secondary_lights: bool = false:
	set(value):
		occlude_secondary_lights = value
		_apply_settings()
## Use 5–10 m for close-ups, 20–40 m for gameplay-scale previews.
@export_range(1.0, 100.0, 0.5) var shadow_distance: float = 30.0:
	set(value):
		shadow_distance = value
		_apply_settings()
## Raise this first if paper or straps show stripes; check for detached shadows.
@export_range(0.0, 4.0, 0.05) var shadow_normal_bias: float = 1.75:
	set(value):
		shadow_normal_bias = value
		_apply_settings()

var _environment_preset: int = -1
var _environment: Environment


func _ready() -> void:
	_apply_settings()
	if not Engine.is_editor_hint():
		var settings = get_node_or_null("/root/GameSettings")
		if settings != null and settings.has_signal("graphics_settings_changed"):
			settings.graphics_settings_changed.connect(_apply_runtime_graphics_settings)
			_apply_runtime_graphics_settings()


func _apply_runtime_graphics_settings() -> void:
	var settings = get_node_or_null("/root/GameSettings")
	if settings == null or _environment == null:
		return
	_environment.ssao_enabled = settings.ssao_enabled
	_environment.ssil_enabled = settings.ssil_enabled
	_environment.glow_enabled = settings.glow_enabled
	var key_light: DirectionalLight3D = get_node_or_null("Key") as DirectionalLight3D
	if key_light != null:
		key_light.shadow_enabled = settings.shadow_quality > 0
		if settings.shadow_quality <= 1:
			key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		else:
			key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	for light_name in ["Fill", "Rim"]:
		var light := get_node_or_null(light_name) as DirectionalLight3D
		if light != null:
			if not settings.secondary_shadows_enabled or settings.shadow_quality == 0:
				light.visible = false
			else:
				light.visible = true
				light.shadow_enabled = occlude_secondary_lights
				if light.shadow_enabled:
					light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if settings.shadow_quality <= 1 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS


func _apply_settings() -> void:
	if not is_node_ready():
		return
	if _environment == null or _environment_preset != preset:
		var template: Environment = PROP_ENVIRONMENT if preset == Preset.PROP_SHOWCASE else CHARACTER_ENVIRONMENT
		# Deep-copy the sky too: editing one instance must never affect another.
		_environment = template.duplicate(true) as Environment
		_environment_preset = preset
		$WorldEnvironment.environment = _environment
	var forward_plus: bool = RenderingServer.get_current_rendering_method() == "forward_plus"
	_environment.ambient_light_energy = sky_energy
	_environment.tonemap_exposure = exposure
	_environment.adjustment_saturation = saturation
	_environment.ssao_enabled = forward_plus
	_environment.ssil_enabled = forward_plus
	_environment.ssr_enabled = enable_ssr and forward_plus
	_environment.sdfgi_enabled = enable_sdfgi and forward_plus
	$Key.light_energy = key_energy
	$Fill.light_energy = fill_energy
	$Rim.light_energy = rim_energy
	$Top.light_energy = top_energy
	$Top.visible = preset == Preset.PROP_SHOWCASE
	$Key.directional_shadow_max_distance = shadow_distance
	$Key.shadow_normal_bias = shadow_normal_bias
	for light: DirectionalLight3D in [$Fill, $Rim, $Top]:
		light.shadow_enabled = occlude_secondary_lights
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		light.directional_shadow_blend_splits = true
		light.directional_shadow_max_distance = shadow_distance
		light.shadow_bias = 0.03
		light.shadow_normal_bias = shadow_normal_bias
		light.light_angular_distance = 2.0
		light.shadow_blur = 1.5
