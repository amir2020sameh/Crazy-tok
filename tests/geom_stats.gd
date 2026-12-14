extends SceneTree
## Counts triangles per category of the generated city (headless).
var main: Node
var frames := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _tris(m: Mesh) -> int:
	var t := 0
	for i in m.get_surface_count():
		var arr := m.surface_get_arrays(i)
		t += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return t
func _process(_dt: float) -> bool:
	frames += 1
	if frames % 20 == 0: print('frame ', frames, ' ready=', main.ready_to_drive)
	if frames > 400: quit(); return true
	if not main.ready_to_drive:
		return false
	var city: Node = main.city
	var total := {"block_facade": 0, "block_detail": 0, "block_pave": 0, "roads": 0, "other": 0}
	var mm := {}
	for c in city.get_children():
		if c is MeshInstance3D:
			var m: Mesh = c.mesh
			if c.name.begins_with("BlockMesh"):
				for i in m.get_surface_count():
					var mat := m.surface_get_material(i)
					var arr := m.surface_get_arrays(i)
					var n: int = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
					if mat == city.mat_facade: total["block_facade"] += n
					elif mat == city.mat_detail: total["block_detail"] += n
					else: total["block_pave"] += n
			elif c.name.begins_with("BlockNear"): total["near_details"] = total.get("near_details", 0) + _tris(m)
			elif c.name == "Roads": total["roads"] += _tris(m)
			else: total["other"] += _tris(m)
		elif c is MultiMeshInstance3D:
			mm[c.name] = [c.multimesh.instance_count, _tris(c.multimesh.mesh)]
	print("TRIANGLES: ", total)
	for k in mm:
		print("  multimesh ", k, " instances=", mm[k][0], " tris each=", mm[k][1], " total=", mm[k][0] * mm[k][1])
	quit()
	return true
