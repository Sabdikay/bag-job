class_name BulletInjuries
extends Node
## Shared host-owned neck bleed clock; wound visuals never decide damage.

signal fatal_bleeding
const MIN_BLEED_TIME := 10.0
const MAX_BLEED_TIME := 15.0
const MAX_WOUNDS := 16
var remaining: float = 0.0
var _wounds: Array[BulletWound] = []
var _recorded_hit: bool = false


func setup(hitboxes: Node3D) -> void:
	for child: Node in hitboxes.get_children():
		var hitbox := child as DamageHitbox
		if hitbox != null:
			hitbox.hit_detailed.connect(_on_hit.bind(hitbox))


func _on_hit(part: String, _multiplier: float, point: Vector3, normal: Vector3, hitbox: DamageHitbox) -> void:
	if not multiplayer.is_server() or float(get_parent().get("_health")) <= 0.0:
		return
	_recorded_hit = true
	if part == "vest":
		return
	var controller := hitbox.get_parent() as HumanoidHitboxController
	var use_stain := controller == null or not controller.rebuild_skin_wounds
	_add_wound(hitbox, point, normal, part == "neck", use_stain)


func _add_wound(hitbox: DamageHitbox, point: Vector3, normal: Vector3, neck: bool, stain: bool = true) -> void:
	if _wounds.size() >= MAX_WOUNDS:
		var old := _wounds.pop_front() as BulletWound
		old.get_parent().remove_child(old)
		old.queue_free()
	var wound := BulletWound.new()
	wound.show_stain = stain
	hitbox.attach_impact_mark(wound, point, normal)
	wound.start(neck)
	_wounds.append(wound)


func damage_health(health: float, damage: float, part: String, defer_fatal_neck_hit: bool = true) -> float:
	# AI damage can arrive without a surface ray. Place its effect on a real
	# damage region rather than omitting player feedback entirely.
	if not _recorded_hit:
		var hitboxes := get_parent().get_node_or_null("DamageHitboxes") as Node3D
		if hitboxes != null:
			for child: Node in hitboxes.get_children():
				var hitbox := child as DamageHitbox
				if hitbox != null and (hitbox.body_part == part or (part == "torso" and hitbox.body_part == "upper_torso")):
					var shape := hitbox.get_node("Shape") as CollisionShape3D
					var bounds := shape.shape.get_debug_mesh().get_aabb()
					var point := shape.global_transform * (bounds.get_center() + Vector3(0, 0, bounds.size.z * 0.5))
					var normal := shape.global_basis.z.normalized()
					var controller := hitboxes as HumanoidHitboxController
					if controller != null:
						controller.spawn_injury_effect(point, normal, hitbox)
					_add_wound(hitbox, point, normal, part == "neck", controller == null)
					break
	_recorded_hit = false
	var health_after_hit := maxf(health - damage, 0.0)
	if part == "neck" and damage > 0.0:
		if remaining <= 0.0 and defer_fatal_neck_hit:
			health_after_hit = maxf(health_after_hit, 1.0)
		if health_after_hit > 0.0 and remaining <= 0.0:
			remaining = randf_range(MIN_BLEED_TIME, MAX_BLEED_TIME)
	return health_after_hit


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or remaining <= 0.0:
		return
	remaining = maxf(0.0, remaining - delta)
	if remaining == 0.0:
		fatal_bleeding.emit()


func stop_bleeding() -> void:
	remaining = 0.0
	for wound: BulletWound in _wounds:
		if is_instance_valid(wound):
			wound.stop_bleeding()


func clear() -> void:
	stop_bleeding()
	_recorded_hit = false
	for wound: BulletWound in _wounds:
		if is_instance_valid(wound):
			wound.get_parent().remove_child(wound)
			wound.queue_free()
	_wounds.clear()
