extends Node

signal settings_changed()

const SETTINGS_FILE_PATH := "user://game_settings.cfg"
const CONTROLS_SECTION := "controls"
const AUDIO_SECTION := "audio"

# Default values
const DEFAULT_KEY: int = KEY_F
const DEFAULT_HANDS: int = 2
const DEFAULT_MASTER_VOLUME: float = 1.0
const DEFAULT_SFX_VOLUME: float = 1.0

# Current settings
var taunt_key: int = DEFAULT_KEY
var taunt_hands: int = DEFAULT_HANDS # 1 = 1 hand (Right), 2 = 2 hands (Both)
var master_volume: float = DEFAULT_MASTER_VOLUME # 0.0 .. 1.0
var sfx_volume: float = DEFAULT_SFX_VOLUME # 0.0 .. 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply_input_mapping()
	apply_audio_settings()


func load_settings() -> void:
	var config := ConfigFile.new()
	var err := config.load(SETTINGS_FILE_PATH)
	if err == OK:
		taunt_key = int(config.get_value(CONTROLS_SECTION, "taunt_key", DEFAULT_KEY))
		taunt_hands = int(config.get_value(CONTROLS_SECTION, "taunt_hands", DEFAULT_HANDS))
		if taunt_hands != 1 and taunt_hands != 2:
			taunt_hands = DEFAULT_HANDS
		master_volume = clampf(float(config.get_value(AUDIO_SECTION, "master_volume", DEFAULT_MASTER_VOLUME)), 0.0, 1.0)
		sfx_volume = clampf(float(config.get_value(AUDIO_SECTION, "sfx_volume", DEFAULT_SFX_VOLUME)), 0.0, 1.0)
	else:
		taunt_key = DEFAULT_KEY
		taunt_hands = DEFAULT_HANDS
		master_volume = DEFAULT_MASTER_VOLUME
		sfx_volume = DEFAULT_SFX_VOLUME


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value(CONTROLS_SECTION, "taunt_key", taunt_key)
	config.set_value(CONTROLS_SECTION, "taunt_hands", taunt_hands)
	config.set_value(AUDIO_SECTION, "master_volume", master_volume)
	config.set_value(AUDIO_SECTION, "sfx_volume", sfx_volume)
	config.save(SETTINGS_FILE_PATH)


func set_taunt_key(new_key: int) -> void:
	if new_key == KEY_NONE:
		return
	taunt_key = new_key
	apply_input_mapping()
	save_settings()
	settings_changed.emit()


func set_taunt_hands(new_hands: int) -> void:
	if new_hands != 1 and new_hands != 2:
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


func reset_to_defaults() -> void:
	taunt_key = DEFAULT_KEY
	taunt_hands = DEFAULT_HANDS
	master_volume = DEFAULT_MASTER_VOLUME
	sfx_volume = DEFAULT_SFX_VOLUME
	apply_input_mapping()
	apply_audio_settings()
	save_settings()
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
