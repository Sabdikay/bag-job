class_name RoundRestarter
extends RefCounted
## Rebuild authored gameplay props without replacing the network session root.


static func restart(world: Node3D, players: Dictionary, stands: Array[PistolPickup]) -> bool:
	var source := load(world.scene_file_path) as PackedScene
	if source == null:
		return false
	# Instantiate outside the tree: no second session, autoload or _ready runs.
	var template := source.instantiate() as Node3D
	var fresh_props := template.get_node_or_null("Props") as Node3D
	if fresh_props == null:
		template.free()
		return false
	var npc_transforms: Dictionary = {}
	for child: Node in template.get_children():
		var npc := child as Node3D
		if npc != null and npc.has_method("reset_for_round"):
			# The template is outside the tree: its global transform is unavailable.
			npc_transforms[npc.name] = world.global_transform * npc.transform
	template.remove_child(fresh_props)
	template.free()
	for stand: PistolPickup in stands:
		if is_instance_valid(stand):
			stand.weapon.clear_round_effects()
			stand.reset_pickup()
	for peer_id: int in players:
		var actor := players[peer_id] as CharacterBody3D
		actor.restart_for_round(world._spawn_transform(world._spawn_index_for(peer_id)))
	var old_props: Node = world.get_node("Props")
	world.remove_child(old_props)
	old_props.queue_free()
	world.add_child(fresh_props)
	for child: Node in world.get_children():
		var npc := child as Node3D
		if npc != null and npc.has_method("reset_for_round") and npc_transforms.has(npc.name):
			npc.call("reset_for_round", npc_transforms[npc.name])
	return true
