class_name RevolverWeapon
extends PistolWeapon

@onready var revolver: CartoonRevolver = $Recoil/CartoonRevolver

var _right_wrist_offset: Transform3D
var _left_wrist_offset: Transform3D


func _ready() -> void:
	super._ready()
	_right_wrist_offset = revolver.hand_pose(false).affine_inverse() * right_hand_grip.global_transform
	_left_wrist_offset = revolver.hand_pose(true).affine_inverse() * left_hand_grip.global_transform
	revolver.fired.connect(_on_revolver_shot)
	revolver.dry_fired.connect(_play_cocking)
	revolver.cocked.connect(_play_cocking)
	revolver.ammo_changed.connect(ammo_changed.emit)
	revolver.reload_sound.connect(_on_reload_sound)


func activate(actor: CharacterBody3D) -> void:
	super.activate(actor)
	revolver.restore_load(CartoonRevolver.FULL_CYLINDER, 0)


func deactivate() -> void:
	super.deactivate()
	revolver.restore_load(CartoonRevolver.FULL_CYLINDER, 0)


func capture_travel_state() -> TravelState:
	var state := TravelState.new(kind, revolver.ammo, false)
	state.chamber_mask = revolver.live_mask
	state.cylinder_index = revolver.chamber
	return state


func restore_travel_state(state: TravelState) -> void:
	revolver.restore_load(state.chamber_mask, state.cylinder_index)


func is_firing_or_reloading() -> bool:
	return revolver.is_busy()


func pull_trigger() -> void:
	if multiplayer.is_server() and is_active():
		revolver.fire()


func release_trigger() -> void:
	pass


func cancel_trigger() -> void:
	revolver.cancel_action()


func reload() -> void:
	if multiplayer.is_server() and is_active():
		revolver.reload()


func toggle_fire_mode() -> String:
	return "Hammer cocking" if multiplayer.is_server() and is_active() and revolver.cock() else ""


func sync_hand_grips() -> void:
	right_hand_grip.global_transform = revolver.hand_pose(false) * _right_wrist_offset


func get_reload_hand_weight() -> float:
	return revolver.reload_hand_weight()


func get_reload_hand_target() -> Transform3D:
	return revolver.hand_pose(true) * _left_wrist_offset


func _on_revolver_shot(muzzle: Transform3D) -> void:
	if is_active() and multiplayer.is_server():
		_fire_from_view(muzzle)


func _on_reload_sound(seated: bool) -> void:
	if seated:
		loading_audio.play()
	else:
		_play_cocking()
