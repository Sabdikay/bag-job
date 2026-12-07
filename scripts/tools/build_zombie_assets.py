"""Procedural glTF 2.0 (.glb) asset builder for BAG JOB Glock attachments and Zombie Mode props."""
from __future__ import annotations

import json
import math
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _srgb_to_linear(channel: float) -> float:
	if channel <= 0.04045:
		return channel / 12.92
	return ((channel + 0.055) / 1.055) ** 2.4


class GlbBuilder:
	"""Accumulates named meshes, multi-material triangle surfaces, and hierarchy into a binary GLB."""

	def __init__(self, generator: str) -> None:
		self.generator = generator
		self.materials: list[dict] = []
		self.nodes: list[dict] = []
		self.root_nodes: list[int] = []
		self.meshes_meta: list[tuple[int, dict[int, dict]]] = []

	def add_material(
		self,
		name: str,
		rgb: tuple[float, float, float],
		metallic: float = 0.0,
		roughness: float = 0.65,
		emissive: tuple[float, float, float] | None = None,
		alpha: float = 1.0,
	) -> int:
		pbr: dict = {
			"baseColorFactor": [_srgb_to_linear(rgb[0]), _srgb_to_linear(rgb[1]), _srgb_to_linear(rgb[2]), alpha],
			"metallicFactor": metallic,
			"roughnessFactor": roughness,
		}
		mat: dict = {"name": name, "pbrMetallicRoughness": pbr}
		if emissive is not None:
			mat["emissiveFactor"] = list(emissive)
		if alpha < 0.999:
			mat["alphaMode"] = "BLEND"
		self.materials.append(mat)
		return len(self.materials) - 1

	def add_node(self, name: str, translation: tuple[float, float, float] = (0.0, 0.0, 0.0), parent: int | None = None) -> int:
		node: dict = {"name": name}
		if translation != (0.0, 0.0, 0.0):
			node["translation"] = list(translation)
		idx = len(self.nodes)
		self.nodes.append(node)
		if parent is None:
			self.root_nodes.append(idx)
		else:
			self.nodes[parent].setdefault("children", []).append(idx)
		return idx

	def add_mesh_node(self, name: str, translation: tuple[float, float, float] = (0.0, 0.0, 0.0), parent: int | None = None) -> tuple[int, dict[int, dict]]:
		node_idx = self.add_node(name, translation, parent)
		surfaces: dict[int, dict] = {}
		self.meshes_meta.append((node_idx, surfaces))
		return node_idx, surfaces

	@staticmethod
	def _sub(a: tuple[float, float, float], b: tuple[float, float, float]) -> tuple[float, float, float]:
		return (a[0] - b[0], a[1] - b[1], a[2] - b[2])

	@staticmethod
	def _cross(a: tuple[float, float, float], b: tuple[float, float, float]) -> tuple[float, float, float]:
		return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])

	@staticmethod
	def _norm(v: tuple[float, float, float]) -> tuple[float, float, float]:
		l = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
		if l < 1e-10:
			return (0.0, 1.0, 0.0)
		return (v[0] / l, v[1] / l, v[2] / l)

	def add_tri(
		self,
		surfaces: dict[int, dict],
		mat: int,
		a: tuple[float, float, float],
		b: tuple[float, float, float],
		c: tuple[float, float, float],
		nrm: tuple[float, float, float] | None = None,
	) -> None:
		ab = self._sub(b, a)
		ac = self._sub(c, a)
		face_n = self._cross(ab, ac)
		if face_n[0] * face_n[0] + face_n[1] * face_n[1] + face_n[2] * face_n[2] < 1e-16:
			return
		normal = self._norm(face_n) if nrm is None else nrm
		surf = surfaces.setdefault(mat, {"pos": [], "nrm": []})
		for pt in (a, b, c):
			surf["pos"].extend(pt)
			surf["nrm"].extend(normal)

	def add_quad(
		self,
		surfaces: dict[int, dict],
		mat: int,
		a: tuple[float, float, float],
		b: tuple[float, float, float],
		c: tuple[float, float, float],
		d: tuple[float, float, float],
	) -> None:
		self.add_tri(surfaces, mat, a, b, c)
		self.add_tri(surfaces, mat, a, c, d)

	def add_box(
		self,
		surfaces: dict[int, dict],
		mat: int,
		center: tuple[float, float, float],
		size: tuple[float, float, float],
		rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
		chamfer: float = 0.0,
	) -> None:
		hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
		if chamfer > 0.0:
			c = min(chamfer, hx * 0.4, hy * 0.4, hz * 0.4)
			self._add_beveled_prism(surfaces, mat, center, hx, hy, hz, c, rot_euler)
			return
		pts = [
			(-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz),
			(-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz),
		]
		pts = [self._xform(p, center, rot_euler) for p in pts]
		faces = [
			(0, 3, 2, 1),  # -Z
			(4, 5, 6, 7),  # +Z
			(0, 1, 5, 4),  # -Y
			(3, 7, 6, 2),  # +Y
			(0, 4, 7, 3),  # -X
			(1, 2, 6, 5),  # +X
		]
		for i0, i1, i2, i3 in faces:
			self.add_quad(surfaces, mat, pts[i0], pts[i1], pts[i2], pts[i3])

	def _add_beveled_prism(
		self,
		surfaces: dict[int, dict],
		mat: int,
		center: tuple[float, float, float],
		hx: float,
		hy: float,
		hz: float,
		c: float,
		rot: tuple[float, float, float],
	) -> None:
		# Extrude an 8-point chamfered XY profile along Z with beveled front/back caps.
		ix, iy = hx - c, hy - c
		outer = [(-ix, -hy), (ix, -hy), (hx, -iy), (hx, iy), (ix, hy), (-ix, hy), (-hx, iy), (-hx, -iy)]
		inner = [(x * (hx - c) / max(hx, 1e-5), y * (hy - c) / max(hy, 1e-5)) for x, y in outer]
		rings = [
			[(p[0], p[1], -hz) for p in inner],
			[(p[0], p[1], -hz + c) for p in outer],
			[(p[0], p[1], hz - c) for p in outer],
			[(p[0], p[1], hz) for p in inner],
		]
		rings_t = [[self._xform(p, center, rot) for p in r] for r in rings]
		n = len(outer)
		for ri in range(len(rings_t) - 1):
			r0, r1 = rings_t[ri], rings_t[ri + 1]
			for i in range(n):
				j = (i + 1) % n
				self.add_quad(surfaces, mat, r0[i], r1[i], r1[j], r0[j])
		back_c = self._xform((0.0, 0.0, -hz), center, rot)
		front_c = self._xform((0.0, 0.0, hz), center, rot)
		for i in range(n):
			j = (i + 1) % n
			self.add_tri(surfaces, mat, back_c, rings_t[0][j], rings_t[0][i])
			self.add_tri(surfaces, mat, front_c, rings_t[-1][i], rings_t[-1][j])

	def add_loft(
		self,
		surfaces: dict[int, dict],
		mat: int,
		p0: tuple[float, float, float],
		p1: tuple[float, float, float],
		r0: float,
		r1: float | None = None,
		sides: int = 16,
		cap_start: bool = True,
		cap_end: bool = True,
		smooth: bool = True,
	) -> None:
		if r1 is None:
			r1 = r0
		axis = self._sub(p1, p0)
		length = math.sqrt(axis[0] ** 2 + axis[1] ** 2 + axis[2] ** 2)
		if length < 1e-7:
			return
		ax = (axis[0] / length, axis[1] / length, axis[2] / length)
		ref = (0.0, 1.0, 0.0) if abs(ax[1]) < 0.92 else (1.0, 0.0, 0.0)
		u = self._norm(self._cross(ref, ax))
		v = self._norm(self._cross(ax, u))
		ring0: list[tuple[float, float, float]] = []
		ring1: list[tuple[float, float, float]] = []
		dirs: list[tuple[float, float, float]] = []
		for i in range(sides):
			ang = i * math.tau / sides
			ca, sa = math.cos(ang), math.sin(ang)
			d = (u[0] * ca + v[0] * sa, u[1] * ca + v[1] * sa, u[2] * ca + v[2] * sa)
			dirs.append(d)
			ring0.append((p0[0] + d[0] * r0, p0[1] + d[1] * r0, p0[2] + d[2] * r0))
			ring1.append((p1[0] + d[0] * r1, p1[1] + d[1] * r1, p1[2] + d[2] * r1))
		for i in range(sides):
			j = (i + 1) % sides
			if smooth:
				surf = surfaces.setdefault(mat, {"pos": [], "nrm": []})
				ni, nj = dirs[i], dirs[j]
				for pt, nrm in ((ring0[i], ni), (ring0[j], nj), (ring1[j], nj), (ring0[i], ni), (ring1[j], nj), (ring1[i], ni)):
					surf["pos"].extend(pt)
					surf["nrm"].extend(nrm)
			else:
				self.add_quad(surfaces, mat, ring0[i], ring0[j], ring1[j], ring1[i])
		if cap_start and r0 > 1e-6:
			for i in range(sides):
				j = (i + 1) % sides
				self.add_tri(surfaces, mat, p0, ring0[j], ring0[i])
		if cap_end and r1 > 1e-6:
			for i in range(sides):
				j = (i + 1) % sides
				self.add_tri(surfaces, mat, p1, ring1[i], ring1[j])

	def add_collar_profile(
		self,
		surfaces: dict[int, dict],
		mat: int,
		axis_dir: tuple[float, float, float],
		origin: tuple[float, float, float],
		profile: list[tuple[float, float]],
		sides: int = 24,
		smooth: bool = True,
	) -> None:
		ax = self._norm(axis_dir)
		ref = (0.0, 1.0, 0.0) if abs(ax[1]) < 0.92 else (1.0, 0.0, 0.0)
		u = self._norm(self._cross(ref, ax))
		v = self._norm(self._cross(ax, u))
		rings: list[list[tuple[float, float, float]]] = []
		for radius, along in profile:
			center = (origin[0] + ax[0] * along, origin[1] + ax[1] * along, origin[2] + ax[2] * along)
			ring: list[tuple[float, float, float]] = []
			for i in range(sides):
				ang = i * math.tau / sides
				ca, sa = math.cos(ang), math.sin(ang)
				ring.append((
					center[0] + (u[0] * ca + v[0] * sa) * radius,
					center[1] + (u[1] * ca + v[1] * sa) * radius,
					center[2] + (u[2] * ca + v[2] * sa) * radius,
				))
			rings.append(ring)
		for r_idx in range(len(rings) - 1):
			r0, r1 = rings[r_idx], rings[r_idx + 1]
			for i in range(sides):
				j = (i + 1) % sides
				if smooth:
					self.add_quad(surfaces, mat, r0[i], r0[j], r1[j], r1[i])
				else:
					self.add_quad(surfaces, mat, r0[i], r0[j], r1[j], r1[i])

	@staticmethod
	def _xform(
		p: tuple[float, float, float],
		offset: tuple[float, float, float],
		rot_euler: tuple[float, float, float],
	) -> tuple[float, float, float]:
		x, y, z = p
		rx, ry, rz = rot_euler
		if rx:
			c, s = math.cos(rx), math.sin(rx)
			y, z = y * c - z * s, y * s + z * c
		if ry:
			c, s = math.cos(ry), math.sin(ry)
			x, z = x * c + z * s, -x * s + z * c
		if rz:
			c, s = math.cos(rz), math.sin(rz)
			x, y = x * c - y * s, x * s + y * c
		return (x + offset[0], y + offset[1], z + offset[2])

	def write_glb(self, path: Path) -> None:
		path.parent.mkdir(parents=True, exist_ok=True)
		bin_chunks = bytearray()
		buffer_views: list[dict] = []
		accessors: list[dict] = []
		meshes: list[dict] = []

		for node_idx, surfaces in self.meshes_meta:
			if not surfaces:
				continue
			primitives: list[dict] = []
			for mat_idx, surf in surfaces.items():
				pos = surf["pos"]
				nrm = surf["nrm"]
				count = len(pos) // 3
				if count == 0:
					continue
				min_v = [min(pos[i::3]) for i in range(3)]
				max_v = [max(pos[i::3]) for i in range(3)]

				pos_offset = len(bin_chunks)
				bin_chunks.extend(struct.pack(f"<{len(pos)}f", *pos))
				while len(bin_chunks) % 4 != 0:
					bin_chunks.append(0)
				bv_pos = len(buffer_views)
				buffer_views.append({"buffer": 0, "byteOffset": pos_offset, "byteLength": len(pos) * 4, "target": 34962})
				acc_pos = len(accessors)
				accessors.append({
					"bufferView": bv_pos,
					"componentType": 5126,
					"count": count,
					"type": "VEC3",
					"min": min_v,
					"max": max_v,
				})

				nrm_offset = len(bin_chunks)
				bin_chunks.extend(struct.pack(f"<{len(nrm)}f", *nrm))
				while len(bin_chunks) % 4 != 0:
					bin_chunks.append(0)
				bv_nrm = len(buffer_views)
				buffer_views.append({"buffer": 0, "byteOffset": nrm_offset, "byteLength": len(nrm) * 4, "target": 34962})
				acc_nrm = len(accessors)
				accessors.append({
					"bufferView": bv_nrm,
					"componentType": 5126,
					"count": count,
					"type": "VEC3",
				})

				primitives.append({
					"attributes": {"POSITION": acc_pos, "NORMAL": acc_nrm},
					"material": mat_idx,
				})
			if primitives:
				mesh_idx = len(meshes)
				meshes.append({"name": self.nodes[node_idx]["name"], "primitives": primitives})
				self.nodes[node_idx]["mesh"] = mesh_idx

		gltf = {
			"asset": {"version": "2.0", "generator": self.generator},
			"scene": 0,
			"scenes": [{"nodes": self.root_nodes}],
			"nodes": self.nodes,
			"meshes": meshes,
			"materials": self.materials,
			"buffers": [{"byteLength": len(bin_chunks)}],
			"bufferViews": buffer_views,
			"accessors": accessors,
		}
		json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
		while len(json_bytes) % 4 != 0:
			json_bytes += b" "
		while len(bin_chunks) % 4 != 0:
			bin_chunks.append(0)

		total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_chunks)
		with open(path, "wb") as f:
			f.write(struct.pack("<III", 0x46546C67, 2, total_len))
			f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
			f.write(json_bytes)
			f.write(struct.pack("<II", len(bin_chunks), 0x004E4942))
			f.write(bin_chunks)


def build_glock_flashlight() -> None:
	g = GlbBuilder("BagJob Glock Tactical Light")
	body = g.add_material("Matte polymer chassis", (0.09, 0.10, 0.11), metallic=0.10, roughness=0.72)
	gunmetal = g.add_material("Satin gunmetal clamp", (0.19, 0.21, 0.23), metallic=0.78, roughness=0.38)
	brass = g.add_material("Brass contact hardware", (0.78, 0.56, 0.22), metallic=0.85, roughness=0.34)
	orange = g.add_material("Glock orange paddle", (0.93, 0.36, 0.08), metallic=0.04, roughness=0.52)
	chrome = g.add_material("Reflector bowl", (0.72, 0.76, 0.82), metallic=0.92, roughness=0.18)
	lens = g.add_material("Frosted emitter", (0.85, 0.94, 1.0), metallic=0.05, roughness=0.22, emissive=(0.65, 0.82, 0.98))

	_, s = g.add_mesh_node("GlockFlashlightHousing")
	# Saddle clamping onto CartoonPistol's dust cover (y = 0 at mount, sits up to +0.008)
	g.add_box(s, gunmetal, (0.0, 0.0005, 0.0), (0.036, 0.011, 0.040), chamfer=0.002)
	g.add_box(s, gunmetal, (-0.0175, 0.006, 0.0), (0.005, 0.012, 0.034), chamfer=0.001)
	g.add_box(s, gunmetal, (0.0175, 0.006, 0.0), (0.005, 0.012, 0.034), chamfer=0.001)
	g.add_loft(s, brass, (-0.021, 0.005, -0.006), (0.021, 0.005, -0.006), 0.0028, sides=12)

	# Chunky boxy-rounded polymer weaponlight body
	g.add_box(s, body, (0.0, -0.013, 0.002), (0.031, 0.022, 0.044), chamfer=0.004)
	# Rear ambidextrous Glock-orange toggle paddles
	for side in (-1.0, 1.0):
		g.add_box(s, body, (side * 0.0145, -0.011, 0.027), (0.006, 0.012, 0.012), chamfer=0.0015)
		g.add_box(s, orange, (side * 0.016, -0.011, 0.033), (0.005, 0.010, 0.008), rot_euler=(0.0, side * 0.18, 0.0), chamfer=0.001)
	g.add_loft(s, brass, (0.0, -0.013, 0.023), (0.0, -0.013, 0.027), 0.007, sides=16)

	# Forward beveled flashlight bezel, inner reflector & bright LED lens
	g.add_collar_profile(s, gunmetal, (0.0, 0.0, -1.0), (0.0, -0.013, -0.016), [
		(0.0125, 0.0),
		(0.0155, 0.004),
		(0.0155, 0.022),
		(0.0140, 0.026),
		(0.0112, 0.025),
		(0.0105, 0.018),
	], sides=24)
	g.add_collar_profile(s, chrome, (0.0, 0.0, -1.0), (0.0, -0.013, -0.016), [
		(0.0105, 0.018),
		(0.0112, 0.025),
		(0.0050, 0.013),
	], sides=20)
	g.add_loft(s, lens, (0.0, -0.013, -0.028), (0.0, -0.013, -0.032), 0.0065, sides=18)

	g.write_glb(ROOT / "assets/weapons/cartoon_pistol/glock_flashlight.glb")


def build_glock_suppressor() -> None:
	g = GlbBuilder("BagJob Glock Tactical Suppressor")
	tube = g.add_material("Satin black suppressor", (0.08, 0.09, 0.10), metallic=0.68, roughness=0.42)
	collar = g.add_material("Knurled gunmetal collar", (0.20, 0.22, 0.24), metallic=0.80, roughness=0.36)
	orange = g.add_material("Orange index ring", (0.93, 0.36, 0.08), metallic=0.05, roughness=0.48)
	bore = g.add_material("Dark bore", (0.015, 0.015, 0.018), metallic=0.2, roughness=0.8)

	_, s = g.add_mesh_node("GlockSuppressor")
	# Extending along -Z from muzzle attachment (0,0,0) -> (0,0,-0.155)
	g.add_collar_profile(s, collar, (0.0, 0.0, -1.0), (0.0, 0.0, 0.0), [
		(0.0095, 0.0), (0.0145, 0.005), (0.0145, 0.020), (0.0155, 0.022),
	], sides=20)
	g.add_collar_profile(s, orange, (0.0, 0.0, -1.0), (0.0, 0.0, -0.022), [
		(0.0156, 0.0), (0.0156, 0.004),
	], sides=20)
	g.add_collar_profile(s, tube, (0.0, 0.0, -1.0), (0.0, 0.0, -0.026), [
		(0.0155, 0.0), (0.0165, 0.003), (0.0165, 0.118), (0.0140, 0.126), (0.0060, 0.126),
	], sides=24)
	g.add_loft(s, bore, (0.0, 0.0, -0.145), (0.0, 0.0, -0.153), 0.0055, sides=16)

	g.write_glb(ROOT / "assets/weapons/cartoon_pistol/glock_suppressor.glb")


def build_zombie_riot_helmet() -> None:
	g = GlbBuilder("BagJob Zombie Riot Helmet")
	shell = g.add_material("Charcoal riot shell", (0.14, 0.16, 0.15), metallic=0.22, roughness=0.58)
	trim = g.add_material("Rubber edge trim", (0.05, 0.05, 0.055), metallic=0.05, roughness=0.82)
	amber = g.add_material("Biohazard warning stripe", (0.88, 0.56, 0.14), metallic=0.08, roughness=0.55)
	visor = g.add_material("Cracked tactical visor", (0.55, 0.42, 0.22), metallic=0.15, roughness=0.18, alpha=0.55)
	blood = g.add_material("Dried splatter", (0.34, 0.05, 0.04), metallic=0.02, roughness=0.68)

	# Head local origin sits around neck/base of bean-head; crown center is near +0.24..0.38
	_, s = g.add_mesh_node("ZombieRiotHelmet")
	# Armored bean-cap shell domes stacked cleanly to hug 0.135m x 0.125m head
	dome_steps = [
		(0.158, 0.148, 0.18),
		(0.162, 0.152, 0.25),
		(0.154, 0.145, 0.31),
		(0.128, 0.120, 0.36),
		(0.082, 0.078, 0.395),
		(0.025, 0.024, 0.408),
	]
	sides = 20
	rings: list[list[tuple[float, float, float]]] = []
	for rx, rz, y in dome_steps:
		ring = []
		for i in range(sides):
			ang = i * math.tau / sides
			# Leave front face arch slightly open below y=0.28 for visor
			zz = rz * math.sin(ang)
			if y < 0.28 and zz > 0.07:
				zz = 0.065
			ring.append((rx * math.cos(ang), y, zz))
		rings.append(ring)
	for ri in range(len(rings) - 1):
		r0, r1 = rings[ri], rings[ri + 1]
		for i in range(sides):
			j = (i + 1) % sides
			g.add_quad(s, shell, r0[i], r1[i], r1[j], r0[j])
	top_pt = (0.0, 0.41, 0.0)
	for i in range(sides):
		j = (i + 1) % sides
		g.add_tri(s, shell, rings[-1][i], top_pt, rings[-1][j])

	# Thick brow brim, ear pods, hazard center crest & bloodstain patch
	g.add_box(s, trim, (0.0, 0.285, 0.122), (0.25, 0.026, 0.06), rot_euler=(-0.15, 0.0, 0.0), chamfer=0.008)
	g.add_box(s, amber, (0.0, 0.36, 0.045), (0.034, 0.055, 0.15), rot_euler=(-0.35, 0.0, 0.0), chamfer=0.004)
	g.add_box(s, trim, (-0.156, 0.19, -0.01), (0.028, 0.095, 0.085), chamfer=0.006)
	g.add_box(s, trim, (0.156, 0.19, -0.01), (0.028, 0.095, 0.085), chamfer=0.006)
	g.add_box(s, blood, (0.07, 0.31, 0.095), (0.085, 0.065, 0.04), rot_euler=(0.1, 0.4, -0.2), chamfer=0.005)
	# Askew cracked polycarbonate visor hanging over front face (+Z is forward in humanoid head pose)
	g.add_box(s, visor, (0.006, 0.195, 0.142), (0.23, 0.135, 0.014), rot_euler=(0.06, 0.02, -0.09), chamfer=0.003)

	g.write_glb(ROOT / "assets/props/zombie_mode/zombie_riot_helmet.glb")


def build_barricade() -> None:
	g = GlbBuilder("BagJob Quarantine Barricade")
	wood_a = g.add_material("Weathered pine", (0.43, 0.31, 0.20), metallic=0.02, roughness=0.88)
	wood_b = g.add_material("Dark charred timber", (0.28, 0.21, 0.14), metallic=0.02, roughness=0.90)
	iron = g.add_material("Rusted iron brackets", (0.18, 0.16, 0.15), metallic=0.72, roughness=0.58)
	amber = g.add_material("Hazard caution paint", (0.86, 0.56, 0.12), metallic=0.05, roughness=0.60)
	charcoal = g.add_material("Caution dark stripe", (0.08, 0.08, 0.09), metallic=0.05, roughness=0.75)

	_, frame_s = g.add_mesh_node("Frame")
	# Heavy floor base shoes + twin side posts + diagonal braces
	for side in (-1.0, 1.0):
		g.add_box(frame_s, wood_b, (side * 1.12, 0.07, 0.0), (0.16, 0.14, 0.68), chamfer=0.015)
		g.add_box(frame_s, wood_b, (side * 1.12, 0.88, 0.0), (0.14, 1.62, 0.14), chamfer=0.015)
		g.add_box(frame_s, iron, (side * 1.12, 0.16, 0.0), (0.155, 0.08, 0.155), chamfer=0.005)
		g.add_box(frame_s, amber, (side * 1.12, 1.54, 0.0), (0.146, 0.11, 0.146), chamfer=0.005)
		g.add_box(frame_s, charcoal, (side * 1.12, 1.41, 0.0), (0.146, 0.09, 0.146), chamfer=0.005)
		g.add_box(frame_s, wood_a, (side * 1.10, 0.52, -0.18), (0.09, 0.88, 0.09), rot_euler=(0.48, 0.0, 0.0), chamfer=0.008)

	# 4 individually toggleable cross-planks (bottom to top)
	plank_configs = [
		("Plank1", 0.34, 0.03, wood_a),
		("Plank2", 0.66, -0.025, wood_b),
		("Plank3", 1.00, 0.022, wood_a),
		("Plank4", 1.34, -0.035, wood_b),
	]
	for pname, py, roll, wmat in plank_configs:
		_, ps = g.add_mesh_node(pname)
		g.add_box(ps, wmat, (0.0, py, 0.09), (2.46, 0.19, 0.055), rot_euler=(0.0, 0.0, roll), chamfer=0.008)
		for side in (-1.0, 1.0):
			g.add_loft(ps, iron, (side * 1.12, py, 0.04), (side * 1.12, py, 0.125), 0.014, sides=8)

	g.write_glb(ROOT / "assets/props/zombie_mode/barricade.glb")


def build_armory_crate() -> None:
	g = GlbBuilder("BagJob Tactical Armory Crate")
	body = g.add_material("Charcoal polymer case", (0.11, 0.13, 0.14), metallic=0.14, roughness=0.68)
	steel = g.add_material("Reinforced steel ribs", (0.24, 0.26, 0.28), metallic=0.72, roughness=0.44)
	amber = g.add_material("Hazard amber stencil", (0.90, 0.55, 0.16), metallic=0.12, roughness=0.48)
	mint = g.add_material("Extraction mint status", (0.24, 0.88, 0.60), metallic=0.05, roughness=0.28, emissive=(0.16, 0.72, 0.45))

	_, s = g.add_mesh_node("ArmoryCrate")
	# Skids / feet
	for x in (-0.48, 0.48):
		g.add_box(s, steel, (x, 0.04, 0.0), (0.16, 0.08, 0.62), chamfer=0.01)
	# Main rugged case hull + ribbed reinforcement bands
	g.add_box(s, body, (0.0, 0.34, 0.0), (1.28, 0.52, 0.66), chamfer=0.025)
	for x in (-0.54, 0.0, 0.54):
		g.add_box(s, steel, (x, 0.34, 0.0), (0.09, 0.54, 0.68), chamfer=0.012)
	# Hinged lid & front clasps
	g.add_box(s, body, (0.0, 0.64, 0.0), (1.30, 0.14, 0.68), chamfer=0.025)
	for x in (-0.36, 0.36):
		g.add_box(s, amber, (x, 0.56, 0.345), (0.11, 0.12, 0.03), chamfer=0.005)
	# Front placard & status strip + side carry handles
	g.add_box(s, amber, (0.0, 0.36, 0.335), (0.36, 0.16, 0.02), chamfer=0.004)
	g.add_box(s, mint, (0.0, 0.50, 0.34), (0.24, 0.028, 0.016), chamfer=0.003)
	for side in (-1.0, 1.0):
		g.add_loft(s, steel, (side * 0.66, 0.42, -0.14), (side * 0.66, 0.42, 0.14), 0.018, sides=10)

	g.write_glb(ROOT / "assets/props/zombie_mode/armory_crate.glb")


def build_floodlight_tower() -> None:
	g = GlbBuilder("BagJob Industrial Floodlight Tower")
	yellow = g.add_material("Safety yellow steel", (0.86, 0.62, 0.12), metallic=0.35, roughness=0.48)
	dark = g.add_material("Matte iron yoke", (0.10, 0.11, 0.12), metallic=0.65, roughness=0.52)
	chrome = g.add_material("Lamp reflector", (0.76, 0.78, 0.80), metallic=0.90, roughness=0.22)
	glow = g.add_material("Halogen emitter", (1.0, 0.94, 0.80), metallic=0.0, roughness=0.2, emissive=(0.95, 0.85, 0.62))

	_, s = g.add_mesh_node("FloodlightTower")
	# Tripod legs + central mast + battery pack
	for i in range(3):
		ang = i * math.tau / 3.0
		foot = (math.cos(ang) * 0.58, 0.02, math.sin(ang) * 0.58)
		g.add_loft(s, yellow, (0.0, 0.55, 0.0), foot, 0.024, 0.018, sides=10)
		g.add_loft(s, dark, foot, (foot[0] * 1.05, 0.0, foot[2] * 1.05), 0.024, 0.026, sides=10)
	g.add_loft(s, dark, (0.0, 0.42, 0.0), (0.0, 2.18, 0.0), 0.026, 0.018, sides=12)
	g.add_box(s, dark, (0.0, 0.32, 0.0), (0.28, 0.22, 0.22), chamfer=0.015)
	g.add_box(s, yellow, (0.0, 2.20, 0.0), (0.64, 0.055, 0.055), chamfer=0.01)

	# Twin halogen cages aiming forward (+Z) slightly downward
	for x in (-0.21, 0.21):
		g.add_box(s, yellow, (x, 2.34, 0.0), (0.28, 0.22, 0.14), rot_euler=(0.24, 0.0, 0.0), chamfer=0.018)
		g.add_box(s, chrome, (x, 2.34, 0.062), (0.23, 0.17, 0.02), rot_euler=(0.24, 0.0, 0.0))
		g.add_box(s, glow, (x, 2.34, 0.068), (0.19, 0.13, 0.012), rot_euler=(0.24, 0.0, 0.0))

	g.write_glb(ROOT / "assets/props/zombie_mode/floodlight_tower.glb")


def build_jersey_barrier() -> None:
	g = GlbBuilder("BagJob Quarantine Jersey Barrier")
	concrete = g.add_material("Weathered concrete", (0.42, 0.43, 0.41), metallic=0.0, roughness=0.94)
	grime = g.add_material("Oxidized grime base", (0.22, 0.25, 0.23), metallic=0.0, roughness=0.96)
	amber = g.add_material("Reflective amber stripe", (0.88, 0.56, 0.14), metallic=0.10, roughness=0.45)

	_, s = g.add_mesh_node("JerseyBarrier")
	# Classic Jersey profile in YZ extruded along X (-1.1..+1.1)
	profile = [
		(-0.32, 0.0), (0.32, 0.0),
		(0.32, 0.15), (0.16, 0.34),
		(0.11, 0.86), (-0.11, 0.86),
		(-0.16, 0.34), (-0.32, 0.15),
	]
	hx = 1.10
	left = [(-hx, py, pz) for pz, py in profile]
	right = [(hx, py, pz) for pz, py in profile]
	n = len(profile)
	for i in range(n):
		j = (i + 1) % n
		mat = grime if i in (0, 1, 7) else concrete
		g.add_quad(s, mat, left[i], right[i], right[j], left[j])
	# End caps
	lc = (-hx, 0.38, 0.0)
	rc = (hx, 0.38, 0.0)
	for i in range(n):
		j = (i + 1) % n
		g.add_tri(s, concrete, lc, left[j], left[i])
		g.add_tri(s, concrete, rc, right[i], right[j])
	g.add_box(s, amber, (0.0, 0.78, 0.0), (2.21, 0.06, 0.24), chamfer=0.004)

	g.write_glb(ROOT / "assets/props/zombie_mode/jersey_barrier.glb")


def build_bio_barrel() -> None:
	g = GlbBuilder("BagJob Hazard Barrel")
	drum = g.add_material("Oxidized green drum", (0.18, 0.31, 0.22), metallic=0.42, roughness=0.58)
	band = g.add_material("Warning amber band", (0.86, 0.50, 0.11), metallic=0.18, roughness=0.52)
	rim = g.add_material("Charcoal steel rim", (0.10, 0.11, 0.12), metallic=0.72, roughness=0.45)

	_, s = g.add_mesh_node("BioBarrel")
	g.add_loft(s, drum, (0.0, 0.0, 0.0), (0.0, 0.36, 0.0), 0.29, 0.29, sides=20)
	g.add_loft(s, band, (0.0, 0.36, 0.0), (0.0, 0.56, 0.0), 0.292, 0.292, sides=20, cap_start=False, cap_end=False)
	g.add_loft(s, drum, (0.0, 0.56, 0.0), (0.0, 0.90, 0.0), 0.29, 0.29, sides=20)
	for y in (0.015, 0.31, 0.61, 0.89):
		g.add_loft(s, rim, (0.0, y - 0.015, 0.0), (0.0, y + 0.015, 0.0), 0.305, 0.305, sides=20)
	g.add_loft(s, rim, (0.14, 0.89, 0.06), (0.14, 0.925, 0.06), 0.036, 0.036, sides=12)

	g.write_glb(ROOT / "assets/props/zombie_mode/bio_barrel.glb")


def main() -> None:
	build_glock_flashlight()
	build_glock_suppressor()
	build_zombie_riot_helmet()
	build_barricade()
	build_armory_crate()
	build_floodlight_tower()
	build_jersey_barrier()
	build_bio_barrel()
	print("Generated all Zombie Mode & Glock GLB assets cleanly.")


if __name__ == "__main__":
	main()
