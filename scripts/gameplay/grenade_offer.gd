extends Area3D

var kind: int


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
	# Keep all three authored shells at the same shelf height.
	model.position.y = -0.113 - GrenadeModel.BODY_BOTTOM[kind] * model.scale.y
	add_child(model)
	var label := Label3D.new()
	label.text = "%s\nFREE" % GrenadeModel.LABELS[kind]
	label.font_size = 24
	label.pixel_size = 0.0024
	label.position.y = 0.26
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)


func get_prompt() -> String:
	return "E — Take %s grenade" % GrenadeModel.LABELS[kind]


func interact(actor: CharacterBody3D) -> bool:
	return multiplayer.is_server() and actor._is_valid_interaction_target(self) and actor.add_grenade(kind, 0)
