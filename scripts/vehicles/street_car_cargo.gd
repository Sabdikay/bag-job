class_name StreetCarCargo
extends Node3D
## Two rear-seat positions shared by the civilian sedan and both cruisers.

var _mounts: Array[Marker3D] = []
var _bags: Array[JewelryDuffel] = [null, null]


func setup(visuals: StreetCarVisuals) -> void:
	for seat_name: String in ["Seat_RearL", "Seat_RearR"]:
		var seat := visuals.model.get_node(seat_name) as Node3D
		var mount := Marker3D.new()
		mount.name = seat_name
		var anchor := to_local(seat.global_position)
		# Keep the long side across the bench. The duffel base is 0.145 m
		# below its origin and the cushion is 0.42 m above the seat marker.
		anchor.x = signf(anchor.x) * maxf(absf(anchor.x), 0.431)
		mount.position = anchor + Vector3(0.0, 0.568, 0.10)
		add_child(mount)
		_mounts.append(mount)


func has_space() -> bool:
	return not is_instance_valid(_bags[0]) or not is_instance_valid(_bags[1])


func prompt(carrier: LootCarrier, slot: int) -> String:
	if carrier == null:
		return ""
	if is_instance_valid(_bags[slot]) and not carrier.has_load():
		return "E — Take %s" % _bags[slot].display_name
	if not is_instance_valid(_bags[slot]) and carrier.worn_duffel != null:
		return "E — Stow %s" % carrier.worn_duffel.display_name
	return ""


func transfer(carrier: LootCarrier, slot: int) -> bool:
	if carrier == null or not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return false
	if is_instance_valid(_bags[slot]):
		if not carrier.take_stowed_duffel(_bags[slot], _mounts[slot]):
			return false
		_bags[slot] = null
		return true
	var bag := carrier.stow_worn_duffel(_mounts[slot])
	if not is_instance_valid(bag):
		return false
	_bags[slot] = bag
	return true


func stow_for_driver(carrier: LootCarrier) -> void:
	for slot: int in _bags.size():
		if not is_instance_valid(_bags[slot]) and transfer(carrier, slot):
			return
