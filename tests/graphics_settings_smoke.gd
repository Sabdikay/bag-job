extends SceneTree
## Smoke test for graphics settings, presets, FSR, and UI synchronization.

var _failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	print("Starting graphics settings smoke test...")

	# 1. Instantiate GameSettings
	var settings_script: GDScript = load("res://scripts/game_settings.gd")
	var settings: Node = settings_script.new()
	root.add_child(settings)
	await process_frame
	await process_frame

	_check(settings.has_signal("graphics_settings_changed"), "GameSettings has graphics_settings_changed signal")
	_check(settings.get("graphics_preset") != null, "GameSettings has graphics_preset property")
	_check(settings.get("render_scale") != null, "GameSettings has render_scale property")
	_check(settings.get("shadow_quality") != null, "GameSettings has shadow_quality property")

	# 2. Test Presets
	# Test LOW preset
	settings.apply_preset(0) # LOW
	_check(settings.graphics_preset == 0, "LOW preset set")
	_check(is_equal_approx(settings.render_scale, 0.75), "LOW render scale is 0.75")
	_check(settings.fsr_enabled == true, "LOW FSR enabled")
	_check(settings.shadow_quality == 1, "LOW shadow quality is 1 (LOW)")
	_check(settings.shadow_filter_quality == RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, "LOW uses its preset shadow filter")
	_check(settings.ssao_enabled == false, "LOW SSAO disabled")
	_check(settings.ssil_enabled == false, "LOW SSIL disabled")
	_check(settings.secondary_shadows_enabled == false, "LOW secondary shadows disabled")

	# Test HIGH preset
	settings.apply_preset(2) # HIGH
	_check(settings.graphics_preset == 2, "HIGH preset set")
	_check(is_equal_approx(settings.render_scale, 1.0), "HIGH render scale is 1.0")
	_check(settings.shadow_quality == 3, "HIGH shadow quality is 3 (HIGH)")
	_check(settings.shadow_filter_quality == RenderingServer.SHADOW_QUALITY_SOFT_HIGH, "HIGH uses its preset shadow filter")
	_check(settings.ssao_enabled == true, "HIGH SSAO enabled")
	_check(settings.ssil_enabled == true, "HIGH SSIL enabled")
	_check(settings.secondary_shadows_enabled == true, "HIGH secondary shadows enabled")
	_check(settings.anti_aliasing == 5, "HIGH anti-aliasing is TAA_FXAA")

	# Test set_render_scale with 2 arguments (from UI dropdown) and 1 argument
	settings.set_render_scale(0.85, true)
	_check(is_equal_approx(settings.render_scale, 0.85), "set_render_scale with 2 args")
	_check(settings.fsr_enabled == true, "fsr enabled when scale < 1.0")
	settings.set_render_scale(1.0)
	_check(is_equal_approx(settings.render_scale, 1.0), "set_render_scale with 1 arg")
	_check(settings.fsr_enabled == false, "fsr disabled when scale is 1.0")

	# Test MEDIUM preset
	settings.apply_preset(1) # MEDIUM
	_check(settings.graphics_preset == 1, "MEDIUM preset set")
	_check(is_equal_approx(settings.render_scale, 0.85), "MEDIUM render scale is 0.85")
	_check(settings.fsr_enabled == true, "MEDIUM FSR enabled")
	_check(settings.shadow_quality == 2, "MEDIUM shadow quality is 2 (MEDIUM)")
	_check(settings.shadow_filter_quality == RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, "MEDIUM uses its preset shadow filter")
	_check(settings.ssao_enabled == true, "MEDIUM SSAO enabled")
	_check(settings.ssil_enabled == false, "MEDIUM SSIL disabled")
	_check(settings.secondary_shadows_enabled == false, "MEDIUM secondary shadows disabled")

	# Test custom alteration flips to CUSTOM preset (3)
	settings.set_ssil_enabled(true)
	_check(settings.graphics_preset == 3, "Altering SSIL flips preset to CUSTOM")

	# 3. Test FPS overlay toggle
	settings.set_show_fps(true)
	_check(settings.show_fps == true, "Show FPS flag is true")
	var fps_overlay: CanvasLayer = settings.get_node_or_null("FPSOverlay")
	_check(fps_overlay != null and fps_overlay.visible, "FPS overlay CanvasLayer is visible")

	settings.set_show_fps(false)
	_check(not fps_overlay.visible, "FPS overlay CanvasLayer hidden when disabled")

	# 4. Test SettingsMenu UI loading and structure
	var menu_scene: PackedScene = load("res://scenes/ui/settings_menu.tscn")
	_check(menu_scene != null, "SettingsMenu scene loads successfully")
	var menu: CanvasLayer = menu_scene.instantiate()
	root.add_child(menu)
	await process_frame

	var tab_container: TabContainer = menu.get_node_or_null("%TabContainer")
	_check(tab_container != null, "TabContainer exists in SettingsMenu")
	_check(tab_container.get_tab_count() == 3, "Settings offers Game, Graphics, and Character tabs")

	var preset_option: OptionButton = menu.get_node_or_null("%PresetOption")
	var scale_option: OptionButton = menu.get_node_or_null("%ScaleOption")
	var shadows_option: OptionButton = menu.get_node_or_null("%ShadowsOption")
	var shadow_filter_option: OptionButton = menu.get_node_or_null("%ShadowFilterOption")
	var aa_option: OptionButton = menu.get_node_or_null("%AntiAliasingOption")
	var ssao_check: CheckBox = menu.get_node_or_null("%SsaoCheck")
	var ssil_check: CheckBox = menu.get_node_or_null("%SsilCheck")
	var secondary_shadows_check: CheckBox = menu.get_node_or_null("%SecondaryShadowsCheck")

	_check(preset_option != null and preset_option.item_count == 4, "PresetOption populated")
	_check(scale_option != null and scale_option.item_count == 5, "ScaleOption populated")
	_check(shadows_option != null and shadows_option.item_count == 4, "ShadowsOption populated")
	_check(aa_option != null and aa_option.item_count == 6, "AntiAliasingOption populated")
	_check(ssao_check != null, "SsaoCheck exists")
	_check(ssil_check != null, "SsilCheck exists")
	_check(secondary_shadows_check != null, "SecondaryShadowsCheck exists")

	var menu_settings := root.get_node("GameSettings")
	if scale_option != null:
		for percent: int in [85, 75, 60, 50, 100]:
			var index := scale_option.get_item_index(percent)
			scale_option.select(index)
			scale_option.item_selected.emit(index)
			_check(is_equal_approx(menu_settings.render_scale, percent / 100.0), "Menu applies %d%% render scale" % percent)
			_check(menu_settings.fsr_enabled == (percent < 100), "Menu applies the expected FSR state at %d%%" % percent)

	_check(shadow_filter_option != null and shadow_filter_option.item_count == 6, "Shadow filter options are populated")
	if shadow_filter_option != null:
		_check_shadow_filter(menu_settings, shadow_filter_option)

	if secondary_shadows_check != null:
		menu_settings.apply_preset(2) # HIGH
		var lighting := preload("res://lighting/game_lighting.tscn").instantiate()
		root.add_child(lighting)
		var fill := lighting.get_node("Fill") as DirectionalLight3D
		var rim := lighting.get_node("Rim") as DirectionalLight3D
		for enabled: bool in [false, true]:
			secondary_shadows_check.button_pressed = enabled
			_check(menu_settings.secondary_shadows_enabled == enabled, "Menu sets secondary shadows to %s" % enabled)
			_check(fill.visible == enabled and rim.visible == enabled, "Game lighting applies Fill/Rim state %s" % enabled)
			_check(menu_settings.graphics_preset == (2 if enabled else 3), "Menu updates the graphics preset after changing secondary shadows")
			var config := ConfigFile.new()
			_check(config.load("user://game_settings.cfg") == OK
				and config.get_value("graphics", "secondary_shadows") == enabled, "Secondary shadows state is saved")
		lighting.queue_free()

	# Clean up
	menu.queue_free()
	settings.queue_free()
	await process_frame
	await process_frame

	if _failures.is_empty():
		print("Graphics settings smoke test PASSED!")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		print("Graphics settings smoke test FAILED with %d errors" % _failures.size())
		quit(1)


func _check_shadow_filter(settings: Node, option: OptionButton) -> void:
	settings.apply_preset(1) # MEDIUM
	_check(option.get_selected_id() == RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, "Menu reflects the preset shadow filter")
	var ultra := RenderingServer.SHADOW_QUALITY_SOFT_ULTRA
	var ultra_index := option.get_item_index(ultra)
	option.select(ultra_index)
	option.item_selected.emit(ultra_index)
	_check(settings.shadow_filter_quality == ultra, "Menu applies Ultra shadow filtering")
	_check(settings.shadow_quality == 2 and settings.graphics_preset == 3, "Filtering changes independently of shadow quality")

	settings.set_shadow_quality(0)
	_check(option.disabled, "Shadow smoothing control is disabled when shadows are off")
	settings.load_settings()
	_check(settings.shadow_filter_quality == ultra, "The shadow filter survives saving and reloading")
	settings.set_shadow_quality(2)
	_check(not option.disabled and option.get_selected_id() == ultra, "Turning shadows back on restores the chosen filter")

	settings.apply_preset(1) # MEDIUM
	var config := ConfigFile.new()
	_check(config.load("user://game_settings.cfg") == OK, "Profile loads for legacy shadow filter check")
	config.erase_section_key("graphics", "shadow_filter_quality")
	_check(config.save("user://game_settings.cfg") == OK, "Legacy profile fixture is saved")
	settings.load_settings()
	_check(settings.shadow_filter_quality == RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, "Legacy profile inherits the filter for its shadow quality")

	# 5. Test Music volume, mouse sensitivity, window mode and VSync persistence & UI sync
	var music_slider: HSlider = root.find_child("MusicSlider", true, false) as HSlider
	var sens_slider: HSlider = root.find_child("SensSlider", true, false) as HSlider
	var window_mode_option: OptionButton = root.find_child("WindowModeOption", true, false) as OptionButton
	var vsync_check: CheckBox = root.find_child("VsyncCheck", true, false) as CheckBox
	_check(music_slider != null and sens_slider != null and window_mode_option != null and vsync_check != null,
		"Music, sensitivity, window mode and VSync controls exist in SettingsMenu")
	settings.set_music_volume(0.35)
	settings.set_mouse_sensitivity(0.004)
	settings.set_window_mode(settings.WindowMode.BORDERLESS)
	settings.set_vsync_enabled(false)
	settings.load_settings()
	_check(is_equal_approx(settings.music_volume, 0.35), "Music volume survives saving and reloading")
	_check(is_equal_approx(settings.mouse_sensitivity, 0.004), "Mouse sensitivity survives saving and reloading")
	_check(settings.window_mode == settings.WindowMode.BORDERLESS, "Window mode survives saving and reloading")
	_check(settings.vsync_enabled == false, "VSync toggle survives saving and reloading")
	settings.reset_to_defaults()
	_check(is_equal_approx(settings.music_volume, 1.0) and is_equal_approx(settings.mouse_sensitivity, 0.002)
		and settings.window_mode == settings.WindowMode.WINDOWED and settings.vsync_enabled == true,
		"Reset restores Music, sensitivity, window mode and VSync defaults")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
