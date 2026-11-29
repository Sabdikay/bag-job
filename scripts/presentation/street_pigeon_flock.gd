class_name StreetPigeonFlock
extends Node3D
## The Street Citizens pack's flock, used at Auirel's west bench.

var birds: Array[Node3D] = []
var _leaving := false
var _mats := {}


func _mat(key: String, c: Color, rough := 0.7) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		_mats[key] = m
	return _mats[key]


func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.scale = scl
	m.rotation = rot
	parent.add_child(m)
	return m


func _make_bird() -> Node3D:
	var b := Node3D.new()
	var tone := randf_range(0.85, 1.15)
	var grey := _mat("grey%d" % int(tone * 10), Color(0.48, 0.50, 0.56) * tone)
	var dark := _mat("dark", Color(0.20, 0.21, 0.25))
	var neck := _mat("neck", Color(0.30, 0.45, 0.40), 0.4)
	var beak := _mat("beak", Color(0.85, 0.55, 0.25))
	var eye := _mat("eye", Color(0.95, 0.55, 0.15), 0.2)
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	var body := Node3D.new()
	body.name = "Body"
	b.add_child(body)
	_part(body, sph, grey, Vector3(0, 0.085, 0), Vector3(0.09, 0.085, 0.15))
	_part(body, sph, dark, Vector3(0, 0.09, -0.085), Vector3(0.06, 0.03, 0.09), Vector3(0.3, 0, 0))     # tail
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.14, 0.06)
	body.add_child(head)
	_part(head, sph, neck, Vector3(0, -0.02, 0), Vector3(0.06, 0.07, 0.06))
	_part(head, sph, grey, Vector3(0, 0.03, 0.012), Vector3(0.05, 0.05, 0.055))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.0
	_part(head, cone, beak, Vector3(0, 0.025, 0.05), Vector3(0.012, 0.03, 0.012), Vector3(PI / 2, 0, 0))
	for s in [-1, 1]:
		_part(head, sph, eye, Vector3(s * 0.022, 0.04, 0.025), Vector3(0.012, 0.012, 0.012))
		var w := Node3D.new()
		w.name = "WingL" if s > 0 else "WingR"
		w.position = Vector3(s * 0.07, 0.11, 0.0)
		body.add_child(w)
		_part(w, sph, grey, Vector3(s * 0.03, 0, -0.01), Vector3(0.07, 0.015, 0.11))
		_part(body, CylinderMesh.new(), beak, Vector3(s * 0.03, 0.02, 0.0), Vector3(0.006, 0.02, 0.006))
	b.set_meta("target", Vector3.ZERO)
	b.set_meta("t", randf() * 2.0)
	b.set_meta("vel", Vector3.ZERO)
	b.set_meta("flying", false)
	return b


func spawn(count: int) -> void:
	for _index: int in count:
		var b := _make_bird()
		add_child(b)
		b.position = Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.0, 1.0))
		b.rotation.y = randf() * TAU
		b.set_meta("target", b.position)
		birds.append(b)
	# they flutter in
	for b in birds:
		b.position.y = 2.5 + randf()
		b.set_meta("flying", true)
		b.set_meta("vel", Vector3(randf_range(-0.5, 0.5), -1.5, randf_range(-0.5, 0.5)))


func leave() -> void:
	_fly_off(global_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)), 1.0)


func scatter(from: Vector3) -> void:
	_fly_off(from, 1.8)


func _fly_off(from: Vector3, power: float) -> void:
	if _leaving:
		return
	_leaving = true
	for b in birds:
		var away := b.global_position - from
		away.y = 0.0
		if away.length() < 0.1:
			away = Vector3(randf() - 0.5, 0, randf() - 0.5)
		b.set_meta("flying", true)
		b.set_meta("vel", away.normalized() * 3.0 * power + Vector3(0, 2.6 * power, 0))
	get_tree().create_timer(4.0).timeout.connect(queue_free)


func _process(dt: float) -> void:
	for b in birds:
		var t: float = b.get_meta("t") + dt
		b.set_meta("t", t)
		var body: Node3D = b.get_node("Body")
		var head: Node3D = body.get_node("Head")
		if b.get_meta("flying"):
			var v: Vector3 = b.get_meta("vel")
			if not _leaving:
				v.y = minf(v.y + 1.2 * dt, -0.4)                  # glide down, slowing, until it lands
				v.x *= 1.0 - 1.5 * dt
				v.z *= 1.0 - 1.5 * dt
				if b.position.y <= 0.0:
					b.position.y = 0.0
					b.set_meta("flying", false)
					v = Vector3.ZERO
			else:
				v.y += 0.6 * dt
			b.set_meta("vel", v)
			b.position += v * dt
			if v.length() > 0.1:
				b.rotation.y = lerp_angle(b.rotation.y, atan2(v.x, v.z), minf(6.0 * dt, 1.0))
			var flap := sin(t * 38.0) * 1.1
			body.get_node("WingL").rotation.z = flap
			body.get_node("WingR").rotation.z = -flap
			head.rotation.x = 0.0
			continue
		body.get_node("WingL").rotation.z = 0.0
		body.get_node("WingR").rotation.z = 0.0
		var tgt: Vector3 = b.get_meta("target")
		var to := tgt - b.position
		to.y = 0.0
		if to.length() < 0.05:
			if randf() < dt * 0.6:
				b.set_meta("target", Vector3(randf_range(-1.4, 1.4), 0, randf_range(-1.1, 1.1)))
			head.rotation.x = 0.9 * maxf(0.0, sin(t * 9.0)) ** 4           # pecking
			body.position.y = 0.0
		else:
			var step := to.normalized() * minf(0.45 * dt, to.length())
			b.position += step
			b.rotation.y = lerp_angle(b.rotation.y, atan2(to.x, to.z), minf(8.0 * dt, 1.0))
			body.position.y = 0.012 * absf(sin(t * 18.0))                    # little hops
			head.position.z = 0.06 + 0.02 * sin(t * 18.0)                     # head bobbing
