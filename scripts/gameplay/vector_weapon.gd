class_name VectorWeapon
extends SMGWeapon

var pickup: PistolPickup
var _cycle: Tween
@onready var _bolt: Node3D = $Recoil/Vector/Model/Bolt
@onready var _trigger: Node3D = $Recoil/Vector/Model/Trigger
@onready var _bolt_rest := _bolt.position
@onready var _trigger_rest := _trigger.rotation.x


func deactivate() -> void:
	super.deactivate()
	if _cycle != null:
		_cycle.kill()
	_bolt.position = _bolt_rest
	_trigger.rotation.x = _trigger_rest


func _show_muzzle_flash() -> void:
	super._show_muzzle_flash()
	if _cycle != null:
		_cycle.kill()
	_bolt.position = _bolt_rest + Vector3.BACK * 0.016
	_trigger.rotation.x = _trigger_rest - 0.14
	_cycle = create_tween().set_parallel(true)
	_cycle.tween_property(_bolt, "position", _bolt_rest, 0.041)
	_cycle.tween_property(_trigger, "rotation:x", _trigger_rest, 0.045)
