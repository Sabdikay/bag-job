class_name ArmsDealerAnimation
extends "res://scripts/presentation/npc_animation_showcase.gd"
## Authored case opening settles into ShopIdle until PackUp is selected.

const FirearmHandoff := preload("res://scripts/presentation/arms_dealer_firearm_handoff.gd")
const PREVIEW_ORDER: Array[StringName] = [
	&"Idle", &"Lookout", &"Beckon", &"Talk", &"CoatFlash", &"ShowPiece",
	&"Haggle", &"HandOver", &"TakeCash", &"Handshake", &"NoDeal", &"HandsUp",
	&"SetUpShop", &"ShopIdle", &"PackUp", &"Walk", &"Run",
]
const GRENADE_RELEASE_TIME := 2.90 # The authored handover starts hiding the prop here.
const FIREARM_RELEASE_TIME := FirearmHandoff.RELEASE
const HANDOFF_SPEED := 1.55
const CASE_PISTOL := preload("res://assets/weapons/cartoon_pistol/cartoon_pistol.glb")
const CASE_RIFLE := preload("res://assets/weapons/cartoon_ar15/cartoon_ar15.glb")
const FIREARM_SALE_LIBRARY := &"firearm_sales"
const COAT_SURFACES: Array[String] = ["M_CoatLeather", "M_CoatLining", "M_CoatButton", "M_HolsterStrap"]
const COAT_GRENADE_SCALE: Array[float] = [0.84, 0.69, 0.83]
# The authored strap centers in the dealer skeleton's rest space.
const COAT_GRENADE_POSITIONS: Array[Vector3] = [
	Vector3(-0.1594, 1.0027, 0.0753), Vector3(-0.0967, 1.0007, 0.1195),
	Vector3(-0.1508, 0.8711, 0.0711), Vector3(-0.0980, 0.8687, 0.1246),
	Vector3(-0.1546, 0.7439, 0.0634), Vector3(-0.0985, 0.7419, 0.1105),
	Vector3(0.1616, 1.0027, 0.0767), Vector3(0.0988, 1.0005, 0.1237),
	Vector3(0.0943, 0.8711, 0.1183), Vector3(0.1562, 0.8687, 0.0748),
	Vector3(0.1005, 0.7440, 0.1138), Vector3(0.1537, 0.7418, 0.0627),
]
const COAT_GRENADE_KINDS: Array[GrenadeModel.Kind] = [
	GrenadeModel.Kind.SMOKE, GrenadeModel.Kind.FRAG, GrenadeModel.Kind.FRAG,
	GrenadeModel.Kind.FLASH, GrenadeModel.Kind.FRAG, GrenadeModel.Kind.SMOKE,
	GrenadeModel.Kind.FLASH, GrenadeModel.Kind.SMOKE, GrenadeModel.Kind.FRAG,
	GrenadeModel.Kind.SMOKE, GrenadeModel.Kind.FLASH, GrenadeModel.Kind.FRAG,
]

var _handoff_mount: BoneAttachment3D
var _shop_preview_active: bool = false
var _browse_firearms: bool = false
var _coat_shown: bool = false
var _wanted_grenade: int = -1
var _shown_grenade: int = -1
var _case_stock: Array[Node3D] = []
var _case_mount: BoneAttachment3D
var _firearm_hand: BoneAttachment3D
var _firearm_in_sale: int = -1
var _case_transforms: Array[Transform3D] = [
	Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT).rotated(Vector3.BACK, -0.136).scaled(Vector3.ONE * 0.79),
		Vector3(0.030, -0.459, 0.006)),
	Transform3D(Basis(Vector3.FORWARD, Vector3.RIGHT, Vector3.DOWN).rotated(Vector3.BACK, 0.077).scaled(Vector3.ONE * 0.725),
		Vector3(-0.057, -0.210, -0.019)),
]


func _enter_tree() -> void:
	var old_prop := find_child("CH_PropGrenade", true, false) as MeshInstance3D
	if old_prop != null:
		old_prop.hide()
	var coat := find_child("CH_Coat", true, false) as MeshInstance3D
	if coat == null:
		return
	var original := coat.mesh as ArrayMesh
	var cloth := ArrayMesh.new()
	for surface: int in original.get_surface_count():
		var material := original.surface_get_material(surface)
		if material == null or not COAT_SURFACES.has(material.resource_name):
			continue
		var flags := original.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		cloth.add_surface_from_arrays(original.surface_get_primitive_type(surface), original.surface_get_arrays(surface), [], {}, flags)
		var index := cloth.get_surface_count() - 1
		cloth.surface_set_name(index, original.surface_get_name(surface))
		cloth.surface_set_material(index, material)
	coat.mesh = cloth


func _ready() -> void:
	super._ready()
	var imported := preview_clips.duplicate()
	preview_clips.clear()
	for clip: StringName in PREVIEW_ORDER:
		if imported.has(clip):
			preview_clips.append(clip)
	# Retain access to any extra clips supplied by a later version of the asset.
	for clip: StringName in imported:
		if not preview_clips.has(clip):
			preview_clips.append(clip)
	_mount_coat_stock()


func _mount_coat_stock() -> void:
	var skeleton := find_child("Skeleton3D", true, false) as Skeleton3D
	for side: int in 2:
		var coat := BoneAttachment3D.new()
		coat.name = "CoatStockL" if side == 1 else "CoatStockR"
		coat.bone_name = &"CoatL" if side == 1 else &"CoatR"
		skeleton.add_child(coat)
		var inverse_rest := skeleton.get_bone_global_rest(skeleton.find_bone(coat.bone_name)).affine_inverse()
		for strap: int in 6:
			var index := side * 6 + strap
			var kind := COAT_GRENADE_KINDS[index]
			var center := COAT_GRENADE_POSITIONS[index]
			var tilt := Basis.from_euler(Vector3(0.08, -signf(center.x) * 0.65, signf(center.x) * 0.07))
			var display := GrenadeModel.create(kind)
			display.name = "Grenade_%d" % strap
			coat.add_child(display)
			display.transform = inverse_rest * Transform3D(tilt.scaled(Vector3.ONE * COAT_GRENADE_SCALE[kind]), center)


func play_animation(clip: StringName) -> bool:
	if not super.play_animation(clip):
		return false
	if clip in [&"ShowPiece", &"HandOver"]:
		_mount_grenade(GrenadeModel.Kind.FRAG)
	else:
		_clear_grenade_handoff()
	return true


func _process(delta: float) -> void:
	super._process(delta)
	if _firearm_in_sale >= 0 and firearm_handoff_time() >= FirearmHandoff.PICKUP:
		var gun := _case_stock[_firearm_in_sale]
		if gun.get_parent() == _case_mount:
			gun.reparent(_firearm_hand, false)
			gun.transform = _held_firearm_transform(_firearm_in_sale)
	if _shop_preview_active or not _case_stock.is_empty():
		_refresh_shop_preview()


func begin_grenade_handoff(kind: int) -> bool:
	if not _mount_grenade(kind):
		return false
	_play_shop_clip(&"HandOver", HANDOFF_SPEED)
	return true


func _mount_grenade(kind: int) -> bool:
	var skeleton := find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null or skeleton.find_bone(&"PropGrenade") < 0 or not preview_clips.has(&"HandOver"):
		return false
	_clear_grenade_handoff()
	_handoff_mount = BoneAttachment3D.new()
	_handoff_mount.name = "GrenadeHandoff"
	_handoff_mount.bone_name = &"PropGrenade"
	skeleton.add_child(_handoff_mount)
	var grenade := GrenadeModel.create(kind)
	if kind != GrenadeModel.Kind.FRAG:
		grenade.rotation.z = PI * 0.5
	_handoff_mount.add_child(grenade)
	return true


func grenade_handoff_time() -> float:
	if _handoff_mount != null and String(_animation_player.current_animation).trim_suffix("_runtime") == "HandOver":
		return _animation_player.current_animation_position
	return -1.0


func cancel_grenade_handoff() -> void:
	var was_handing_over := grenade_handoff_time() >= 0.0
	_clear_grenade_handoff()
	if was_handing_over and not _dead and not _knocked_out:
		play_animation(&"Idle")
		_refresh_shop_preview()


func browse_grenade(kind: int) -> void:
	_shop_preview_active = true
	_browse_firearms = false
	_wanted_grenade = kind
	_refresh_shop_preview()


func browse_case() -> void:
	_shop_preview_active = true
	_browse_firearms = true
	_refresh_shop_preview()


func close_shop_preview() -> void:
	_shop_preview_active = false
	_browse_firearms = false
	_coat_shown = false
	_shown_grenade = -1
	_refresh_shop_preview()


func grenade_preview_complete(kind: int) -> bool:
	return _clip_name() == "Idle" and _coat_shown and _shown_grenade == kind


func case_is_open() -> bool:
	return _clip_name() == "ShopIdle"


func begin_firearm_handoff(kind: PistolWeapon.Kind) -> bool:
	if not case_is_open() or _case_stock.is_empty() or not _case_stock[kind].visible:
		return false
	if not _animation_player.has_animation_library(FIREARM_SALE_LIBRARY):
		_animation_player.add_animation_library(FIREARM_SALE_LIBRARY, AnimationLibrary.new())
	var library := _animation_player.get_animation_library(FIREARM_SALE_LIBRARY)
	var clip := &"pistol" if kind == PistolWeapon.Kind.PISTOL else &"rifle"
	if not library.has_animation(clip):
		var rig := _case_mount.get_parent() as Skeleton3D
		var action := FirearmHandoff.bake(rig, _animation_player, _case_transforms[kind], _held_firearm_transform(kind), kind)
		library.add_animation(clip, action)
	_firearm_in_sale = kind
	_play_shop_clip(StringName("%s/%s" % [FIREARM_SALE_LIBRARY, clip]), 1.0)
	return true


func firearm_handoff_time() -> float:
	if _clip_name().begins_with("firearm_sales/"):
		return _animation_player.current_animation_position
	return -1.0


func firearm_handoff_focus(case_point: Vector3) -> Vector3:
	var time := firearm_handoff_time()
	if time < 0.0:
		return case_point
	var rise := smoothstep(FirearmHandoff.PICKUP, FirearmHandoff.OFFER, time)
	var settle := smoothstep(FIREARM_RELEASE_TIME, FirearmHandoff.DURATION, time)
	var hand_point := _firearm_hand.global_position
	return case_point.lerp(hand_point, rise * (1.0 - settle))


func complete_firearm_handoff(delivered: bool) -> void:
	if _firearm_in_sale < 0:
		return
	var gun := _case_stock[_firearm_in_sale]
	gun.visible = not delivered
	if gun.get_parent() != _case_mount:
		gun.reparent(_case_mount, false)
		gun.transform = _case_transforms[_firearm_in_sale]
	_firearm_in_sale = -1


func cancel_firearm_handoff() -> void:
	complete_firearm_handoff(false)
	if firearm_handoff_time() >= 0.0 and not _dead and not _knocked_out:
		_play_shop_clip(&"ShopIdle", 1.0)
		_refresh_shop_preview()


func _clip_name() -> String:
	return String(_animation_player.current_animation).trim_suffix("_runtime")


func _play_shop_clip(clip: StringName, speed: float) -> void:
	_preview_active = true
	var resolved := clip if clip.begins_with("firearm_sales/") else _prepare_animation(clip)
	_animation_player.play(resolved, 0.12, speed)


func _refresh_shop_preview() -> void:
	if _dead or _knocked_out or is_flash_blind():
		return
	if case_is_open():
		if not _browse_firearms:
			_play_shop_clip(&"PackUp", 2.15)
		return
	if _clip_name() != "Idle" or not _shop_preview_active:
		return
	if _browse_firearms:
		_mount_case_stock()
		_play_shop_clip(&"SetUpShop", 2.05)
	elif not _coat_shown:
		_play_shop_clip(&"CoatFlash", 2.35)
	elif _shown_grenade != _wanted_grenade and _mount_grenade(_wanted_grenade):
		_shown_grenade = _wanted_grenade
		_play_shop_clip(&"ShowPiece", 2.35)


func _mount_case_stock() -> void:
	if not _case_stock.is_empty():
		return
	var rig := find_child("Skeleton3D", true, false) as Skeleton3D
	_case_mount = BoneAttachment3D.new()
	_case_mount.name = "CaseStock"
	_case_mount.bone_name = &"GuitarCase"
	rig.add_child(_case_mount)
	_firearm_hand = BoneAttachment3D.new()
	_firearm_hand.name = "FirearmHandoff"
	_firearm_hand.bone_name = &"RightHand"
	rig.add_child(_firearm_hand)
	var pistol_model := CASE_PISTOL.instantiate() as Node3D
	for effect: Node3D in pistol_model.find_children("MuzzleFlashFX*", "MeshInstance3D", true, false):
		effect.hide()
	var casing := pistol_model.find_child("ShellCasing", true, false) as Node3D
	if casing != null:
		casing.hide()
	var rifle_model := CASE_RIFLE.instantiate() as Node3D
	_case_stock.assign([pistol_model, rifle_model])
	for kind: int in _case_stock.size():
		_case_mount.add_child(_case_stock[kind])
		_case_stock[kind].transform = _case_transforms[kind]


func _held_firearm_transform(kind: PistolWeapon.Kind) -> Transform3D:
	return FirearmHandoff.grip_transform(kind, _case_transforms[kind].basis.x.length())


func _clear_grenade_handoff() -> void:
	if _handoff_mount == null:
		return
	_handoff_mount.hide()
	_handoff_mount.queue_free()
	_handoff_mount = null


func _on_preview_finished(clip: StringName) -> void:
	var name_of_clip := String(clip).trim_suffix("_runtime")
	if name_of_clip == "CoatFlash" and _shop_preview_active:
		_coat_shown = true
	if name_of_clip in ["HandOver", "ShowPiece"]:
		_clear_grenade_handoff()
	if name_of_clip == "SetUpShop" or clip.begins_with("firearm_sales/"):
		complete_firearm_handoff(false)
		if _dead or _knocked_out:
			return
		_play_shop_clip(&"ShopIdle", 1.0)
		if not _case_stock.is_empty():
			_refresh_shop_preview()
		return
	super._on_preview_finished(clip)
	_refresh_shop_preview()


func reset_for_round(authored_transform: Transform3D) -> void:
	complete_firearm_handoff(false)
	_clear_grenade_handoff()
	_shop_preview_active = false
	_browse_firearms = false
	_coat_shown = false
	_shown_grenade = -1
	super.reset_for_round(authored_transform)
