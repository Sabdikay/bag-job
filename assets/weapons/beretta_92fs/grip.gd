extends RefCounted
## Bone-local corrections from the keyed CoolGuy stance in Blender.

const SUPPORT_OFFSETS := {
	"LeftLowerArm": Vector3(-0.0003867, -0.0059596, -0.0033431),
	"LeftHand": Vector3(0.0009837, 0.0017655, 0.0051573),
}

const FINGER_OFFSETS := {
	"LeftThumbProximal": Transform3D(
		Basis(Quaternion(0.0919544, -0.0723090, -0.0037147, 0.9931274)), Vector3.ZERO),
	"LeftThumbDistal": Transform3D(
		Basis(Quaternion(-0.0418984, 0.0829550, 0.0067508, 0.9956492)), Vector3.ZERO),
	"RightIndexProximal": Transform3D(
		Basis(Quaternion(-0.0866701, 0.1262143, 0.1565500, 0.9757307)),
		Vector3(-0.0065364, -0.0019057, -0.0014577)),
}
