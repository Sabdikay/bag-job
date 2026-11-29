class_name MP5Weapon
extends SMGWeapon

const SELECTOR_AUTOMATIC := -0.36

var _cycle: Tween
var _charge: Tween
@onready var _bolt: Node3D = $Recoil/MP5/Model/Bolt
@onready var _trigger: Node3D = $Recoil/MP5/Model/Trigger
@onready var _charging_handle: Node3D = $Recoil/MP5/Model/ChargingHandle
@onready var _selector: Node3D = $Recoil/MP5/Model/Selector
@onready var _bolt_rest := _bolt.position
@onready var _charging_handle_rest := _charging_handle.position


func toggle_automatic() -> bool:
	var enabled := super.toggle_automatic()
	_update_selector()
	return enabled


func restore_travel_state(state: TravelState) -> void:
	super.restore_travel_state(state)
	_update_selector()


func deactivate() -> void:
	super.deactivate()
	if _cycle != null:
		_cycle.kill()
	if _charge != null:
		_charge.kill()
	_bolt.position = _bolt_rest
	_trigger.rotation.x = 0.0
	_charging_handle.position = _charging_handle_rest
	_update_selector()


func _show_muzzle_flash() -> void:
	super._show_muzzle_flash()
	if _cycle != null:
		_cycle.kill()
	_bolt.position = _bolt_rest + Vector3.BACK * 0.012
	_trigger.rotation.x = -0.14
	_cycle = create_tween().set_parallel(true)
	_cycle.tween_property(_bolt, "position", _bolt_rest, 0.040)
	_cycle.tween_property(_trigger, "rotation:x", 0.0, 0.050)


func _finish_reload() -> void:
	if ammo == 0:
		if _charge != null:
			_charge.kill()
		_charge = create_tween().set_trans(Tween.TRANS_SINE)
		_charge.tween_property(_charging_handle, "position:z", _charging_handle_rest.z + 0.024, 0.055)
		_charge.tween_property(_charging_handle, "position:z", _charging_handle_rest.z, 0.070)
	super._finish_reload()


func _update_selector() -> void:
	_selector.rotation.x = SELECTOR_AUTOMATIC if automatic else 0.0
