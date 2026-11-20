class_name ArmsDealerAnimation
extends "res://scripts/presentation/npc_animation_showcase.gd"
## Authored case opening settles into ShopIdle until PackUp is selected.

const PREVIEW_ORDER: Array[StringName] = [
	&"Idle", &"Lookout", &"Beckon", &"Talk", &"CoatFlash", &"ShowPiece",
	&"Haggle", &"HandOver", &"TakeCash", &"Handshake", &"NoDeal", &"HandsUp",
	&"SetUpShop", &"ShopIdle", &"PackUp", &"Walk", &"Run",
]
const GRENADE_RELEASE_TIME := 2.90 # The authored handover starts hiding the prop here.
const HANDOFF_SPEED := 1.55
const CASE_PISTOL := preload("res://assets/weapons/cartoon_pistol/cartoon_pistol.glb")
const CASE_RIFLE := preload("res://assets/weapons/cartoon_ar15/cartoon_ar15.glb")
const CASE_RIFLE_BASIS := Basis(Vector3.FORWARD, Vector3.RIGHT, Vector3.DOWN)
const CASE_PISTOL_BASIS := Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)

var _handoff_mount: BoneAttachment3D
var _original_grenade: MeshInstance3D
var _shop_preview_active: bool = false
var _browse_firearms: bool = false
var _coat_shown: bool = false
var _wanted_grenade: int = -1
var _shown_grenade: int = -1
var _case_stock: Array[Node3D] = []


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
	_original_grenade = find_child("CH_PropGrenade", true, false) as MeshInstance3D


func _process(delta: float) -> void:
	super._process(delta)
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
	_handoff_mount = BoneAttachment3D.new()
	_handoff_mount.name = "GrenadeHandoff"
	_handoff_mount.bone_name = &"PropGrenade"
	skeleton.add_child(_handoff_mount)
	var grenade := GrenadeModel.create(kind)
	if kind != GrenadeModel.Kind.FRAG:
		grenade.rotation.z = PI * 0.5
	_handoff_mount.add_child(grenade)
	if _original_grenade != null:
		_original_grenade.hide()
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


func set_case_stock(kind: PistolWeapon.Kind, available: bool) -> void:
	if not _case_stock.is_empty():
		_case_stock[kind].visible = available


func _clip_name() -> String:
	return String(_animation_player.current_animation).trim_suffix("_runtime")


func _play_shop_clip(clip: StringName, speed: float) -> void:
	_preview_active = true
	_animation_player.play(_prepare_animation(clip), 0.12, speed)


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
	var mount := BoneAttachment3D.new()
	mount.name = "CaseStock"
	mount.bone_name = &"GuitarCase"
	rig.add_child(mount)
	var pistol_model := CASE_PISTOL.instantiate() as Node3D
	for effect: Node3D in pistol_model.find_children("MuzzleFlashFX*", "MeshInstance3D", true, false):
		effect.hide()
	var casing := pistol_model.find_child("ShellCasing", true, false) as Node3D
	if casing != null:
		casing.hide()
	var rifle_model := CASE_RIFLE.instantiate() as Node3D
	_case_stock.assign([pistol_model, rifle_model])
	mount.add_child(pistol_model)
	mount.add_child(rifle_model)
	pistol_model.transform = Transform3D(CASE_PISTOL_BASIS.scaled(Vector3.ONE * 0.90), Vector3(-0.132, -0.423, -0.054))
	rifle_model.transform = Transform3D(CASE_RIFLE_BASIS, Vector3(0.0, -0.14, -0.043))


func _clear_grenade_handoff() -> void:
	if _handoff_mount == null:
		return
	_handoff_mount.hide()
	_handoff_mount.queue_free()
	_handoff_mount = null
	if _original_grenade != null:
		_original_grenade.show()


func _on_preview_finished(clip: StringName) -> void:
	var name_of_clip := String(clip).trim_suffix("_runtime")
	if name_of_clip == "CoatFlash" and _shop_preview_active:
		_coat_shown = true
	if name_of_clip in ["HandOver", "ShowPiece"]:
		_clear_grenade_handoff()
	if name_of_clip == "SetUpShop" and not _dead and not _knocked_out:
		_animation_player.play(_prepare_animation(&"ShopIdle"), 0.15)
		if not _case_stock.is_empty():
			_refresh_shop_preview()
		return
	super._on_preview_finished(clip)
	_refresh_shop_preview()
