extends RefCounted
## Wrist mounts and local-space offsets from the authored AK-103 pose.

const RIGHT_WRIST := Transform3D(Basis(Vector3(0.89464709, -0.30681568, -0.32476257), Vector3(-0.29091772, 0.15162389, -0.94465712), Vector3(0.33907738, 0.93961393, 0.04639176)), Vector3(0.04319536, 0.02611003, 0.09956632))
const LEFT_WRIST := Transform3D(Basis(
	Vector3(-0.136069, 0.989790, 0.042447),
	Vector3(0.964921, 0.142117, -0.220749),
	Vector3(-0.224528, 0.010921, -0.974407)), Vector3(-0.046, 0.053, -0.162))

const OFFSETS: Dictionary[StringName, Transform3D] = {
	&"LeftIndexProximal": Transform3D(Basis.IDENTITY, Vector3(0.00339006, -0.00542744, -0.00613590)),
	&"LeftLittleProximal": Transform3D(Basis.IDENTITY, Vector3(-0.00226519, -0.00342305, -0.01340826)),
	&"LeftMiddleProximal": Transform3D(Basis.IDENTITY, Vector3(0.00349845, -0.00604421, -0.00491726)),
	&"LeftRingProximal": Transform3D(Basis.IDENTITY, Vector3(0.00216269, -0.00378295, -0.00709442)),
	&"LeftThumbMetacarpal": Transform3D(Basis.IDENTITY, Vector3(-0.01509653, -0.00824029, 0.00134341)),
	&"RightLittleIntermediate": Transform3D(Basis(Vector3(0.99189986, -0.10837394, 0.06625517), Vector3(0.12462821, 0.93111941, -0.34276005), Vector3(-0.02454522, 0.34824091, 0.93708367)), Vector3(0.0, 0.0, 0.0)),
	&"RightLittleProximal": Transform3D(Basis.IDENTITY, Vector3(0.00682302, 0.00745242, -0.01130649)),
	&"RightLowerArm": Transform3D(Basis(Vector3(0.99311899, -0.11558550, -0.01883244), Vector3(0.11691625, 0.98781308, 0.10274193), Vector3(0.00672745, -0.10423678, 0.99452976)), Vector3(0.0, 0.0, 0.0)),
	&"RightMiddleIntermediate": Transform3D(Basis(Vector3(0.99996295, 0.00651638, -0.00562399), Vector3(-0.00725439, 0.98967586, -0.14314000), Vector3(0.00463318, 0.14317549, 0.98968647)), Vector3(0.0, 0.0, 0.0)),
	&"RightMiddleProximal": Transform3D(Basis(Vector3(0.99874122, -0.04307308, 0.02570364), Vector3(0.04721084, 0.98033172, -0.19162684), Vector3(-0.01694414, 0.19259912, 0.98113122)), Vector3(0.00001371, 0.00465281, -0.00490911)),
	&"RightRingIntermediate": Transform3D(Basis(Vector3(0.99828884, -0.05814932, -0.00616763), Vector3(0.03809479, 0.72674413, -0.68585112), Vector3(0.04436407, 0.68444257, 0.72771574)), Vector3(0.0, 0.0, 0.0)),
	&"RightRingProximal": Transform3D(Basis.IDENTITY, Vector3(0.00255989, 0.00775833, -0.00915669)),
	&"RightThumbMetacarpal": Transform3D(Basis(Vector3(0.97507830, -0.19690680, 0.10222534), Vector3(0.21533898, 0.95086353, -0.22245827), Vector3(-0.05339880, 0.23892733, 0.96956810)), Vector3(0.0, 0.0, 0.0)),
	&"RightThumbProximal": Transform3D(Basis(Vector3(0.92626327, -0.37152907, -0.06326533), Vector3(0.37537891, 0.92444249, 0.06705780), Vector3(0.03357124, -0.08586165, 0.99574131)), Vector3(0.0, 0.0, 0.0)),
}
