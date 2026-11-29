extends PistolAction
## Muzzle flash and empty-magazine reload used by the animated sidearms.

@onready var _flash: AR15MuzzleFlash = $Muzzle/Flash/Burst


func _ready() -> void:
	super._ready()
	fired.connect(_on_flash)


func reset_state() -> void:
	super.reset_state()
	anim.advance(0.0)
	_flash.clear()


func _get_reload_clip() -> StringName:
	return &"ReloadEmpty" if ammo == 0 and anim.has_animation(&"ReloadEmpty") else &"Reload"


func _on_flash(_muzzle: Transform3D) -> void:
	_flash.burst()
