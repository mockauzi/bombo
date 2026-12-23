class_name ProceduralMeshBuilder
extends RefCounted
## Pure GDScript procedural 3D ArrayMesh builder and geometry validator.


static func build_heightfield(spec: MeshSpec) -> LabResult:
	if spec == null:
		return LabResult.failure("NULL_SPEC", "MeshSpec cannot be null")
	var validation: LabResult = spec.validate()
	if not validation.ok:
		return validation

	var rng := RandomNumberGenerator.new()
	rng.seed = spec.seed_value
	var phase_x: float = rng.randf_range(0.0, TAU)
	var phase_z: float = rng.randf_range(0.0, TAU)
	var phase_mix: float = rng.randf_range(0.0, TAU)

	var cols: int = spec.width_segments + 1
	var rows: int = spec.depth_segments + 1
	var half_x: float = spec.size_x * 0.5
	var half_z: float = spec.size_z * 0.5

	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()

	vertices.resize(cols * rows)
	uvs.resize(cols * rows)
	normals.resize(cols * rows)

	for rz: int in range(rows):
		var v: float = float(rz) / float(spec.depth_segments)
		var z: float = lerpf(-half_z, half_z, v)
		for cx: int in range(cols):
			var u: float = float(cx) / float(spec.width_segments)
			var x: float = lerpf(-half_x, half_x, u)
			var y: float = _sample_height(x, z, spec.frequency, spec.height_scale, phase_x, phase_z, phase_mix)
			var idx: int = rz * cols + cx
			vertices[idx] = Vector3(x, y, z)
			uvs[idx] = Vector2(u, v)
			normals[idx] = Vector3.ZERO

	# Counter-clockwise triangles facing +Y in Godot's right-handed coordinate system.
	var tri_count: int = spec.width_segments * spec.depth_segments * 2
	indices.resize(tri_count * 3)
	var write_idx: int = 0
	for rz: int in range(spec.depth_segments):
		for cx: int in range(spec.width_segments):
			var i00: int = rz * cols + cx
			var i10: int = i00 + 1
			var i01: int = i00 + cols
			var i11: int = i01 + 1

			# Triangle 1: i00 -> i11 -> i10 ((b - a) x (c - a) points +Y)
			indices[write_idx] = i00
			indices[write_idx + 1] = i11
			indices[write_idx + 2] = i10
			_accumulate_face_normal(vertices, normals, i00, i11, i10)
			write_idx += 3

			# Triangle 2: i00 -> i01 -> i11 ((b - a) x (c - a) points +Y)
			indices[write_idx] = i00
			indices[write_idx + 1] = i01
			indices[write_idx + 2] = i11
			_accumulate_face_normal(vertices, normals, i00, i01, i11)
			write_idx += 3

	for i: int in range(normals.size()):
		var n: Vector3 = normals[i]
		normals[i] = n.normalized() if n.length_squared() > 0.00000001 else Vector3.UP

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return LabResult.success(mesh)


static func build_box(size: Vector3) -> LabResult:
	if (
		is_nan(size.x) or is_inf(size.x) or size.x <= 0.0
		or is_nan(size.y) or is_inf(size.y) or size.y <= 0.0
		or is_nan(size.z) or is_inf(size.z) or size.z <= 0.0
	):
		return LabResult.failure("INVALID_BOX_SIZE", "Box dimensions must be finite and > 0")

	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5

	# Each face defined with CCW winding when viewed from outside (outward normal).
	var faces: Array[Dictionary] = [
		# +Z (front)
		{
			"normal": Vector3(0, 0, 1),
			"verts": [Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)],
		},
		# -Z (back)
		{
			"normal": Vector3(0, 0, -1),
			"verts": [Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz)],
		},
		# +X (right)
		{
			"normal": Vector3(1, 0, 0),
			"verts": [Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz)],
		},
		# -X (left)
		{
			"normal": Vector3(-1, 0, 0),
			"verts": [Vector3(-hx, -hy, -hz), Vector3(-hx, -hy, hz), Vector3(-hx, hy, hz), Vector3(-hx, hy, -hz)],
		},
		# +Y (top)
		{
			"normal": Vector3(0, 1, 0),
			"verts": [Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz)],
		},
		# -Y (bottom)
		{
			"normal": Vector3(0, -1, 0),
			"verts": [Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz)],
		},
	]

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	var base_index: int = 0
	for face: Dictionary in faces:
		var n: Vector3 = face["normal"] as Vector3
		var fverts: Array = face["verts"] as Array
		vertices.append(fverts[0] as Vector3)
		vertices.append(fverts[1] as Vector3)
		vertices.append(fverts[2] as Vector3)
		vertices.append(fverts[3] as Vector3)
		for _k: int in range(4):
			normals.append(n)
		uvs.append(Vector2(0.0, 0.0))
		uvs.append(Vector2(1.0, 0.0))
		uvs.append(Vector2(1.0, 1.0))
		uvs.append(Vector2(0.0, 1.0))

		indices.append(base_index)
		indices.append(base_index + 1)
		indices.append(base_index + 2)
		indices.append(base_index)
		indices.append(base_index + 2)
		indices.append(base_index + 3)
		base_index += 4

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return LabResult.success(mesh)


static func inspect_mesh(mesh: ArrayMesh, surface_index: int = 0) -> Dictionary:
	var report: Dictionary = {
		"valid": false,
		"surface_count": 0,
		"vertex_count": 0,
		"index_count": 0,
		"triangle_count": 0,
		"aabb": AABB(),
		"has_nan_or_inf": false,
		"degenerate_triangle_count": 0,
		"invalid_normal_count": 0,
		"out_of_range_index_count": 0,
		"uv_out_of_bounds_count": 0,
		"signed_volume": 0.0,
		"avg_normal_y": 0.0,
	}
	if mesh == null or mesh.get_surface_count() <= surface_index:
		return report

	report["surface_count"] = mesh.get_surface_count()
	var arrays: Array = mesh.surface_get_arrays(surface_index)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array

	report["vertex_count"] = vertices.size()
	report["index_count"] = indices.size()
	report["triangle_count"] = indices.size() / 3
	report["aabb"] = mesh.get_aabb()

	var has_bad_float: bool = false
	for v: Vector3 in vertices:
		if is_nan(v.x) or is_nan(v.y) or is_nan(v.z) or is_inf(v.x) or is_inf(v.y) or is_inf(v.z):
			has_bad_float = true

	var invalid_normals: int = 0
	var normal_y_sum: float = 0.0
	for n: Vector3 in normals:
		if is_nan(n.x) or is_nan(n.y) or is_nan(n.z) or is_inf(n.x) or is_inf(n.y) or is_inf(n.z):
			has_bad_float = true
			invalid_normals += 1
			continue
		var length: float = n.length()
		if absf(length - 1.0) > 0.01:
			invalid_normals += 1
		normal_y_sum += n.y

	var uv_oob: int = 0
	for uv: Vector2 in uvs:
		if is_nan(uv.x) or is_nan(uv.y) or is_inf(uv.x) or is_inf(uv.y):
			has_bad_float = true
			uv_oob += 1
			continue
		if uv.x < -0.0001 or uv.x > 1.0001 or uv.y < -0.0001 or uv.y > 1.0001:
			uv_oob += 1

	var out_of_range: int = 0
	var degenerate: int = 0
	var signed_volume: float = 0.0
	for i: int in range(0, indices.size() - 2, 3):
		var a_idx: int = indices[i]
		var b_idx: int = indices[i + 1]
		var c_idx: int = indices[i + 2]
		if (
			a_idx < 0 or a_idx >= vertices.size()
			or b_idx < 0 or b_idx >= vertices.size()
			or c_idx < 0 or c_idx >= vertices.size()
		):
			out_of_range += 1
			continue
		var va: Vector3 = vertices[a_idx]
		var vb: Vector3 = vertices[b_idx]
		var vc: Vector3 = vertices[c_idx]
		var cross: Vector3 = (vb - va).cross(vc - va)
		if cross.length_squared() <= 0.0000000001:
			degenerate += 1
		# Signed tetrahedron volume (with outward CCW normals, closed meshes yield positive volume).
		signed_volume += va.dot(vb.cross(vc)) / 6.0

	report["has_nan_or_inf"] = has_bad_float
	report["invalid_normal_count"] = invalid_normals
	report["uv_out_of_bounds_count"] = uv_oob
	report["out_of_range_index_count"] = out_of_range
	report["degenerate_triangle_count"] = degenerate
	report["signed_volume"] = signed_volume
	report["avg_normal_y"] = (normal_y_sum / float(normals.size())) if not normals.is_empty() else 0.0
	report["valid"] = (
		not has_bad_float
		and invalid_normals == 0
		and uv_oob == 0
		and out_of_range == 0
		and degenerate == 0
		and vertices.size() > 0
		and indices.size() > 0
		and indices.size() % 3 == 0
	)
	return report


static func compute_mesh_digest(mesh: ArrayMesh, surface_index: int = 0) -> String:
	if mesh == null or mesh.get_surface_count() <= surface_index:
		return ""
	var arrays: Array = mesh.surface_get_arrays(surface_index)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array

	var parts: PackedStringArray = PackedStringArray()
	parts.append("V:%d|I:%d" % [vertices.size(), indices.size()])
	for v: Vector3 in vertices:
		parts.append("%d,%d,%d" % [roundi(v.x * 10000.0), roundi(v.y * 10000.0), roundi(v.z * 10000.0)])
	for idx: int in indices:
		parts.append(str(idx))

	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(";".join(parts).to_utf8_buffer())
	return ctx.finish().hex_encode()


static func _sample_height(
	x: float,
	z: float,
	frequency: float,
	height_scale: float,
	phase_x: float,
	phase_z: float,
	phase_mix: float
) -> float:
	if height_scale <= 0.0:
		return 0.0
	var primary: float = sin(x * frequency + phase_x) * cos(z * frequency + phase_z)
	var secondary: float = 0.5 * sin((x + z) * frequency * 1.7 + phase_mix)
	var detail: float = 0.25 * cos((x - z) * frequency * 2.3 - phase_x)
	var normalized: float = (primary + secondary + detail) / 1.75
	return normalized * height_scale


static func _accumulate_face_normal(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	a_idx: int,
	b_idx: int,
	c_idx: int
) -> void:
	var ab: Vector3 = vertices[b_idx] - vertices[a_idx]
	var ac: Vector3 = vertices[c_idx] - vertices[a_idx]
	var face_normal: Vector3 = ab.cross(ac)
	normals[a_idx] += face_normal
	normals[b_idx] += face_normal
	normals[c_idx] += face_normal
