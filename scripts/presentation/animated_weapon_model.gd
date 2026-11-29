class_name AnimatedWeaponModel
extends Node3D

var view_pose := Transform3D.IDENTITY


func get_body_pose() -> Transform3D:
	return Transform3D.IDENTITY.interpolate_with(view_pose, 0.64)


func get_support_pose() -> Transform3D:
	return ($LeftHandGrip as Marker3D).transform
