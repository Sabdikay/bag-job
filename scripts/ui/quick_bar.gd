extends CanvasLayer
## Local presentation of the host-owned quick slots.

const ICONS: Array[Texture2D] = [
	preload("res://assets/ui/quick_bar/rifle.svg"),
	preload("res://assets/ui/quick_bar/pistol.svg"),
	preload("res://assets/ui/quick_bar/grenade.svg"),
	preload("res://assets/ui/quick_bar/joint.svg"),
	preload("res://assets/ui/quick_bar/cigar.svg"),
	preload("res://assets/ui/quick_bar/hand.svg"),
	preload("res://assets/ui/quick_bar/revolver.svg"),
]
const KEYS := ["1", "2", "3", "4", "Q", "0"]
const LABELS := ["AR-15", "PISTOL", "GRENADES", "JOINT", "CIGAR", "HANDS", "REVOLVER"]
const CARD_SIZE := Vector2(96, 60)
const GAP := 6.0
const BAR_WIDTH := 606.0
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
	var state := PackedInt32Array([
		_actor.weapon_inventory_mask, _actor.selected_weapon_slot, _actor.inventory_smoke_kind(),
		_actor.joint_stock, _actor.cigar_stock, int(_actor.inventory_smoking),
		_actor.grenade_kind, _actor.grenade_stock[_actor.grenade_kind], _actor.grenade_count(), _actor.revolver_ammo
	])
	if state != _last_state:
		_last_state = state
		_bar.queue_redraw()


func _draw_bar() -> void:
	if _last_state.is_empty():
		return
	var mask: int = _last_state[0]
	var selected: int = _last_state[1]
	var rifle := int(PistolWeapon.Kind.AR15)
	var pistol := int(PistolWeapon.Kind.PISTOL)
	_draw_slot(0, 0, (mask & (1 << rifle)) != 0, selected == 1)
	_draw_slot(1, 1, (mask & (1 << pistol)) != 0, selected == 2)
	var grenade_label: String = GrenadeModel.LABELS[_last_state[6]].to_upper() if _last_state[8] > 0 else "GRENADES"
	_draw_slot(2, 2, _last_state[8] > 0, selected == 3, _last_state[7], grenade_label)
	var owns_revolver := (mask & (1 << PistolWeapon.Kind.REVOLVER)) != 0
	_draw_slot(3, 6, owns_revolver, selected == _actor.REVOLVER_SLOT, _last_state[9] if owns_revolver else -1)
	var kind: int = _last_state[2]
	var count: int = _last_state[3] if kind == 3 else _last_state[4]
	var smoking := _last_state[5] == 1
	var icon := kind if count > 0 or smoking else 3
	_draw_slot(4, icon, count > 0 or smoking, smoking, count)
	_draw_slot(5, 5, true, selected == 0)


func _draw_slot(index: int, icon: int, occupied: bool, active: bool, count: int = 0, name_override: String = "") -> void:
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
	var label: String = "SMOKING" if index == 4 and not occupied else LABELS[icon]
	if not name_override.is_empty():
		label = name_override
	_bar.draw_string(ThemeDB.fallback_font, origin + Vector2(8, 49), label,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(INK, 0.92 if occupied else 0.56))
	if count > 0 or (index == 3 and occupied):
		_bar.draw_string(ThemeDB.fallback_font, origin + Vector2(70, 49), str(count),
			HORIZONTAL_ALIGNMENT_RIGHT, 17, 11, Color(INK, 0.86))
