extends CanvasLayer
## Local presentation of the host-owned quick slots.

const RIFLE := preload("res://assets/ui/quick_bar/rifle.svg")
const PISTOL := preload("res://assets/ui/quick_bar/pistol.svg")
const REVOLVER := preload("res://assets/ui/quick_bar/revolver.svg")
const HANDS := preload("res://assets/ui/quick_bar/hand.svg")
const JOINT := preload("res://assets/ui/quick_bar/joint.svg")
const CIGAR := preload("res://assets/ui/quick_bar/cigar.svg")
const GRENADES: Array[Texture2D] = [
	preload("res://assets/ui/quick_bar/grenade.svg"),
	preload("res://assets/ui/quick_bar/smoke_grenade.svg"),
	preload("res://assets/ui/quick_bar/flashbang.svg"),
]
const INK := Color("#f2eee6")
const SELECTED := Color("#ffe2ad")
const BAR_SIZE := Vector2(440, 42)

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
	var fit := clampf((viewport_size.x - margin * 2.0) / BAR_SIZE.x, 0.1, 1.0)
	_bar.position = Vector2(margin, viewport_size.y - bottom - BAR_SIZE.y * fit)
	_bar.scale = Vector2.ONE * fit
	_bar.size = BAR_SIZE


func _process(_delta: float) -> void:
	_bar.visible = _actor._is_local_player and not _actor._is_dead and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if not _bar.visible:
		return
	var stock: Vector3i = _actor.grenade_stock
	var state := PackedInt32Array([
		_actor.weapon_inventory_mask, _actor.selected_weapon_slot, _actor.preferred_sidearm_kind, _actor.revolver_ammo,
		stock.x, stock.y, stock.z, _actor.grenade_kind,
		_actor.joint_stock, _actor.cigar_stock, _active_smoke_kind(),
	])
	if state != _last_state:
		_last_state = state
		_bar.queue_redraw()


func _active_smoke_kind() -> int:
	return _actor.inventory_smoke_kind() if _actor.inventory_smoking else 0


func _draw_bar() -> void:
	var slots: Dictionary = _actor.QuickSlot
	var selection: int = _actor.selected_weapon_slot
	var x := 0.0
	if _has_weapon(PistolWeapon.Kind.AR15):
		_draw_item(RIFLE, x, 82.0, "1", selection == slots.RIFLE)
		x += 84.0
	var sidearm: PistolWeapon.Kind = _actor.preferred_sidearm_kind
	if _has_weapon(sidearm):
		var revolver := sidearm == PistolWeapon.Kind.REVOLVER
		_draw_item(REVOLVER if revolver else PISTOL, x, 70.0, "2", selection == slots.SIDEARM,
			_actor.revolver_ammo if revolver else -1)
		x += 73.0
	_draw_item(HANDS, x, 50.0, "3", selection == slots.HANDS)
	x += 53.0

	var grenade_key := "4"
	for kind: int in GRENADES.size():
		var count: int = _actor.grenade_stock[kind]
		if count > 0:
			_draw_item(GRENADES[kind], x, 43.0, grenade_key, selection == slots.GRENADES and _actor.grenade_kind == kind, count)
			grenade_key = ""
			x += 40.0

	var lit := _active_smoke_kind()
	for kind: int in [3, 4]:
		var count: int = (_actor.joint_stock if kind == 3 else _actor.cigar_stock) + int(lit == kind)
		if count > 0:
			_draw_item(JOINT if kind == 3 else CIGAR, x, 52.0, "", lit == kind, count)
			x += 49.0


func _has_weapon(kind: PistolWeapon.Kind) -> bool:
	return (_actor.weapon_inventory_mask & (1 << kind)) != 0


func _draw_item(icon: Texture2D, x: float, width: float, key: String, active: bool, count: int = -1) -> void:
	var tone := SELECTED if active else Color(INK, 0.53)
	var icon_rect := Rect2(x, 0, width, 25)
	_bar.draw_texture_rect(icon, Rect2(icon_rect.position + Vector2(0, 1), icon_rect.size),
		false, Color(0.055, 0.043, 0.036, 0.60 if active else 0.32))
	_bar.draw_texture_rect(icon, icon_rect, false, tone)
	if not key.is_empty():
		_draw_label(key, Vector2(x + width * 0.5 - 3, 38), tone)
	if count >= 0:
		_draw_label(str(count), Vector2(x + width * 0.69, 27), tone)


func _draw_label(label: String, point: Vector2, tone: Color) -> void:
	var font := ThemeDB.fallback_font
	_bar.draw_string_outline(font, point, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0.04, 0.035, 0.03, 0.8))
	_bar.draw_string(font, point, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, tone)
