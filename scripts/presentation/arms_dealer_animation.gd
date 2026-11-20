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

var _handoff_mount: BoneAttachment3D
var _original_grenade: MeshInstance3D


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


func begin_grenade_handoff(kind: int) -> bool:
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
	_preview_active = true
	_animation_player.play(_prepare_animation(&"HandOver"), 0.12, HANDOFF_SPEED)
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


func _clear_grenade_handoff() -> void:
	if _handoff_mount == null:
		return
	_handoff_mount.hide()
	_handoff_mount.queue_free()
	_handoff_mount = null
	if _original_grenade != null:
		_original_grenade.show()


func _on_preview_finished(clip: StringName) -> void:
	if String(clip).trim_suffix("_runtime") == "HandOver":
		_clear_grenade_handoff()
	if String(clip).trim_suffix("_runtime") == "SetUpShop" and not _dead and not _knocked_out:
		_animation_player.play(_prepare_animation(&"ShopIdle"), 0.15)
		return
	super._on_preview_finished(clip)
