class_name TrafficLights
extends Node3D
## Traffic lights on the inner junctions.  One pole + one signal head per approach (on the near right-hand corner),
## the whole city shares one phase, so the lamps are merged into 6 tiny meshes (axis x colour) that are simply
## shown / hidden -> 7 draw calls for all lights, no per-light nodes.

var net: RoadNetwork
var time := 0.0
var _lit: Array = []             # _lit[axis][colour] -> MeshInstance3D   (colour 0 green, 1 yellow, 2 red)
var _lit_state := [-1, -1]


func build(road_net: RoadNetwork) -> void:
	net = road_net
	var housing := MeshBuilder.new()
	var lamps: Array = [[MeshBuilder.new(), MeshBuilder.new(), MeshBuilder.new()], [MeshBuilder.new(), MeshBuilder.new(), MeshBuilder.new()]]
	var body := StaticBody3D.new()
	body.name = "LightPoles"
	body.set_meta("grip", 0.95)
	add_child(body)
	var y0 := GameConfig.CURB_H
	var dark := Color(0.10, 0.10, 0.11)
	var metal := Color(0.22, 0.24, 0.26)
	for i in net.n:
		for j in net.n:
			var p := Vector2i(i, j)
			if not net.is_signalised(p):
				continue
			var c := net.node_pos(p)
			for d in 4:
				var f: Vector3 = RoadNetwork.DIRS[d]
				var r := net.right_of(d)
				var w_along: float = net.line_w[i] if d % 2 == 0 else net.line_w[j]
				var w_lat: float = net.line_w[j] if d % 2 == 0 else net.line_w[i]
				var base := c - f * (w_along * 0.5 + 0.8) + r * (w_lat * 0.5 + 0.8)
				base.y = y0
				housing.cylinder(base, 0.07, 0.07, 4.2, 6, metal)
				# signal head: faces the approaching traffic (looks back along -f)
				var yaw := atan2(-f.x, -f.z)           # head front is local +Z -> make it face back along -f, towards the traffic
				var xf := Transform3D(Basis(Vector3.UP, yaw), base + Vector3(0, 4.55, 0))
				var h := MeshBuilder.new()
				h.box(Vector3(-0.19, -0.55, -0.15), Vector3(0.19, 0.55, 0.15), dark)
				h.box(Vector3(-0.23, 0.50, -0.15), Vector3(0.23, 0.58, 0.20), dark)        # little sun-visor
				# unlit lenses (dim, always drawn):   red top, yellow middle, green bottom
				var lens := [Color(0.20, 0.03, 0.03), Color(0.20, 0.16, 0.02), Color(0.02, 0.17, 0.05)]
				var ys := [0.32, 0.0, -0.32]
				for k in 3:
					h.box(Vector3(-0.11, ys[k] - 0.11, 0.14), Vector3(0.11, ys[k] + 0.11, 0.16), lens[k])
				housing.append_transformed(h, xf)
				# lit lenses: colour index 0 green, 1 yellow, 2 red
				var axis := d % 2
				var lit_cols := [Color(0.25, 1.0, 0.35), Color(1.0, 0.82, 0.12), Color(1.0, 0.16, 0.12)]
				var slot_y := [-0.32, 0.0, 0.32]
				for col_i in 3:
					var l := MeshBuilder.new()
					l.box(Vector3(-0.10, slot_y[col_i] - 0.10, 0.16), Vector3(0.10, slot_y[col_i] + 0.10, 0.19), lit_cols[col_i], 4 | 16 | 1 | 2)
					(lamps[axis][col_i] as MeshBuilder).append_transformed(l, xf)
				var cs := CollisionShape3D.new()
				var sh := CylinderShape3D.new()
				sh.radius = 0.12
				sh.height = 4.2
				cs.shape = sh
				cs.position = base + Vector3(0, 2.1, 0)
				body.add_child(cs)
	var mat_h := StandardMaterial3D.new()
	mat_h.vertex_color_use_as_albedo = true
	mat_h.roughness = 0.7
	var mesh := ArrayMesh.new()
	housing.append_to(mesh, mat_h)
	var mi := MeshInstance3D.new()
	mi.name = "SignalHeads"
	mi.mesh = mesh
	add_child(mi)
	for axis in 2:
		var row: Array = []
		for col_i in 3:
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			var lm := ArrayMesh.new()
			(lamps[axis][col_i] as MeshBuilder).append_to(lm, m)
			var li := MeshInstance3D.new()
			li.name = "Lit_%d_%d" % [axis, col_i]
			li.mesh = lm
			li.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			li.visible = false
			add_child(li)
			row.append(li)
		_lit.append(row)
	time = 0.0
	_apply()


func state(axis: int) -> int:
	return RoadNetwork.light_state(axis, time)


func _process(delta: float) -> void:
	time += delta
	_apply()


func _apply() -> void:
	for axis in 2:
		var s := state(axis)
		if s == _lit_state[axis]:
			continue
		_lit_state[axis] = s
		for col_i in 3:
			(_lit[axis][col_i] as MeshInstance3D).visible = (col_i == s)
