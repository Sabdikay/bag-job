class_name ZombieArmoryCrate
extends StaticBody3D
## Tactical supply crate for buying weapons, ammo, medkits and frag grenades during waves.

signal purchase_completed(buyer: Node3D, item_id: int)

enum ItemId {
	AMMO_REFILL,
	MEDKIT,
	FRAG_GRENADE,
	DESERT_EAGLE,
	REVOLVER,
	REMINGTON_870,
	MP5,
	VECTOR,
	HK416,
	AK103,
	AA12,
}

const OFFERS: Array[Dictionary] = [
	{"id": ItemId.AMMO_REFILL, "label": "Пополнить патроны (+БК ко всему оружию)", "price": 75, "kind": -1},
	{"id": ItemId.MEDKIT, "label": "Аптечка (+60 HP)", "price": 100, "kind": -1},
	{"id": ItemId.FRAG_GRENADE, "label": "Осколочная граната (Frag ×1)", "price": 120, "kind": -1},
	{"id": ItemId.DESERT_EAGLE, "label": "Desert Eagle (.50 AE)", "price": 220, "kind": PistolWeapon.Kind.DESERT_EAGLE},
	{"id": ItemId.REVOLVER, "label": "Revolver (.357)", "price": 200, "kind": PistolWeapon.Kind.REVOLVER},
	{"id": ItemId.REMINGTON_870, "label": "Remington 870 (Дробовик)", "price": 260, "kind": PistolWeapon.Kind.REMINGTON_870},
	{"id": ItemId.MP5, "label": "HK MP5 (ПП + фонарь)", "price": 340, "kind": PistolWeapon.Kind.MP5},
	{"id": ItemId.VECTOR, "label": "KRISS Vector (+ фонарь)", "price": 400, "kind": PistolWeapon.Kind.VECTOR},
	{"id": ItemId.HK416, "label": "HK416 (+ фонарь)", "price": 500, "kind": PistolWeapon.Kind.HK416},
	{"id": ItemId.AK103, "label": "AK-103 (7.62×39)", "price": 560, "kind": PistolWeapon.Kind.AK103},
	{"id": ItemId.AA12, "label": "AA-12 (Автодробовик)", "price": 700, "kind": PistolWeapon.Kind.AA12},
]

const SUPPLY_SOUND: AudioStream = preload("res://assets/audio/zombie/barricade_repair.wav")

var _menu: ZombieArmoryMenu
var _audio: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group(&"zombie_armory_crates")
	collision_layer = 1
	collision_mask = 0
	_audio = AudioStreamPlayer3D.new()
	_audio.name = "CrateAudio"
	_audio.bus = &"SFX"
	_audio.max_distance = 16.0
	add_child(_audio)


func get_prompt() -> String:
	return "E — Арсенал (патроны, аптечка, стволы)"


func get_shop_offers() -> Array[Dictionary]:
	return OFFERS


func owns_shop_item(buyer: Node3D, item_id: int) -> bool:
	if buyer == null or not buyer.has_method("owns_weapon"):
		return false
	for offer: Dictionary in OFFERS:
		if int(offer.id) == item_id and int(offer.kind) >= 0:
			return bool(buyer.call("owns_weapon", int(offer.kind) as PistolWeapon.Kind))
	return false


func interact(actor: Node3D) -> bool:
	if actor == null or not actor.get("_is_local_player"):
		return false
	if _menu == null:
		_menu = ZombieArmoryMenu.new()
		_menu.name = "ZombieArmoryMenu"
		var parent := get_tree().current_scene
		if parent != null:
			parent.add_child(_menu)
		else:
			add_child(_menu)
	return _menu.open_for(actor, self)


func close_menu() -> void:
	if is_instance_valid(_menu):
		_menu.close_menu()


func buy_shop_item(buyer: Node3D, item_id: int) -> String:
	if buyer == null or not multiplayer.is_server():
		return "Покупка недоступна"
	var selected := _find_offer(item_id)
	if selected.is_empty():
		return "Товар не найден"
	var price := int(selected.price)
	var cash := int(buyer.get("pocket_cash"))
	if cash < price:
		return "Недостаточно средств (нужно $%d)" % price

	if item_id == ItemId.AMMO_REFILL:
		if _refill_all_weapons(buyer) == 0:
			return "Нет оружия для пополнения"
		buyer.set("pocket_cash", cash - price)
		_play_buy_sfx()
		purchase_completed.emit(buyer, item_id)
		return "Боекомплект пополнен"

	if item_id == ItemId.MEDKIT:
		var cur_hp := float(buyer.get("_health"))
		var max_hp := float(buyer.get("maximum_health"))
		if cur_hp >= max_hp:
			return "Здоровье уже полное"
		buyer.set("pocket_cash", cash - price)
		var next_hp := minf(max_hp, cur_hp + 60.0)
		if buyer.has_method("restore_health"):
			buyer.call("restore_health", next_hp)
		else:
			buyer.set("_health", next_hp)
			buyer.health_changed.emit(next_hp, max_hp)
		_play_buy_sfx()
		purchase_completed.emit(buyer, item_id)
		return "Аптечка использована (+60 HP)"

	if item_id == ItemId.FRAG_GRENADE:
		var stock: Vector3i = buyer.get("grenade_stock")
		if stock.x >= 5:
			return "Максимум гранат в подсумке"
		buyer.set("pocket_cash", cash - price)
		buyer.set("grenade_stock", Vector3i(stock.x + 1, stock.y, stock.z))
		_play_buy_sfx()
		purchase_completed.emit(buyer, item_id)
		return "Куплена осколочная граната (G / 4)"

	var kind_val := int(selected.kind)
	if kind_val < 0:
		return "Товар недоступен"
	var kind := kind_val as PistolWeapon.Kind
	if buyer.has_method("owns_weapon") and bool(buyer.call("owns_weapon", kind)):
		return "Уже в арсенале"
	if buyer.has_method("buy_weapon") and bool(buyer.call("buy_weapon", kind, price)):
		var active_gun := buyer.get("_pistol") as PistolWeapon
		if active_gun != null and (active_gun.get_available_modules() & HK416Model.Module.FLASHLIGHT) != 0:
			buyer.call("server_set_weapon_module", HK416Model.Module.FLASHLIGHT, true)
		_play_buy_sfx()
		purchase_completed.emit(buyer, item_id)
		return "Получено: %s" % String(selected.label)
	return "Не удалось выдать оружие"


func _refill_all_weapons(buyer: Node3D) -> int:
	var owned: Dictionary = buyer.get("_owned_weapons")
	if owned == null or owned.is_empty():
		return 0
	var count := 0
	for kind_key: Variant in owned.keys():
		var weapon := owned[kind_key] as PistolWeapon
		if weapon == null:
			continue
		if weapon is RevolverWeapon:
			var rev := weapon as RevolverWeapon
			rev.revolver.restore_load(0b111111, 0, 0)
			rev.ammo_changed.emit(rev.revolver.ammo, 6)
		else:
			var state := weapon.capture_travel_state()
			state.ammo = 999
			weapon.restore_travel_state(state)
		count += 1
	return count


func _find_offer(item_id: int) -> Dictionary:
	for offer: Dictionary in OFFERS:
		if int(offer.id) == item_id:
			return offer
	return {}


func _play_buy_sfx() -> void:
	if _audio != null:
		_audio.stream = SUPPLY_SOUND
		_audio.pitch_scale = 1.15
		_audio.play()
