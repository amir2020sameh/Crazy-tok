class_name MeshBuilder
extends RefCounted
## Tiny helper to assemble one ArrayMesh surface from quads / boxes / cylinders quickly.
## quad() takes a reference normal so callers never have to think about winding (Godot front faces are clockwise).

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var uvs := PackedVector2Array()
var uv2s := PackedVector2Array()
var idx := PackedInt32Array()


func is_empty() -> bool:
	return verts.is_empty()


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, ref: Vector3,
		ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO, ud := Vector2.ZERO, u2 := Vector2.ZERO) -> void:
	var n := (b - a).cross(d - a)
	if n.length_squared() < 1e-10:
		n = (c - a).cross(d - c)
	n = n.normalized()
	if n.dot(ref) < 0.0:
		var t := b; b = d; d = t
		var tu := ub; ub = ud; ud = tu
		n = -n
	var base := verts.size()
	verts.append(a); verts.append(b); verts.append(c); verts.append(d)
	for i in 4:
		norms.append(n)
		cols.append(col)
		uv2s.append(u2)
	uvs.append(ua); uvs.append(ub); uvs.append(uc); uvs.append(ud)
	# a,b,c,d are counter-clockwise seen from the front -> emit clockwise triangles
	idx.append(base); idx.append(base + 2); idx.append(base + 1)
	idx.append(base); idx.append(base + 3); idx.append(base + 2)


## Axis aligned box. Faces listed by `faces` bitmask: 1=+x 2=-x 4=+y 8=-y 16=+z 32=-z. Plain colour, no custom UVs.
func box(mn: Vector3, mx: Vector3, col: Color, faces: int = 63 - 8) -> void:
	var p000 := Vector3(mn.x, mn.y, mn.z)
	var p100 := Vector3(mx.x, mn.y, mn.z)
	var p010 := Vector3(mn.x, mx.y, mn.z)
	var p110 := Vector3(mx.x, mx.y, mn.z)
	var p001 := Vector3(mn.x, mn.y, mx.z)
	var p101 := Vector3(mx.x, mn.y, mx.z)
	var p011 := Vector3(mn.x, mx.y, mx.z)
	var p111 := Vector3(mx.x, mx.y, mx.z)
	if faces & 1: quad(p100, p101, p111, p110, col, Vector3.RIGHT)
	if faces & 2: quad(p000, p001, p011, p010, col, Vector3.LEFT)
	if faces & 4: quad(p010, p011, p111, p110, col, Vector3.UP)
	if faces & 8: quad(p000, p001, p101, p100, col, Vector3.DOWN)
	if faces & 16: quad(p001, p101, p111, p011, col, Vector3.BACK)
	if faces & 32: quad(p000, p100, p110, p010, col, Vector3.FORWARD)


## Vertical cylinder / cone frustum (smooth normals).
func cylinder(base: Vector3, r0: float, r1: float, h: float, sides: int, col: Color, cap_top: bool = true) -> void:
	var start := verts.size()
	for i in sides:
		var a := TAU * i / sides
		var dir := Vector3(cos(a), 0, sin(a))
		var slope := (r0 - r1) / maxf(h, 0.001)
		var nrm := (dir + Vector3.UP * slope).normalized()
		verts.append(base + dir * r0); norms.append(nrm); cols.append(col); uvs.append(Vector2(float(i) / sides, 0)); uv2s.append(Vector2.ZERO)
		verts.append(base + dir * r1 + Vector3.UP * h); norms.append(nrm); cols.append(col); uvs.append(Vector2(float(i) / sides, 1)); uv2s.append(Vector2.ZERO)
	for i in sides:
		var j := (i + 1) % sides
		var a0 := start + i * 2
		var a1 := start + i * 2 + 1
		var b0 := start + j * 2
		var b1 := start + j * 2 + 1
		# CCW from outside: a0, b0, b1, a1  -> clockwise triangles
		idx.append(a0); idx.append(b1); idx.append(b0)
		idx.append(a0); idx.append(a1); idx.append(b1)
	if cap_top and r1 > 0.001:
		var c0 := verts.size()
		verts.append(base + Vector3.UP * h); norms.append(Vector3.UP); cols.append(col); uvs.append(Vector2.ZERO); uv2s.append(Vector2.ZERO)
		for i in sides:
			var a := TAU * i / sides
			verts.append(base + Vector3(cos(a) * r1, h, sin(a) * r1)); norms.append(Vector3.UP); cols.append(col); uvs.append(Vector2.ZERO); uv2s.append(Vector2.ZERO)
		for i in sides:
			var j := (i + 1) % sides
			idx.append(c0); idx.append(c0 + 1 + i); idx.append(c0 + 1 + j)


## Low poly sphere (or dome with `dome=true`).
func sphere(center: Vector3, r: Vector3, rings: int, segs: int, col: Color, dome: bool = false) -> void:
	var start := verts.size()
	var r_end := rings if not dome else rings
	var lat_max := PI if not dome else PI * 0.5
	for i in range(rings + 1):
		var lat := lat_max * i / rings
		for j in range(segs):
			var lon := TAU * j / segs
			var dir := Vector3(sin(lat) * cos(lon), cos(lat), sin(lat) * sin(lon))
			verts.append(center + dir * r)
			norms.append((dir / r).normalized())
			cols.append(col); uvs.append(Vector2.ZERO); uv2s.append(Vector2.ZERO)
	for i in range(r_end):
		for j in range(segs):
			var k := (j + 1) % segs
			var a := start + i * segs + j
			var b := start + i * segs + k
			var c := start + (i + 1) * segs + j
			var d := start + (i + 1) * segs + k
			# CCW from outside (looking at the sphere): a, c, d, b
			idx.append(a); idx.append(d); idx.append(c)
			idx.append(a); idx.append(b); idx.append(d)


func append_to(mesh: ArrayMesh, mat: Material) -> void:
	if verts.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_TEX_UV2] = uv2s
	arr[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


## Appends a transformed copy of another builder (used to stamp lamps / trees / palms into per-block meshes).
func append_transformed(src: MeshBuilder, xf: Transform3D, tint: Color = Color.WHITE) -> void:
	var base := verts.size()
	var b := xf.basis
	for i in src.verts.size():
		verts.append(xf * src.verts[i])
		norms.append((b * src.norms[i]).normalized())
		cols.append(src.cols[i] * tint)
		uvs.append(src.uvs[i])
		uv2s.append(src.uv2s[i])
	for i in src.idx.size():
		idx.append(base + src.idx[i])
