extends Area3D

var kind: int
var price: int
var vendor: Node3D


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.29, 0.27, 0.28)
	collision.shape = box
	add_child(collision)
	var model := GrenadeModel.create(kind)
	model.scale = Vector3.ONE * 1.28
	add_child(model)
	var label := Label3D.new()
	label.text = "%s\n%s" % [GrenadeModel.LABELS[kind], "$%d" % price if price > 0 else "FREE"]
	label.font_size = 24
	label.pixel_size = 0.0024
	label.position.y = 0.26
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)


func get_prompt() -> String:
	if not _vendor_available():
		return "Dealer unavailable"
	return "E — %s %s grenade%s" % [
		"Buy" if price > 0 else "Take", GrenadeModel.LABELS[kind],
		"  ·  $%d" % price if price > 0 else ""
	]


func interact(actor: CharacterBody3D) -> bool:
	if not multiplayer.is_server() or not _vendor_available() or not actor._is_valid_interaction_target(self):
		return false
	if price > 0 and GrenadeBurst.blocks_sight(vendor, vendor.global_position + Vector3.UP * 1.4, actor.camera.global_position):
		actor.show_interaction_message("Dealer cannot see you through the smoke")
		return false
	if not actor.add_grenade(kind, price):
		return false
	if is_instance_valid(vendor):
		vendor.play_animation(&"HandOver")
	return true


func _vendor_available() -> bool:
	return price == 0 or (is_instance_valid(vendor) and not vendor.is_dead() and not vendor.is_knocked_out() and not vendor.is_flash_blind())
