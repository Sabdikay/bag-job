extends Node

signal settings_changed()
signal graphics_settings_changed()
signal player_avatar_changed(avatar: int)

const SETTINGS_FILE_PATH := "user://game_settings.cfg"
const CONTROLS_SECTION := "controls"
const AUDIO_SECTION := "audio"
const GRAPHICS_SECTION := "graphics"
const PLAYER_SECTION := "player"

enum Avatar { COOL_GUY, HEIST_ROBBER, DEX, COLE }

# Audio & Controls Defaults
const DEFAULT_KEY: int = KEY_F
const DEFAULT_HANDS: int = 2
const DEFAULT_MASTER_VOLUME: float = 1.0
const DEFAULT_SFX_VOLUME: float = 1.0
const DEFAULT_MUSIC_VOLUME: float = 1.0
const DEFAULT_MOUSE_SENSITIVITY: float = 0.002
const MIN_MOUSE_SENSITIVITY: float = 0.0004
const MAX_MOUSE_SENSITIVITY: float = 0.008

# Display & Graphics Enums
enum WindowMode { WINDOWED, BORDERLESS, FULLSCREEN }
enum GraphicsPreset { LOW, MEDIUM, HIGH, CUSTOM }
enum ShadowQuality { OFF, LOW, MEDIUM, HIGH }
enum AntiAliasing { DISABLED, FXAA, MSAA_2X, MSAA_2X_FXAA, TAA, TAA_FXAA }

# Presets and old profiles use the filter previously tied to shadow quality.
const SHADOW_FILTER_BY_QUALITY: Array[RenderingServer.ShadowQuality] = [
	RenderingServer.SHADOW_QUALITY_HARD,
	RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
	RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
]

# Graphics Defaults (Defaulting to HIGH for clean, native, artifact-free visuals)
const DEFAULT_GRAPHICS_PRESET: int = GraphicsPreset.HIGH
const DEFAULT_RENDER_SCALE: float = 1.0
const DEFAULT_FSR_ENABLED: bool = false
const DEFAULT_SHADOW_QUALITY: int = ShadowQuality.HIGH
const DEFAULT_SSAO: bool = true
const DEFAULT_SSIL: bool = true
const DEFAULT_GLOW: bool = true
const DEFAULT_SECONDARY_SHADOWS: bool = true
const DEFAULT_AA: int = AntiAliasing.TAA_FXAA
const DEFAULT_MAX_FPS: int = 0
const DEFAULT_SHOW_FPS: bool = false
const DEFAULT_WINDOW_MODE: int = WindowMode.WINDOWED
const DEFAULT_VSYNC_ENABLED: bool = true

# Current settings - Controls & Audio
var taunt_key: int = DEFAULT_KEY
var taunt_hands: int = DEFAULT_HANDS # 1/2 = gestures, 3 = joint, 4 = cigar
var master_volume: float = DEFAULT_MASTER_VOLUME # 0.0 .. 1.0
var sfx_volume: float = DEFAULT_SFX_VOLUME # 0.0 .. 1.0
var music_volume: float = DEFAULT_MUSIC_VOLUME # 0.0 .. 1.0
var mouse_sensitivity: float = DEFAULT_MOUSE_SENSITIVITY
var player_avatar: int = Avatar.COOL_GUY

# Current settings - Graphics
var graphics_preset: int = DEFAULT_GRAPHICS_PRESET
var render_scale: float = DEFAULT_RENDER_SCALE
var fsr_enabled: bool = DEFAULT_FSR_ENABLED
var shadow_quality: int = DEFAULT_SHADOW_QUALITY
var shadow_filter_quality: RenderingServer.ShadowQuality = SHADOW_FILTER_BY_QUALITY[DEFAULT_SHADOW_QUALITY] as RenderingServer.ShadowQuality
var ssao_enabled: bool = DEFAULT_SSAO
var ssil_enabled: bool = DEFAULT_SSIL
var glow_enabled: bool = DEFAULT_GLOW
var secondary_shadows_enabled: bool = DEFAULT_SECONDARY_SHADOWS
var anti_aliasing: int = DEFAULT_AA
var max_fps: int = DEFAULT_MAX_FPS
var show_fps: bool = DEFAULT_SHOW_FPS
var window_mode: int = DEFAULT_WINDOW_MODE
var vsync_enabled: bool = DEFAULT_VSYNC_ENABLED

# FPS HUD element
var _fps_canvas_layer: CanvasLayer
var _fps_label: Label
var _fps_update_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply_input_mapping()
	apply_audio_settings()
	_setup_fps_overlay()
	call_deferred("apply_graphics_settings")


func _process(delta: float) -> void:
	if show_fps and _fps_label != null and _fps_canvas_layer != null and _fps_canvas_layer.visible:
		_fps_update_timer += delta
		if _fps_update_timer >= 0.25:
			_fps_update_timer = 0.0
			var current_fps := Engine.get_frames_per_second()
			_fps_label.text = "FPS: %d" % current_fps
			if current_fps >= 50:
				_fps_label.add_theme_color_override("font_color", Color(0.2, 0.95, 0.4, 0.9))
			elif current_fps >= 30:
				_fps_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.2, 0.9))
			else:
				_fps_label.add_theme_color_override("font_color", Color(0.95, 0.3, 0.2, 0.9))


func _setup_fps_overlay() -> void:
	_fps_canvas_layer = CanvasLayer.new()
	_fps_canvas_layer.name = "FPSOverlay"
	_fps_canvas_layer.layer = 125
	_fps_canvas_layer.visible = show_fps
	add_child(_fps_canvas_layer)

	_fps_label = Label.new()
	_fps_label.name = "FPSLabel"
	_fps_label.text = "FPS: --"
	_fps_label.offset_left = 18.0
	_fps_label.offset_top = 88.0
	_fps_label.offset_right = 160.0
	_fps_label.offset_bottom = 112.0
	_fps_label.add_theme_font_size_override("font_size", 13)
	_fps_label.add_theme_color_override("font_color", Color(0.2, 0.95, 0.4, 0.9))
	_fps_canvas_layer.add_child(_fps_label)


func load_settings() -> void:
	var config := ConfigFile.new()
	var err := config.load(SETTINGS_FILE_PATH)
	player_avatar = normalize_avatar(int(config.get_value(PLAYER_SECTION, "avatar", Avatar.COOL_GUY)))
	if err == OK:
		taunt_key = int(config.get_value(CONTROLS_SECTION, "taunt_key", DEFAULT_KEY))
		taunt_hands = int(config.get_value(CONTROLS_SECTION, "taunt_hands", DEFAULT_HANDS))
		if taunt_hands < 1 or taunt_hands > 4:
			taunt_hands = DEFAULT_HANDS
		master_volume = clampf(float(config.get_value(AUDIO_SECTION, "master_volume", DEFAULT_MASTER_VOLUME)), 0.0, 1.0)
		sfx_volume = clampf(float(config.get_value(AUDIO_SECTION, "sfx_volume", DEFAULT_SFX_VOLUME)), 0.0, 1.0)
		music_volume = clampf(float(config.get_value(AUDIO_SECTION, "music_volume", DEFAULT_MUSIC_VOLUME)), 0.0, 1.0)
		mouse_sensitivity = clampf(float(config.get_value(CONTROLS_SECTION, "mouse_sensitivity", DEFAULT_MOUSE_SENSITIVITY)), MIN_MOUSE_SENSITIVITY, MAX_MOUSE_SENSITIVITY)

		graphics_preset = int(config.get_value(GRAPHICS_SECTION, "preset", DEFAULT_GRAPHICS_PRESET))
		render_scale = clampf(float(config.get_value(GRAPHICS_SECTION, "render_scale", DEFAULT_RENDER_SCALE)), 0.5, 1.0)
		fsr_enabled = bool(config.get_value(GRAPHICS_SECTION, "fsr_enabled", DEFAULT_FSR_ENABLED))
		shadow_quality = clampi(int(config.get_value(GRAPHICS_SECTION, "shadow_quality", DEFAULT_SHADOW_QUALITY)), 0, 3)
		var saved_filter := int(config.get_value(GRAPHICS_SECTION, "shadow_filter_quality", SHADOW_FILTER_BY_QUALITY[shadow_quality]))
		shadow_filter_quality = _clamp_shadow_filter(saved_filter)
		ssao_enabled = bool(config.get_value(GRAPHICS_SECTION, "ssao_enabled", DEFAULT_SSAO))
		ssil_enabled = bool(config.get_value(GRAPHICS_SECTION, "ssil_enabled", DEFAULT_SSIL))
		glow_enabled = bool(config.get_value(GRAPHICS_SECTION, "glow_enabled", DEFAULT_GLOW))
		secondary_shadows_enabled = bool(config.get_value(GRAPHICS_SECTION, "secondary_shadows", DEFAULT_SECONDARY_SHADOWS))
		anti_aliasing = clampi(int(config.get_value(GRAPHICS_SECTION, "anti_aliasing", DEFAULT_AA)), 0, AntiAliasing.TAA_FXAA)
		max_fps = int(config.get_value(GRAPHICS_SECTION, "max_fps", DEFAULT_MAX_FPS))
		show_fps = bool(config.get_value(GRAPHICS_SECTION, "show_fps", DEFAULT_SHOW_FPS))
		window_mode = clampi(int(config.get_value(GRAPHICS_SECTION, "window_mode", DEFAULT_WINDOW_MODE)), WindowMode.WINDOWED, WindowMode.FULLSCREEN)
		vsync_enabled = bool(config.get_value(GRAPHICS_SECTION, "vsync_enabled", DEFAULT_VSYNC_ENABLED))
	else:
		taunt_key = DEFAULT_KEY
		taunt_hands = DEFAULT_HANDS
		master_volume = DEFAULT_MASTER_VOLUME
		sfx_volume = DEFAULT_SFX_VOLUME
		music_volume = DEFAULT_MUSIC_VOLUME
		mouse_sensitivity = DEFAULT_MOUSE_SENSITIVITY
		graphics_preset = DEFAULT_GRAPHICS_PRESET
		render_scale = DEFAULT_RENDER_SCALE
		fsr_enabled = DEFAULT_FSR_ENABLED
		shadow_quality = DEFAULT_SHADOW_QUALITY
		shadow_filter_quality = SHADOW_FILTER_BY_QUALITY[shadow_quality] as RenderingServer.ShadowQuality
		ssao_enabled = DEFAULT_SSAO
		ssil_enabled = DEFAULT_SSIL
		glow_enabled = DEFAULT_GLOW
		secondary_shadows_enabled = DEFAULT_SECONDARY_SHADOWS
		anti_aliasing = DEFAULT_AA
		max_fps = DEFAULT_MAX_FPS
		show_fps = DEFAULT_SHOW_FPS
		window_mode = DEFAULT_WINDOW_MODE
		vsync_enabled = DEFAULT_VSYNC_ENABLED


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value(PLAYER_SECTION, "avatar", player_avatar)
	config.set_value(CONTROLS_SECTION, "taunt_key", taunt_key)
	config.set_value(CONTROLS_SECTION, "taunt_hands", taunt_hands)
	config.set_value(AUDIO_SECTION, "master_volume", master_volume)
	config.set_value(AUDIO_SECTION, "sfx_volume", sfx_volume)
	config.set_value(AUDIO_SECTION, "music_volume", music_volume)
	config.set_value(CONTROLS_SECTION, "mouse_sensitivity", mouse_sensitivity)

	config.set_value(GRAPHICS_SECTION, "preset", graphics_preset)
	config.set_value(GRAPHICS_SECTION, "render_scale", render_scale)
	config.set_value(GRAPHICS_SECTION, "fsr_enabled", fsr_enabled)
	config.set_value(GRAPHICS_SECTION, "shadow_quality", shadow_quality)
	config.set_value(GRAPHICS_SECTION, "shadow_filter_quality", shadow_filter_quality)
	config.set_value(GRAPHICS_SECTION, "ssao_enabled", ssao_enabled)
	config.set_value(GRAPHICS_SECTION, "ssil_enabled", ssil_enabled)
	config.set_value(GRAPHICS_SECTION, "glow_enabled", glow_enabled)
	config.set_value(GRAPHICS_SECTION, "secondary_shadows", secondary_shadows_enabled)
	config.set_value(GRAPHICS_SECTION, "anti_aliasing", anti_aliasing)
	config.set_value(GRAPHICS_SECTION, "max_fps", max_fps)
	config.set_value(GRAPHICS_SECTION, "show_fps", show_fps)
	config.set_value(GRAPHICS_SECTION, "window_mode", window_mode)
	config.set_value(GRAPHICS_SECTION, "vsync_enabled", vsync_enabled)
	config.save(SETTINGS_FILE_PATH)


static func normalize_avatar(avatar: int) -> int:
	return PlayerAvatarCatalog.normalize(avatar)


func select_player_avatar(avatar: int) -> void:
	if avatar == player_avatar or avatar != normalize_avatar(avatar):
		return
	player_avatar = avatar
	save_settings()
	player_avatar_changed.emit(player_avatar)
	settings_changed.emit()


func set_taunt_key(new_key: int) -> void:
	if new_key == KEY_NONE:
		return
	taunt_key = new_key
	apply_input_mapping()
	save_settings()
	settings_changed.emit()


func set_taunt_hands(new_hands: int) -> void:
	if new_hands < 1 or new_hands > 4:
		return
	taunt_hands = new_hands
	save_settings()
	settings_changed.emit()


func set_master_volume(new_vol: float) -> void:
	master_volume = clampf(new_vol, 0.0, 1.0)
	apply_audio_settings()
	save_settings()
	settings_changed.emit()


func set_sfx_volume(new_vol: float) -> void:
	sfx_volume = clampf(new_vol, 0.0, 1.0)
	apply_audio_settings()
	save_settings()
	settings_changed.emit()


func set_music_volume(new_vol: float) -> void:
	music_volume = clampf(new_vol, 0.0, 1.0)
	apply_audio_settings()
	save_settings()
	settings_changed.emit()


func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clampf(value, MIN_MOUSE_SENSITIVITY, MAX_MOUSE_SENSITIVITY)
	save_settings()
	settings_changed.emit()


func set_window_mode(mode: int) -> void:
	window_mode = clampi(mode, WindowMode.WINDOWED, WindowMode.FULLSCREEN)
	apply_display_settings()
	save_settings()
	settings_changed.emit()


func set_vsync_enabled(enabled: bool) -> void:
	vsync_enabled = enabled
	apply_display_settings()
	save_settings()
	settings_changed.emit()


# --- Graphics Configuration API ---

func apply_preset(preset_idx: int) -> void:
	graphics_preset = preset_idx
	match preset_idx:
		GraphicsPreset.LOW:
			render_scale = 0.75
			fsr_enabled = true
			shadow_quality = ShadowQuality.LOW
			shadow_filter_quality = SHADOW_FILTER_BY_QUALITY[shadow_quality] as RenderingServer.ShadowQuality
			ssao_enabled = false
			ssil_enabled = false
			glow_enabled = false
			secondary_shadows_enabled = false
			anti_aliasing = AntiAliasing.FXAA
		GraphicsPreset.MEDIUM:
			render_scale = 0.85
			fsr_enabled = true
			shadow_quality = ShadowQuality.MEDIUM
			shadow_filter_quality = SHADOW_FILTER_BY_QUALITY[shadow_quality] as RenderingServer.ShadowQuality
			ssao_enabled = true
			ssil_enabled = false
			glow_enabled = true
			secondary_shadows_enabled = false
			anti_aliasing = AntiAliasing.FXAA
		GraphicsPreset.HIGH:
			render_scale = 1.0
			fsr_enabled = false
			shadow_quality = ShadowQuality.HIGH
			shadow_filter_quality = SHADOW_FILTER_BY_QUALITY[shadow_quality] as RenderingServer.ShadowQuality
			ssao_enabled = true
			ssil_enabled = true
			glow_enabled = true
			secondary_shadows_enabled = true
			anti_aliasing = AntiAliasing.TAA_FXAA
		GraphicsPreset.CUSTOM:
			pass
	apply_graphics_settings()
	save_settings()
	settings_changed.emit()


func set_render_scale(scale_val: float, use_fsr: bool = false) -> void:
	render_scale = clampf(scale_val, 0.5, 1.0)
	fsr_enabled = (use_fsr and render_scale < 0.999) if use_fsr else (render_scale < 0.999)
	_check_custom_preset()
	apply_graphics_settings()
	save_settings()
	settings_changed.emit()


func set_shadow_quality(quality: int) -> void:
	shadow_quality = clampi(quality, 0, 3)
	_check_custom_preset()
	apply_graphics_settings()
	save_settings()
	settings_changed.emit()


func set_shadow_filter_quality(quality: int) -> void:
	shadow_filter_quality = _clamp_shadow_filter(quality)
	_check_custom_preset()
	apply_graphics_settings()
	save_settings()
	settings_changed.emit()


func _clamp_shadow_filter(quality: int) -> RenderingServer.ShadowQuality:
	return clampi(quality, RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_ULTRA) as RenderingServer.ShadowQuality


func set_ssao_enabled(enabled: bool) -> void:
	ssao_enabled = enabled
	_check_custom_preset()
	apply_graphics_settings()
	save_settings()
	settings_changed.emit()


func set_ssil_enabled(enabled: bool) -> void:
	ssil_enabled = enabled
	_check_custom_preset()
	apply_graphics_settings()
	save_settings()
	settings_changed.emit()


func set_glow_enabled(enabled: bool) -> void:
	glow_enabled = enabled
	_check_custom_preset()
	apply_graphics_settings()
	save_settings()
	settings_changed.emit()


func set_secondary_shadows_enabled(enabled: bool) -> void:
	secondary_shadows_enabled = enabled
	_check_custom_preset()
	apply_graphics_settings()
	save_settings()
	settings_changed.emit()


func set_anti_aliasing(aa_mode: int) -> void:
	anti_aliasing = clampi(aa_mode, 0, 3)
	_check_custom_preset()
	apply_graphics_settings()
	save_settings()
	settings_changed.emit()


func set_max_fps(fps: int) -> void:
	max_fps = fps
	apply_graphics_settings()
	save_settings()
	settings_changed.emit()


func set_show_fps(enabled: bool) -> void:
	show_fps = enabled
	if _fps_canvas_layer != null:
		_fps_canvas_layer.visible = show_fps
	save_settings()
	settings_changed.emit()


func _check_custom_preset() -> void:
	if shadow_filter_quality != SHADOW_FILTER_BY_QUALITY[shadow_quality]:
		graphics_preset = GraphicsPreset.CUSTOM
		return
	# Check if current combination matches any preset exactly
	if is_equal_approx(render_scale, 0.75) and fsr_enabled and shadow_quality == ShadowQuality.LOW and not ssao_enabled and not ssil_enabled and not glow_enabled and not secondary_shadows_enabled and anti_aliasing == AntiAliasing.FXAA:
		graphics_preset = GraphicsPreset.LOW
	elif is_equal_approx(render_scale, 0.85) and fsr_enabled and shadow_quality == ShadowQuality.MEDIUM and ssao_enabled and not ssil_enabled and glow_enabled and not secondary_shadows_enabled and anti_aliasing == AntiAliasing.FXAA:
		graphics_preset = GraphicsPreset.MEDIUM
	elif is_equal_approx(render_scale, 1.0) and not fsr_enabled and shadow_quality == ShadowQuality.HIGH and ssao_enabled and ssil_enabled and glow_enabled and secondary_shadows_enabled and (anti_aliasing == AntiAliasing.TAA_FXAA or anti_aliasing == AntiAliasing.MSAA_2X_FXAA or anti_aliasing == AntiAliasing.TAA):
		graphics_preset = GraphicsPreset.HIGH
	else:
		graphics_preset = GraphicsPreset.CUSTOM


func apply_graphics_settings() -> void:
	var vp := get_viewport()
	if vp != null:
		if fsr_enabled and render_scale < 0.999:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			vp.scaling_3d_scale = render_scale
			vp.fsr_sharpness = 0.5
		else:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = 1.0

		match anti_aliasing:
			AntiAliasing.DISABLED:
				vp.use_taa = false
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			AntiAliasing.FXAA:
				vp.use_taa = false
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			AntiAliasing.MSAA_2X:
				vp.use_taa = false
				vp.msaa_3d = Viewport.MSAA_2X
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			AntiAliasing.MSAA_2X_FXAA:
				vp.use_taa = false
				vp.msaa_3d = Viewport.MSAA_2X
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			AntiAliasing.TAA:
				vp.use_taa = true
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			AntiAliasing.TAA_FXAA:
				vp.use_taa = true
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA

	var filter_quality := RenderingServer.SHADOW_QUALITY_HARD if shadow_quality == ShadowQuality.OFF else shadow_filter_quality
	RenderingServer.directional_soft_shadow_filter_set_quality(filter_quality)
	RenderingServer.positional_soft_shadow_filter_set_quality(filter_quality)

	if shadow_quality >= ShadowQuality.HIGH or graphics_preset == GraphicsPreset.HIGH:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH, false, 0.5, 4, 50.0, 300.0)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_HIGH, false, 0.5, 4, 50.0, 300.0)
	elif shadow_quality >= ShadowQuality.MEDIUM:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, false, 0.5, 3, 50.0, 300.0)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, false, 0.5, 3, 50.0, 300.0)
	else:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)

	Engine.max_fps = max_fps
	apply_display_settings()
	if _fps_canvas_layer != null:
		_fps_canvas_layer.visible = show_fps
	graphics_settings_changed.emit()


func apply_display_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	match window_mode:
		WindowMode.FULLSCREEN:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		WindowMode.BORDERLESS:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		_:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	)


func reset_to_defaults() -> void:
	var avatar_changed := player_avatar != Avatar.COOL_GUY
	player_avatar = Avatar.COOL_GUY
	taunt_key = DEFAULT_KEY
	taunt_hands = DEFAULT_HANDS
	master_volume = DEFAULT_MASTER_VOLUME
	sfx_volume = DEFAULT_SFX_VOLUME
	music_volume = DEFAULT_MUSIC_VOLUME
	mouse_sensitivity = DEFAULT_MOUSE_SENSITIVITY
	graphics_preset = DEFAULT_GRAPHICS_PRESET
	render_scale = DEFAULT_RENDER_SCALE
	fsr_enabled = DEFAULT_FSR_ENABLED
	shadow_quality = DEFAULT_SHADOW_QUALITY
	shadow_filter_quality = SHADOW_FILTER_BY_QUALITY[shadow_quality] as RenderingServer.ShadowQuality
	ssao_enabled = DEFAULT_SSAO
	ssil_enabled = DEFAULT_SSIL
	glow_enabled = DEFAULT_GLOW
	secondary_shadows_enabled = DEFAULT_SECONDARY_SHADOWS
	anti_aliasing = DEFAULT_AA
	max_fps = DEFAULT_MAX_FPS
	show_fps = DEFAULT_SHOW_FPS
	window_mode = DEFAULT_WINDOW_MODE
	vsync_enabled = DEFAULT_VSYNC_ENABLED

	apply_input_mapping()
	apply_audio_settings()
	apply_graphics_settings()
	save_settings()
	if avatar_changed:
		player_avatar_changed.emit(player_avatar)
	settings_changed.emit()


func get_taunt_key_name() -> String:
	var name_str := OS.get_keycode_string(taunt_key)
	if name_str.is_empty():
		return "Key %d" % taunt_key
	return name_str


func get_taunt_hand_enum() -> int:
	# Matches TestPlayer.TauntHand enum: RIGHT = 0, LEFT = 1, BOTH = 2
	if taunt_hands == 1:
		return 0 # TauntHand.RIGHT
	return 2 # TauntHand.BOTH


func apply_input_mapping() -> void:
	if not InputMap.has_action("taunt"):
		InputMap.add_action("taunt")
	else:
		for event in InputMap.action_get_events("taunt"):
			if event is InputEventKey:
				InputMap.action_erase_event("taunt", event)

	var key_event := InputEventKey.new()
	key_event.device = -1
	key_event.physical_keycode = taunt_key as Key
	key_event.keycode = taunt_key as Key
	InputMap.action_add_event("taunt", key_event)


func apply_audio_settings() -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		if master_volume <= 0.001:
			AudioServer.set_bus_mute(master_idx, true)
		else:
			AudioServer.set_bus_mute(master_idx, false)
			AudioServer.set_bus_volume_db(master_idx, linear_to_db(master_volume))

	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		if sfx_volume <= 0.001:
			AudioServer.set_bus_mute(sfx_idx, true)
		else:
			AudioServer.set_bus_mute(sfx_idx, false)
			AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(sfx_volume))

	var music_idx := AudioServer.get_bus_index("Music")
	if music_idx >= 0:
		if music_volume <= 0.001:
			AudioServer.set_bus_mute(music_idx, true)
		else:
			AudioServer.set_bus_mute(music_idx, false)
			AudioServer.set_bus_volume_db(music_idx, linear_to_db(music_volume))
