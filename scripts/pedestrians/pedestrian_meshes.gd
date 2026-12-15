class_name PedestrianMeshes
extends RefCounted
## Low-poly pedestrians built from boxes / spheres (about 200 triangles each).  Egyptian street mix:
## a man in shirt + trousers, a man in a galabeya (long robe, little cap) and a woman in an abaya with a headscarf.
## Children are the same meshes scaled down.  Limb codes / colour groups are read by shaders/pedestrian.gdshader.

const SKIN := [Color("c68642"), Color("b07d54"), Color("e0ac69"), Color("a1887f"), Color("ffcc9b"), Color("8d5a3a")]


static func _limb_box(mb: MeshBuilder, mn: Vector3, mx: Vector3, col: Color, limb: float, grp: float) -> void:
	var start := mb.verts.size()
	mb.box(mn, mx, col)
	for i in range(start, mb.verts.size()):
		mb.uvs[i] = Vector2(limb, grp)


static func _tag(mb: MeshBuilder, start: int, limb: float, grp: float) -> void:
	for i in range(start, mb.verts.size()):
		mb.uvs[i] = Vector2(limb, grp)


static func _fix_uvs(mb: MeshBuilder) -> void:
	# MeshBuilder fills uvs with ZERO for plain boxes: make sure array sizes match the vertex count
	while mb.uvs.size() < mb.verts.size():
		mb.uvs.append(Vector2.ZERO)
	while mb.uv2s.size() < mb.verts.size():
		mb.uv2s.append(Vector2.ZERO)


static func _head(mb: MeshBuilder, skin: Color, y: float) -> void:
	var st := mb.verts.size()
	mb.sphere(Vector3(0, y, 0), Vector3(0.115, 0.135, 0.12), 4, 8, skin)
	_tag(mb, st, 0.0, 0.0)


## 0 = man (shirt / trousers), 1 = galabeya man, 2 = woman (abaya + headscarf)
static func build(kind: int, skin: Color) -> ArrayMesh:
	var mb := MeshBuilder.new()
	var white := Color(1, 1, 1)
	var shoe := Color(0.08, 0.07, 0.07)
	match kind:
		0:
			_limb_box(mb, Vector3(-0.19, 0.06, -0.09), Vector3(-0.015, 0.9, 0.09), white, 1.0, 2.0)      # legs
			_limb_box(mb, Vector3(0.015, 0.06, -0.09), Vector3(0.19, 0.9, 0.09), white, -1.0, 2.0)
			_limb_box(mb, Vector3(-0.19, 0.0, -0.13), Vector3(-0.015, 0.07, 0.10), shoe, 1.0, 0.0)
			_limb_box(mb, Vector3(0.015, 0.0, -0.13), Vector3(0.19, 0.07, 0.10), shoe, -1.0, 0.0)
			_limb_box(mb, Vector3(-0.22, 0.88, -0.12), Vector3(0.22, 1.50, 0.12), white, 0.0, 1.0)      # torso
			_limb_box(mb, Vector3(-0.32, 1.12, -0.065), Vector3(-0.22, 1.46, 0.065), white, -2.0, 1.0)  # arms: sleeve ...
			_limb_box(mb, Vector3(-0.32, 0.86, -0.06), Vector3(-0.23, 1.12, 0.06), skin, -2.0, 0.0)     # ... + hand
			_limb_box(mb, Vector3(0.22, 1.12, -0.065), Vector3(0.32, 1.46, 0.065), white, 2.0, 1.0)
			_limb_box(mb, Vector3(0.23, 0.86, -0.06), Vector3(0.32, 1.12, 0.06), skin, 2.0, 0.0)
			_head(mb, skin, 1.64)
			var st := mb.verts.size()
			mb.sphere(Vector3(0, 1.68, 0.01), Vector3(0.12, 0.10, 0.125), 3, 8, Color(0.08, 0.06, 0.05), true)   # hair
			_tag(mb, st, 0.0, 0.0)
		1:
			var st := mb.verts.size()
			mb.cylinder(Vector3(0, 0.10, 0), 0.25, 0.19, 1.38, 8, white)                                   # long robe
			_tag(mb, st, 0.0, 3.0)
			_limb_box(mb, Vector3(-0.15, 0.0, -0.14), Vector3(-0.03, 0.12, 0.08), shoe, 1.0, 0.0)          # feet peeking out
			_limb_box(mb, Vector3(0.03, 0.0, -0.14), Vector3(0.15, 0.12, 0.08), shoe, -1.0, 0.0)
			_limb_box(mb, Vector3(-0.31, 1.10, -0.07), Vector3(-0.19, 1.46, 0.07), white, -2.0, 3.0)
			_limb_box(mb, Vector3(-0.31, 0.84, -0.06), Vector3(-0.21, 1.10, 0.06), skin, -2.0, 0.0)
			_limb_box(mb, Vector3(0.19, 1.10, -0.07), Vector3(0.31, 1.46, 0.07), white, 2.0, 3.0)
			_limb_box(mb, Vector3(0.21, 0.84, -0.06), Vector3(0.31, 1.10, 0.06), skin, 2.0, 0.0)
			_head(mb, skin, 1.64)
			st = mb.verts.size()
			mb.sphere(Vector3(0, 1.72, 0.0), Vector3(0.12, 0.07, 0.12), 3, 8, Color(0.95, 0.95, 0.92), true)   # white cap
			_tag(mb, st, 0.0, 0.0)
		_:
			var st := mb.verts.size()
			mb.cylinder(Vector3(0, 0.06, 0), 0.27, 0.17, 1.40, 8, white)                                   # abaya
			_tag(mb, st, 0.0, 5.0)
			_limb_box(mb, Vector3(-0.30, 1.10, -0.065), Vector3(-0.19, 1.44, 0.065), white, -2.0, 5.0)
			_limb_box(mb, Vector3(-0.30, 0.86, -0.055), Vector3(-0.21, 1.10, 0.055), skin, -2.0, 0.0)
			_limb_box(mb, Vector3(0.19, 1.10, -0.065), Vector3(0.30, 1.44, 0.065), white, 2.0, 5.0)
			_limb_box(mb, Vector3(0.21, 0.86, -0.055), Vector3(0.30, 1.10, 0.055), skin, 2.0, 0.0)
			_limb_box(mb, Vector3(-0.15, 0.0, -0.14), Vector3(-0.03, 0.08, 0.08), shoe, 1.0, 0.0)
			_limb_box(mb, Vector3(0.03, 0.0, -0.14), Vector3(0.15, 0.08, 0.08), shoe, -1.0, 0.0)
			_head(mb, skin, 1.62)
			st = mb.verts.size()
			mb.sphere(Vector3(0, 1.625, 0.04), Vector3(0.14, 0.16, 0.14), 4, 8, white)                   # headscarf (face stays visible in front)
			_tag(mb, st, 0.0, 4.0)
			st = mb.verts.size()
			mb.cylinder(Vector3(0, 1.30, 0.03), 0.17, 0.12, 0.2, 8, white)                               # scarf draping over the shoulders
			_tag(mb, st, 0.0, 4.0)
	_fix_uvs(mb)
	var mesh := ArrayMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pedestrian.gdshader")
	mb.append_to(mesh, mat)
	return mesh
