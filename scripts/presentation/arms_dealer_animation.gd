extends "res://scripts/presentation/npc_animation_showcase.gd"
## Authored case opening settles into ShopIdle until PackUp is selected.

const PREVIEW_ORDER: Array[StringName] = [
	&"Idle", &"Lookout", &"Beckon", &"Talk", &"CoatFlash", &"ShowPiece",
	&"Haggle", &"HandOver", &"TakeCash", &"Handshake", &"NoDeal", &"HandsUp",
	&"SetUpShop", &"ShopIdle", &"PackUp", &"Walk", &"Run",
]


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


func _on_preview_finished(clip: StringName) -> void:
	if String(clip).trim_suffix("_runtime") == "SetUpShop" and not _dead and not _knocked_out:
		_animation_player.play(_prepare_animation(&"ShopIdle"), 0.15)
		return
	super._on_preview_finished(clip)
