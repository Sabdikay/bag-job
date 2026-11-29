extends Node3D

@onready var _stock_magazine: Node3D = $"../Model/Magazine"
@onready var follower: Node3D = _stock_magazine.get_node(^"Follower")


func _ready() -> void:
	var pivot := $"../Model/MagazinePivot" as Node3D
	pivot.transform = _stock_magazine.transform
	follower.reparent(pivot, false)
	_stock_magazine.reparent(pivot, false)
	_stock_magazine.transform = Transform3D.IDENTITY


func set_round_count(count: int) -> void:
	follower.visible = count > 0
