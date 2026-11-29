extends RefCounted
## Local corrections from the saved HK416 Blender pose, relative to the rifle idle clip.

const OFFSETS := {
	&"LeftShoulder": Transform3D(Basis(Quaternion(-0.00622936, 0.05398757, -0.02534186, 0.99820054)), Vector3(0.00151219, 0.00013570, -0.00008261)),
	&"LeftUpperArm": Transform3D(Basis(Quaternion(-0.04542964, -0.00276692, -0.04980162, 0.99772155)), Vector3.ZERO),
	&"LeftLowerArm": Transform3D(Basis(Quaternion(-0.05528098, -0.01501026, 0.10941691, 0.99234402)), Vector3.ZERO),
	&"LeftHand": Transform3D(Basis(Quaternion(0.39695273, 0.63425516, 0.44213408, 0.49463762)), Vector3.ZERO),
	&"LeftThumbMetacarpal": Transform3D(Basis(Quaternion(-0.14469352, 0.09812788, 0.53109218, 0.82908130)), Vector3(-0.00697195, -0.00567083, 0.00695898)),
	&"LeftThumbProximal": Transform3D(Basis(Quaternion(0.02247561, 0.01603221, -0.35151604, 0.93577470)), Vector3.ZERO),
	&"LeftThumbDistal": Transform3D(Basis(Quaternion(-0.03910226, -0.00324789, 0.18651000, 0.98166923)), Vector3.ZERO),
	&"LeftIndexProximal": Transform3D(Basis(Quaternion(0.24649804, -0.02944449, 0.00115356, 0.96869521)), Vector3.ZERO),
	&"LeftIndexIntermediate": Transform3D(Basis(Quaternion(-0.11462718, 0.02802990, 0.00728854, 0.99298631)), Vector3.ZERO),
	&"LeftIndexDistal": Transform3D(Basis(Quaternion(-0.13060855, 0.01912762, 0.02689100, 0.99088466)), Vector3.ZERO),
	&"LeftMiddleProximal": Transform3D(Basis(Quaternion(0.19486362, -0.03721478, -0.01185084, 0.98005244)), Vector3.ZERO),
	&"LeftMiddleIntermediate": Transform3D(Basis(Quaternion(-0.06667593, 0.02105663, 0.00770078, 0.99752275)), Vector3.ZERO),
	&"LeftMiddleDistal": Transform3D(Basis(Quaternion(-0.20021911, 0.03853171, 0.05520964, 0.97743517)), Vector3.ZERO),
	&"LeftRingProximal": Transform3D(Basis(Quaternion(0.11384920, -0.03021486, -0.01311232, 0.99295191)), Vector3.ZERO),
	&"LeftLittleProximal": Transform3D(Basis(Quaternion(0.19993453, -0.07009875, -0.05544238, 0.97572460)), Vector3.ZERO),
	&"RightShoulder": Transform3D(Basis(Quaternion(-0.00622929, -0.05398759, -0.02534187, 0.99820054)), Vector3(0.00150307, -0.00021223, 0.00008264)),
	&"RightUpperArm": Transform3D(Basis(Quaternion(-0.01518630, 0, -0.00671375, 0.99986214)), Vector3.ZERO),
	&"RightLowerArm": Transform3D(Basis(Quaternion(0.04828465, 0, 0.01218545, 0.99875928)), Vector3.ZERO),
	&"RightHand": Transform3D(Basis(Quaternion(-0.00151923, 0.01136774, -0.03334343, 0.99937815)), Vector3.ZERO),
	&"RightThumbMetacarpal": Transform3D(Basis(Quaternion(0.07944362, 0.03249802, -0.04702268, 0.99519920)), Vector3.ZERO),
	&"RightMiddleProximal": Transform3D(Basis(Quaternion(0.17635187, 0.02442469, 0.07195017, 0.98139015)), Vector3.ZERO),
	&"RightRingProximal": Transform3D(Basis(Quaternion(0.17485386, 0.00611856, 0.07656107, 0.98159416)), Vector3.ZERO),
	&"RightLittleProximal": Transform3D(Basis(Quaternion(0.24798161, 0.00483451, 0.18084314, 0.95172344)), Vector3.ZERO),
}

## Finger rotations relative to the rifle idle pose for the angled foregrip.
const ANGLED_FINGERS := {
	&"LeftThumbMetacarpal": Quaternion(-0.14911983, 0, 0.46798310, 0.87106549),
	&"LeftThumbProximal": Quaternion(0.28855679, 0, -0.53759428, 0.79229247),
	&"LeftThumbDistal": Quaternion(0.03816929, 0, -0.21029457, 0.97689268),
	&"LeftIndexProximal": Quaternion(-0.30760025, 0, 0.12684984, 0.94302238),
	&"LeftIndexIntermediate": Quaternion(0.02949091, 0, -0.08616772, 0.99584407),
	&"LeftIndexDistal": Quaternion(-0.03899400, 0, 0.02055395, 0.99902803),
	&"LeftMiddleProximal": Quaternion(-0.12390343, 0, 0.05239388, 0.99091010),
	&"LeftMiddleIntermediate": Quaternion(-0.39179566, 0, -0.19383805, 0.89940145),
	&"LeftMiddleDistal": Quaternion(0.22167208, 0, 0.06204013, 0.97314568),
	&"LeftRingProximal": Quaternion(-0.03440085, 0, -0.03164430, 0.99890701),
	&"LeftRingIntermediate": Quaternion(-0.50005950, 0, -0.10895904, 0.85910909),
	&"LeftRingDistal": Quaternion(0.15810798, 0, 0.06962372, 0.98496416),
	&"LeftLittleProximal": Quaternion(0.11151765, 0, -0.08738956, 0.98991256),
	&"LeftLittleIntermediate": Quaternion(-0.64921554, 0, -0.00715946, 0.76057079),
	&"LeftLittleDistal": Quaternion(0.07815226, 0, -0.00894805, 0.99690128),
}

## Local finger transforms from HK416 - Hand Stop Pose.blend.
const HAND_STOP_FINGERS := {
	&"LeftThumbMetacarpal": Transform3D(Basis(Quaternion(0.00505330, -0.28125958, -0.46853778, 0.83746036)), Vector3(0.00238290, 0.01181570, 0.01013466)),
	&"LeftThumbProximal": Transform3D(Basis(Quaternion(0.02784522, 0.22432059, -0.00879930, 0.97407776)), Vector3(0, 0.05109196, 0)),
	&"LeftThumbDistal": Transform3D(Basis(Quaternion(0.12166414, -0.03585227, -0.04942021, 0.99069173)), Vector3(0, 0.01799966, 0)),
	&"LeftIndexProximal": Transform3D(Basis(Quaternion(-0.29529308, -0.50449920, -0.16954538, 0.79343363)), Vector3(0.02017585, 0.09109099, 0.01452259)),
	&"LeftIndexIntermediate": Transform3D(Basis(Quaternion(-0.28464034, -0.00051421, -0.01638641, 0.95849418)), Vector3(0, 0.02268003, 0)),
	&"LeftIndexDistal": Transform3D(Basis(Quaternion(-0.37833003, 0.00702998, 0.01931425, 0.92544256)), Vector3(0, 0.01728021, 0)),
	&"LeftMiddleProximal": Transform3D(Basis(Quaternion(-0.39527007, -0.63652861, -0.24011093, 0.61720308)), Vector3(0, 0.07921638, 0)),
	&"LeftMiddleIntermediate": Transform3D(Basis(Quaternion(-0.27084379, 0.22362120, 0.09255837, 0.93170282)), Vector3(0, 0.02520027, 0)),
	&"LeftMiddleDistal": Transform3D(Basis(Quaternion(-0.08121744, 0.01865585, 0.05916865, 0.99476367)), Vector3(0, 0.01920013, 0)),
	&"LeftRingProximal": Transform3D(Basis(Quaternion(-0.31012303, -0.69126768, -0.20485853, 0.61968192)), Vector3(0, 0.07597851, -0.01872186)),
	&"LeftRingIntermediate": Transform3D(Basis(Quaternion(-0.50257387, 0.24676926, 0.12791806, 0.81863386)), Vector3(0, 0.02309991, 0)),
	&"LeftRingDistal": Transform3D(Basis(Quaternion(-0.05013210, 0.01447550, 0.06810239, 0.99631285)), Vector3(0, 0.01760001, 0)),
	&"LeftLittleProximal": Transform3D(Basis(Quaternion(-0.28811622, -0.69462493, -0.10439949, 0.65083485)), Vector3(0.00118372, 0.06911576, -0.03834237)),
	&"LeftLittleIntermediate": Transform3D(Basis(Quaternion(-0.55025720, 0.29779961, -0.18486778, 0.75786299)), Vector3(0, 0.01848015, 0)),
	&"LeftLittleDistal": Transform3D(Basis(Quaternion(-0.09307469, -0.00443268, -0.00323115, 0.99564402)), Vector3(0, 0.01407993, 0)),
}

## Support arm frames in weapon space. The wrist is HandStopPose in the model scene.
const HAND_STOP_ARM_FRAMES := {
	&"LeftUpperArm": Transform3D(Basis(Quaternion(-0.27828838, 0.41767982, -0.72785453, 0.46725468)), Vector3(-0.25995578, 0.10135989, 0.13867546)),
	&"LeftLowerArm": Transform3D(
			Vector3(-0.77794097, 0.45104725, -0.43745198),
			Vector3(0.45231845, -0.08124461, -0.88814826),
			Vector3(-0.43613745, -0.88879452, -0.14081348),
			Vector3(-0.15916698, 0.05308714, -0.05674549)),
}

## Joint frames in weapon space for the camera-relative arm mesh.
const ARM_FRAMES := {
	&"LeftUpperArm": Transform3D(Basis(Quaternion(-0.34468944, 0.39733899, -0.74713373, 0.40632759)), Vector3(-0.25995599, 0.09323672, 0.14041225)),
	&"LeftLowerArm": Transform3D(Basis(Quaternion(0.37553296, 0.71330330, -0.58064494, 0.11412644)), Vector3(-0.18493675, 0.01353629, -0.05630575)),
	&"LeftHand": Transform3D(Basis(Quaternion(-0.67458258, -0.03681021, -0.10024618, 0.73043416)), Vector3(-0.04121323, 0.02292434, -0.21602250)),
	&"RightUpperArm": Transform3D(Basis(Quaternion(-0.94399296, -0.27810429, -0.06991977, 0.16323765)), Vector3(0.03006249, 0.10031428, 0.27546466)),
	&"RightLowerArm": Transform3D(Basis(Quaternion(-0.41389666, -0.13688971, 0.36016465, 0.82476190)), Vector3(0.15340053, -0.07798425, 0.21484051)),
	&"RightHand": Transform3D(Basis(Quaternion(-0.70861536, 0.21505336, -0.00910445, 0.67196237)), Vector3(0.04999972, 0.00760004, 0.04680001)),
}
