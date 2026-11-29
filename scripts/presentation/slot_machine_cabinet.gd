extends Node3D
## Geometry is measured in metres. Local +Z faces the player.

const Reel := preload("res://scripts/presentation/slot_reels.gd")
const SCREEN_SIZE := Vector2i(780, 368)
const SPIN_SPEED := 29.0
const CABINET_LIGHT_LAYER := 1 << 6

var _viewport: SubViewport
var _reels: Array[Control] = []
var _lever: Node3D
var _button: MeshInstance3D
var _bill: MeshInstance3D
var _lamps: StandardMaterial3D
var _audio: AudioStreamPlayer3D
var _click: AudioStreamWAV
var _chime: AudioStreamWAV
var _win: AudioStreamWAV
var _stop_ticks := Vector3i.ZERO
var _animation: Tween
var _win_animation: Tween
var _ratchet_time := 0.0


func _ready() -> void:
	_build_cabinet()
	_build_display()
	_click = _make_audio([165.0], 0.055, 0.32)
	_chime = _make_audio([420.0, 695.0], 0.09, 0.2)
	_win = _make_audio([523.25, 659.25, 783.99, 1046.50], 0.14, 0.28)
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.position = Vector3(0, 1.2, 0.35)
	_audio.unit_size = 1.5
	_audio.max_distance = 12.0
	add_child(_audio)
	set_process(false)


func spin(stops: Vector3i) -> void:
	if _win_animation != null:
		_win_animation.kill()
	_lamps.emission_energy_multiplier = 0.65
	_animation = create_tween().set_parallel()
	for index: int in _reels.size():
		var initial := float(_reels[index].stop)
		var minimum := int(initial) + SlotMachine.STRIP.size()
		var final := minimum + posmod(stops[index] - minimum, SlotMachine.STRIP.size())
		var time := SlotMachine.FIRST_STOP_TIME + index * SlotMachine.REEL_STEP_TIME
		_stop_ticks[index] = final
		_animation.tween_method(_set_reel.bind(index), initial, float(final), time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_animation.tween_callback(_play.bind(_click)).set_delay(time)
	_lever.rotation.x = 0.0
	_button.position.z = 0.488
	_bill.position.z = 0.570
	_bill.show()
	_animation.tween_property(_lever, "rotation:x", 0.80, 0.23).set_trans(Tween.TRANS_QUAD)
	_animation.tween_property(_lever, "rotation:x", 0.0, 0.42).set_delay(0.29).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_animation.tween_property(_button, "position:z", 0.480, 0.075)
	_animation.tween_property(_button, "position:z", 0.488, 0.12).set_delay(0.095)
	_animation.tween_property(_bill, "position:z", 0.486, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_animation.tween_callback(_bill.hide).set_delay(0.23)
	_play(_click)
	_ratchet_time = 0.1
	set_process(true)


func settle(stops: Vector3i, won: bool) -> void:
	set_process(false)
	if _animation != null:
		_animation.kill()
	_lever.rotation.x = 0.0
	_button.position.z = 0.488
	_bill.hide()
	for index: int in _reels.size():
		_set_reel(float(stops[index]), index)
	if won:
		_play(_win)
		_lamps.emission_energy_multiplier = 2.1
		_win_animation = create_tween()
		_win_animation.tween_property(_lamps, "emission_energy_multiplier", 0.65, 1.2)
	else:
		_play(_chime)


func _process(delta: float) -> void:
	_ratchet_time -= delta
	if _ratchet_time <= 0.0 and _reels[0].stop < _stop_ticks.x - 2.5:
		_ratchet_time = 3.0 / SPIN_SPEED
		_play(_click)


func _set_reel(value: float, index: int) -> void:
	_reels[index].stop = value
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _build_display() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "ReelGlass"
	_viewport.disable_3d = true
	_viewport.size = SCREEN_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_viewport)
	var background := ColorRect.new()
	background.color = Color("#231917")
	background.size = Vector2(SCREEN_SIZE)
	_viewport.add_child(background)
	for index: int in 3:
		var window := Control.new()
		window.clip_contents = true
		window.position = Vector2(19 + 252 * index, 23)
		window.size = Vector2(238, 322)
		background.add_child(window)
		var reel := Reel.new()
		reel.size = window.size
		reel.stop = float([11, 0, 2][index])
		window.add_child(reel)
		_reels.append(reel)
	# A small ruby index on every mullion marks the only active payline.
	for x: int in [0, 257, 509, 761]:
		var mark := ColorRect.new()
		mark.color = Color("#e66451")
		mark.position = Vector2(x + 1, 182)
		mark.size = Vector2(16, 4)
		background.add_child(mark)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.657, 0.326)
	var screen_mat := StandardMaterial3D.new()
	screen_mat.albedo_texture = _viewport.get_texture()
	screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var glass := MeshInstance3D.new()
	glass.name = "Display"
	glass.mesh = quad
	glass.material_override = screen_mat
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.position = Vector3(0, 1.333, 0.384)
	add_child(glass)


func _build_cabinet() -> void:
	var enamel := _material(Color("#23363b"), 0.29, 0.22)
	var brass := _material(Color("#d29c53"), 0.82, 0.30)
	var dark := _material(Color("#191b22"), 0.20, 0.45)
	var recess := _material(Color("#0f1015"), 0.14, 0.60)
	var wood := _material(Color("#795142"), 0.11, 0.37)
	var wine := _material(Color("#562a37"), 0.26, 0.29)
	var ruby := _material(Color("#b62d44"), 0.19, 0.20)
	var amber := _material(Color("#fdba60"), 0.16, 0.28)
	_lamps = _material(Color("#ffc881"), 0.08, 0.27)
	_lamps.emission_enabled = true
	_lamps.emission = Color("#ffbb66")
	_lamps.emission_energy_multiplier = 0.65
	_panel("Pedestal", Vector3(0, 0.072, 0.015), Vector3(0.87, 0.143, 0.70), 0.031, dark)
	_panel("PedestalTrim", Vector3(0, 0.131, 0.035), Vector3(0.826, 0.028, 0.648), 0.009, brass)
	_panel("EnamelCabinet", Vector3(0, 0.869, -0.020), Vector3(0.805, 1.552, 0.619), 0.036, enamel)
	for side: float in [-1.0, 1.0]:
		var side_panel := _panel("WalnutCheek", Vector3(side * 0.396, 0.873, -0.009), Vector3(0.55, 1.541, 0.035), 0.016, wood)
		side_panel.rotation.y = side * PI * 0.5
		_panel("VerticalTrim", Vector3(side * 0.362, 0.866, 0.304), Vector3(0.022, 1.454, 0.028), 0.008, brass)
	_panel("MarqueeShell", Vector3(0, 1.654, 0.058), Vector3(0.824, 0.337, 0.468), 0.047, enamel)
	_panel("MarqueeBrass", Vector3(0, 1.659, 0.299), Vector3(0.764, 0.284, 0.074), 0.026, brass)
	_panel("MarqueeEnamel", Vector3(0, 1.659, 0.339), Vector3(0.719, 0.238, 0.040), 0.018, wine)
	_label("LUCKY SEVENS", Vector3(0, 1.684, 0.361), Color("#ffe6a6"), 0.00075, 66)
	_label("3 REELS  /  1 PAYLINE", Vector3(0, 1.610, 0.364), Color("#f5bc72"), 0.00066, 32)
	for x: float in [-0.273, -0.183, -0.091, 0.0, 0.091, 0.183, 0.273]:
		_sphere(Vector3(x, 1.745, 0.360), 0.010, _lamps)
	_panel("ReelHousing", Vector3(0, 1.333, 0.293), Vector3(0.753, 0.435, 0.128), 0.026, dark)
	_panel("ReelFrame", Vector3(0, 1.333, 0.353), Vector3(0.720, 0.395, 0.043), 0.013, brass)
	_panel("ReelGasket", Vector3(0, 1.333, 0.371), Vector3(0.681, 0.354, 0.022), 0.007, recess)
	_panel("ControlDeck", Vector3(0, 0.999, 0.327), Vector3(0.771, 0.194, 0.300), 0.033, enamel)
	_panel("ControlFace", Vector3(0, 0.991, 0.472), Vector3(0.713, 0.142, 0.041), 0.015, dark)
	_panel("Acceptor", Vector3(-0.167, 0.986, 0.492), Vector3(0.242, 0.084, 0.023), 0.008, brass)
	_panel("BillSlot", Vector3(-0.167, 0.985, 0.507), Vector3(0.200, 0.021, 0.018), 0.004, recess)
	_label("BILLS", Vector3(-0.167, 1.026, 0.496), Color("#f3cf94"), 0.00052, 27)
	_bill = _panel("Banknote", Vector3(-0.167, 0.985, 0.570), Vector3(0.162, 0.004, 0.090), 0.002, _material(Color("#9fbc8b"), 0.0, 0.82))
	_bill.hide()
	_button = _panel("SpinButton", Vector3(0.210, 0.990, 0.488), Vector3(0.201, 0.082, 0.033), 0.011, amber)
	_label("SPIN", Vector3(0, 0, 0.017), Color("#2e2424"), 0.00062, 36, _button)
	_panel("ServiceDoor", Vector3(0, 0.570, 0.292), Vector3(0.675, 0.598, 0.037), 0.025, wine)
	_panel("ServiceDoorInset", Vector3(0, 0.622, 0.314), Vector3(0.610, 0.437, 0.022), 0.012, dark)
	_label("◆", Vector3(0, 0.682, 0.329), Color("#dbac65"), 0.0020, 74)
	_cylinder(Vector3(0.253, 0.752, 0.333), 0.020, 0.018, brass, Vector3(PI * 0.5, 0, 0))
	_panel("Keyway", Vector3(0.253, 0.752, 0.344), Vector3(0.004, 0.017, 0.004), 0.001, recess)
	_panel("TrayRim", Vector3(0, 0.398, 0.334), Vector3(0.507, 0.150, 0.087), 0.012, brass)
	_panel("PayoutRecess", Vector3(0, 0.411, 0.379), Vector3(0.455, 0.099, 0.022), 0.008, recess)
	_panel("PayoutLip", Vector3(0, 0.350, 0.396), Vector3(0.505, 0.029, 0.141), 0.006, brass)
	_label("PAYOUT", Vector3(0, 0.297, 0.325), Color("#e8bc80"), 0.00055, 32)
	for x: float in [-0.239, 0.239]:
		for row: int in 4:
			_panel("CoolingSlot", Vector3(x, 0.211 + row * 0.016, 0.302), Vector3(0.087, 0.007, 0.009), 0.002, recess)
	_cylinder(Vector3(0.425, 1.064, 0.055), 0.073, 0.079, brass, Vector3(0, 0, PI * 0.5))
	_lever = Node3D.new()
	_lever.name = "Lever"
	_lever.position = Vector3(0.479, 1.064, 0.055)
	add_child(_lever)
	_cylinder(Vector3(0.029, 0.163, 0.0), 0.017, 0.333, brass, Vector3(0, 0, -0.17), _lever)
	_sphere(Vector3(0.054, 0.348, 0.0), 0.058, ruby, _lever)
	var marquee_light := OmniLight3D.new()
	marquee_light.name = "CabinetLight"
	marquee_light.position = Vector3(0, 1.32, 1.02)
	marquee_light.omni_range = 1.65
	marquee_light.light_energy = 0.58
	marquee_light.light_color = Color("#ffe3ca")
	marquee_light.light_cull_mask = CABINET_LIGHT_LAYER
	add_child(marquee_light)


func _panel(label: String, center: Vector3, dimensions: Vector3, edge: float, material: Material) -> MeshInstance3D:
	var half := dimensions * 0.5
	var bevel := minf(edge, minf(half.z * 0.75, minf(half.x, half.y) * 0.7))
	var profiles: Array[PackedVector3Array] = []
	for z: float in [-half.z, -half.z + bevel, half.z - bevel, half.z]:
		var inset := bevel if is_equal_approx(absf(z), half.z) else 0.0
		var extents := Vector2(half.x - inset, half.y - inset)
		var corner := minf(edge * 1.65, minf(extents.x, extents.y) * 0.73)
		var profile := PackedVector3Array()
		for point: Vector2 in [
			Vector2(-extents.x + corner, -extents.y), Vector2(extents.x - corner, -extents.y),
			Vector2(extents.x, -extents.y + corner), Vector2(extents.x, extents.y - corner),
			Vector2(extents.x - corner, extents.y), Vector2(-extents.x + corner, extents.y),
			Vector2(-extents.x, extents.y - corner), Vector2(-extents.x, -extents.y + corner),
		]:
			profile.append(Vector3(point.x, point.y, z))
		profiles.append(profile)
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(-1)
	for index: int in 8:
		var next := (index + 1) % 8
		_triangle(mesh, Vector3(0, 0, -half.z), profiles[0][index], profiles[0][next])
		_triangle(mesh, Vector3(0, 0, half.z), profiles[3][next], profiles[3][index])
		for side: int in 3:
			var a := profiles[side][index]
			var b := profiles[side + 1][index]
			var c := profiles[side][next]
			var d := profiles[side + 1][next]
			_triangle(mesh, a, b, c)
			_triangle(mesh, b, d, c)
	mesh.generate_normals()
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh.commit()
	node.material_override = material
	node.position = center
	node.layers |= CABINET_LIGHT_LAYER
	add_child(node, true)
	return node


func _triangle(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	mesh.add_vertex(a)
	mesh.add_vertex(b)
	mesh.add_vertex(c)


func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


func _label(value: String, center: Vector3, color: Color, scale_per_pixel: float, text_size: int, parent: Node3D = null) -> void:
	var label := Label3D.new()
	label.text = value
	label.position = center
	label.modulate = color
	label.font_size = text_size
	label.pixel_size = scale_per_pixel
	label.outline_size = 0
	label.double_sided = false
	(self if parent == null else parent).add_child(label)


func _cylinder(center: Vector3, radius: float, length: float, material: Material, euler: Vector3, parent: Node3D = null) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 24
	_shape(mesh, center, material, parent).rotation = euler


func _sphere(center: Vector3, radius: float, material: Material, parent: Node3D = null) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 22
	mesh.rings = 12
	_shape(mesh, center, material, parent)


func _shape(mesh: PrimitiveMesh, center: Vector3, material: Material, parent: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = center
	node.material_override = material
	node.layers |= CABINET_LIGHT_LAYER
	(self if parent == null else parent).add_child(node)
	return node


func _play(stream: AudioStreamWAV) -> void:
	_audio.stream = stream
	_audio.play()


func _make_audio(frequencies: Array[float], duration: float, gain: float) -> AudioStreamWAV:
	const SAMPLE_RATE := 22050
	var frames := int(SAMPLE_RATE * duration)
	var bytes := PackedByteArray()
	bytes.resize(frames * frequencies.size() * 2)
	for note: int in frequencies.size():
		for frame: int in frames:
			var phase := TAU * frequencies[note] * frame / SAMPLE_RATE
			var envelope := minf(float(frame) / 54.0, 1.0) * pow(1.0 - float(frame) / frames, 2.5)
			var sample := sin(phase) * 0.69 + sin(phase * 2.43) * 0.21 + sin(phase * 5.31) * 0.10
			bytes.encode_s16((note * frames + frame) * 2, roundi(32767 * gain * envelope * sample))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = SAMPLE_RATE
	sound.data = bytes
	return sound
