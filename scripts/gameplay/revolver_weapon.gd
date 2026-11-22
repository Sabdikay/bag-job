class_name RevolverWeapon
extends PistolWeapon

const TORSO_DAMAGE := 35.0
const AIM_KICK := Vector2(-0.42, 3.2) * (PI / 180.0)
const AIM_KICK_LIMIT := Vector2(-2.2, 12.0) * (PI / 180.0)
const AIM_HOLD_TIME := 0.24
const AIM_RECOVERY := deg_to_rad(4.8)

@onready var revolver: CartoonRevolver = $Recoil/CartoonRevolver
@onready var cylinder_audio: AudioStreamPlayer3D = $CylinderAudio
@onready var dry_fire_audio: AudioStreamPlayer3D = $DryFireAudio
@onready var muzzle_smoke: CPUParticles3D = $MuzzleSmoke

var _aim_hold: float = 0.0


func _ready() -> void:
	super._ready()
	revolver.fired.connect(_on_revolver_shot)
	revolver.dry_fired.connect(func() -> void: dry_fire_audio.play())
	revolver.cocked.connect(_play_cocking)
	revolver.ammo_changed.connect(ammo_changed.emit)
	revolver.reload_started.connect(func() -> void: loading_audio.play())
	revolver.cylinder_spun.connect(func() -> void: cylinder_audio.play())
	muzzle_smoke.finished.connect(muzzle_smoke.hide)


func activate(actor: CharacterBody3D) -> void:
	super.activate(actor)
	revolver.restore_load(CartoonRevolver.FULL_CYLINDER, 0)


func deactivate() -> void:
	super.deactivate()
	_aim_hold = 0.0
	cylinder_audio.stop()
	dry_fire_audio.stop()
	revolver.restore_load(CartoonRevolver.FULL_CYLINDER, 0)


func clear_round_effects() -> void:
	super.clear_round_effects()
	muzzle_smoke.emitting = false
	muzzle_smoke.hide()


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
	loading_audio.stop()
	cocking_audio.stop()
	cylinder_audio.stop()
	dry_fire_audio.stop()


func reload() -> void:
	if multiplayer.is_server() and is_active():
		revolver.reload()


func toggle_fire_mode() -> String:
	return "Hammer cocking" if multiplayer.is_server() and is_active() and revolver.cock() else ""


func get_right_hand_target() -> Transform3D:
	return (revolver.global_transform * revolver.wrist_in_model(false)).orthonormalized()


func get_reload_hand_weight() -> float:
	return revolver.reload_hand_weight()


func get_reload_hand_target() -> Transform3D:
	return (revolver.global_transform * revolver.wrist_in_model(true)).orthonormalized()


func _damage_for_hitbox(hitbox: DamageHitbox) -> float:
	if hitbox.body_part in ["upper_torso", "lower_torso"]:
		return TORSO_DAMAGE
	return super._damage_for_hitbox(hitbox)


func _physics_process(delta: float) -> void:
	var recovery_time := maxf(0.0, delta - _aim_hold)
	_aim_hold = maxf(0.0, _aim_hold - delta)
	motion.aim_recoil = motion.aim_recoil.move_toward(Vector2.ZERO, AIM_RECOVERY * recovery_time)


func _on_revolver_shot(muzzle: Transform3D) -> void:
	if is_active() and multiplayer.is_server():
		muzzle_smoke.global_transform = muzzle.orthonormalized()
		muzzle_smoke.show()
		muzzle_smoke.restart()
		muzzle_smoke.emitting = true
		_fire_from_view(muzzle)
		# Apply the climb after this shot so the first round follows the settled sights.
		motion.aim_recoil = (motion.aim_recoil + AIM_KICK).clamp(
			Vector2(AIM_KICK_LIMIT.x, 0.0), Vector2(0.0, AIM_KICK_LIMIT.y))
		_aim_hold = AIM_HOLD_TIME
