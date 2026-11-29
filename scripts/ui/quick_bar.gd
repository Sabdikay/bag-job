extends CanvasLayer
## Local presentation of the host-owned quick slots.

const ICONS: Array[Texture2D] = [
	preload("res://assets/ui/quick_bar/rifle.svg"),
	preload("res://assets/ui/quick_bar/pistol.svg"),
	preload("res://assets/ui/quick_bar/grenade.svg"),
	preload("res://assets/ui/quick_bar/joint.svg"),
	preload("res://assets/ui/quick_bar/cigar.svg"),
]
const KEYS := ["1", "2", "3", "Q"]
const LABELS := ["AR-15", "PISTOL", "GRENADES", "JOINT", "CIGAR"]
const PRIMARY_LABELS := {
	PistolWeapon.Kind.AR15: "AR-15",
	PistolWeapon.Kind.HK416: "HK416",
	PistolWeapon.Kind.SCAR_L: "FN SCAR-H",
	PistolWeapon.Kind.AK103: "AK-103",
	PistolWeapon.Kind.VECTOR: "KRISS VECTOR",
	PistolWeapon.Kind.MP5: "HK MP5",
	PistolWeapon.Kind.REMINGTON_870: "REMINGTON 870",
	PistolWeapon.Kind.AA12: "AA-12",
}
const SIDEARM_LABELS := {
	PistolWeapon.Kind.PISTOL: "BERETTA 92FS",
	PistolWeapon.Kind.M1911: "M1911",
	PistolWeapon.Kind.DESERT_EAGLE: "DESERT EAGLE",
}
const CARD_SIZE := Vector2(96, 60)
const GAP := 6.0
const BAR_WIDTH := 402.0
const AMBER := Color("#f4ab55")
const INK := Color("#eef2f0")

@onready var _actor: CharacterBody3D = get_parent()
var _bar: Control
var _is_test_room: bool
var _last_state := PackedInt32Array()


func _ready() -> void:
	layer = 3
	_is_test_room = _actor.get_parent() is NetworkWorld
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.hide()
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var margin := 28.0 if _is_test_room else 24.0
	var bottom := 94.0 if _is_test_room else 24.0
	var fit := clampf((viewport_size.x - margin * 2.0) / BAR_WIDTH, 0.1, 1.0)
	_bar.position = Vector2(margin, viewport_size.y - bottom - CARD_SIZE.y * fit)
	_bar.scale = Vector2.ONE * fit
	_bar.size = Vector2(BAR_WIDTH, CARD_SIZE.y)


func _process(_delta: float) -> void:
	_bar.visible = _actor._is_local_player and not _actor._is_dead and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if not _bar.visible:
		return
	var selected: int = _actor.equipped_weapon_kind if _actor._is_pistol_drawn() else -1
	var state := PackedInt32Array([
		_actor.weapon_inventory_mask, selected, _actor.inventory_smoke_kind(),
		_actor.joint_stock, _actor.cigar_stock, int(_actor.inventory_smoking)
	])
	if state != _last_state:
		_last_state = state
		_bar.queue_redraw()


func _draw_bar() -> void:
	if _last_state.is_empty():
		return
	var mask: int = _last_state[0]
	var selected: int = _last_state[1]
	var primary := PistolWeapon.Kind.AR15
	var has_primary := false
	for kind in PistolWeapon.PRIMARY_ORDER:
		if (mask & (1 << kind)) == 0:
			continue
		if not has_primary or selected == kind:
			primary = kind
		has_primary = true
	_draw_slot(0, 0, has_primary, selected in PistolWeapon.PRIMARY_ORDER, 0, PRIMARY_LABELS[primary])
	var sidearm := PistolWeapon.Kind.PISTOL
	var has_sidearm := false
	for kind in PistolWeapon.SIDEARM_ORDER:
		if (mask & (1 << kind)) == 0:
			continue
		if not has_sidearm or selected == kind:
			sidearm = kind
		has_sidearm = true
	_draw_slot(1, 1, has_sidearm, selected in PistolWeapon.SIDEARM_ORDER, 0, SIDEARM_LABELS[sidearm])
	_draw_slot(2, 2, false, false)
	var kind: int = _last_state[2]
	var count: int = _last_state[3] if kind == 3 else _last_state[4]
	var smoking := _last_state[5] == 1
	var icon := kind if count > 0 or smoking else 3
	_draw_slot(3, icon, count > 0 or smoking, smoking, count)


func _draw_slot(index: int, icon: int, occupied: bool, active: bool, count: int = 0, title: String = "") -> void:
	var origin := Vector2(index * (CARD_SIZE.x + GAP), 0.0)
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(5)
	box.set_border_width_all(1)
	box.bg_color = Color(0.045, 0.054, 0.06, 0.87 if active else (0.74 if occupied else 0.48))
	box.border_color = Color(AMBER, 0.8) if active else Color(INK, 0.19 if occupied else 0.12)
	box.shadow_color = Color(0, 0, 0, 0.19)
	box.shadow_size = 3
	_bar.draw_style_box(box, Rect2(origin, CARD_SIZE))
	if active:
		_bar.draw_rect(Rect2(origin + Vector2(9, 1), Vector2(24, 2)), AMBER)
	var key_origin := origin + Vector2(8, 8)
	var key := StyleBoxFlat.new()
	key.set_corner_radius_all(3)
	key.bg_color = AMBER if active else Color(INK, 0.12)
	_bar.draw_style_box(key, Rect2(key_origin, Vector2(16, 17)))
	_bar.draw_string(ThemeDB.fallback_font, key_origin + Vector2(4, 12), KEYS[index],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#14171a") if active else Color(INK, 0.82))
	var icon_color := Color(INK, 1.0 if active else (0.78 if occupied else 0.24))
	_bar.draw_texture_rect(ICONS[icon], Rect2(origin + Vector2(25, 11), Vector2(62, 21)), false, icon_color)
	var label: String = LABELS[icon] if index < 3 or occupied else "SMOKING"
	if not title.is_empty():
		label = title
	_bar.draw_string(ThemeDB.fallback_font, origin + Vector2(8, 49), label,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(INK, 0.92 if occupied else 0.56))
	if index == 3 and count > 0:
		_bar.draw_string(ThemeDB.fallback_font, origin + Vector2(70, 49), str(count),
			HORIZONTAL_ALIGNMENT_RIGHT, 17, 11, Color(INK, 0.86))
