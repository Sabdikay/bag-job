class_name PlayerAvatarCatalog
extends RefCounted
## Single source of truth for playable character avatars across menus, spawning, and rigging.

class AvatarSpec:
	var id: int
	var node_name: String
	var display_name: String
	var scene_path: String

	func _init(avatar_id: int, avatar_node_name: String, label: String, path: String) -> void:
		id = avatar_id
		node_name = avatar_node_name
		display_name = label
		scene_path = path

const _SPECS_DATA := [
	[0, "CoolGuy", "CoolGuy", "res://scenes/characters/cool_guy.tscn"],
	[1, "HeistRobber", "Heist Robber", "res://scenes/characters/heist_robber.tscn"],
	[2, "Dex", "Dex", "res://scenes/characters/dex.tscn"],
	[3, "Cole", "Cole", "res://scenes/characters/cole.tscn"],
]

static var _specs: Array[AvatarSpec] = []
static var _by_id: Dictionary[int, AvatarSpec] = {}
static var _scenes: Dictionary[int, PackedScene] = {}


static func _ensure_loaded() -> void:
	if not _specs.is_empty():
		return
	for row: Array in _SPECS_DATA:
		var spec := AvatarSpec.new(int(row[0]), String(row[1]), String(row[2]), String(row[3]))
		_specs.append(spec)
		_by_id[spec.id] = spec


static func specs() -> Array[AvatarSpec]:
	_ensure_loaded()
	return _specs


static func is_valid(avatar: int) -> bool:
	_ensure_loaded()
	return _by_id.has(avatar)


static func normalize(avatar: int) -> int:
	_ensure_loaded()
	return avatar if _by_id.has(avatar) else 0


static func spec_for(avatar: int) -> AvatarSpec:
	_ensure_loaded()
	return _by_id.get(normalize(avatar), _specs[0])


static func node_name_for(avatar: int) -> String:
	return spec_for(avatar).node_name


static func display_name_for(avatar: int) -> String:
	return spec_for(avatar).display_name


static func scene_for(avatar: int) -> PackedScene:
	var normalized := normalize(avatar)
	if not _scenes.has(normalized):
		_scenes[normalized] = load(spec_for(normalized).scene_path) as PackedScene
	return _scenes[normalized]


static func instantiate_avatar(avatar: int) -> Node3D:
	var normalized := normalize(avatar)
	var model := scene_for(normalized).instantiate() as Node3D
	model.name = node_name_for(normalized)
	return model
