extends LabTestCase
## Test suite for ProceduralMeshBuilder covering topology, normals, UVs, bounds, and determinism.


func get_suite_name() -> String:
	return "Procedural3DMesh"


func get_tests() -> Dictionary:
	return {
		"invalid_specs_rejected": _test_invalid_specs,
		"heightfield_topology_and_integrity": _test_heightfield_integrity,
		"heightfield_normals_point_upward": _test_heightfield_normals,
		"heightfield_flat_plane_matches_exact_bounds": _test_flat_plane,
		"heightfield_determinism_by_seed": _test_determinism,
		"box_geometry_and_signed_volume": _test_box_volume_and_integrity,
	}


func _make_spec(seed_val: int = 42, seg_x: int = 12, seg_z: int = 10) -> MeshSpec:
	var spec := MeshSpec.new()
	spec.width_segments = seg_x
	spec.depth_segments = seg_z
	spec.size_x = 12.0
	spec.size_z = 10.0
	spec.height_scale = 2.0
	spec.frequency = 0.65
	spec.seed_value = seed_val
	return spec


func _test_invalid_specs(ctx: TestContext) -> void:
	ctx.assert_false(ProceduralMeshBuilder.build_heightfield(null).ok)

	var bad_seg := _make_spec()
	bad_seg.width_segments = 0
	ctx.assert_false(ProceduralMeshBuilder.build_heightfield(bad_seg).ok)

	var bad_size := _make_spec()
	bad_size.size_x = -2.0
	ctx.assert_false(ProceduralMeshBuilder.build_heightfield(bad_size).ok)

	var bad_height := _make_spec()
	bad_height.height_scale = -1.0
	ctx.assert_false(ProceduralMeshBuilder.build_heightfield(bad_height).ok)

	ctx.assert_false(ProceduralMeshBuilder.build_box(Vector3(1.0, 0.0, 1.0)).ok)
	ctx.assert_false(ProceduralMeshBuilder.build_box(Vector3(NAN, 1.0, 1.0)).ok)


func _test_heightfield_integrity(ctx: TestContext) -> void:
	var spec: MeshSpec = _make_spec(42, 16, 16)
	var res: LabResult = ProceduralMeshBuilder.build_heightfield(spec)
	ctx.assert_true(res.ok)

	var mesh: ArrayMesh = res.value as ArrayMesh
	var stats: Dictionary = ProceduralMeshBuilder.inspect_mesh(mesh)
	ctx.assert_true(bool(stats["valid"]), "generated heightfield must pass all integrity checks")
	ctx.assert_eq(int(stats["surface_count"]), 1)
	ctx.assert_eq(int(stats["vertex_count"]), 17 * 17)
	ctx.assert_eq(int(stats["triangle_count"]), 16 * 16 * 2)
	ctx.assert_eq(int(stats["index_count"]), 16 * 16 * 6)
	ctx.assert_false(bool(stats["has_nan_or_inf"]))
	ctx.assert_eq(int(stats["degenerate_triangle_count"]), 0)
	ctx.assert_eq(int(stats["invalid_normal_count"]), 0)
	ctx.assert_eq(int(stats["out_of_range_index_count"]), 0)
	ctx.assert_eq(int(stats["uv_out_of_bounds_count"]), 0)

	var aabb: AABB = stats["aabb"] as AABB
	ctx.assert_approx(aabb.size.x, spec.size_x, 0.001)
	ctx.assert_approx(aabb.size.z, spec.size_z, 0.001)
	ctx.assert_gt(aabb.size.y, 0.0, "non-zero height_scale should produce relief")
	ctx.assert_le(aabb.size.y, spec.height_scale * 2.0 + 0.001)

	ctx.record_metric("heightfield_vertices", int(stats["vertex_count"]))
	ctx.record_metric("heightfield_triangles", int(stats["triangle_count"]))


func _test_heightfield_normals(ctx: TestContext) -> void:
	var mesh: ArrayMesh = ProceduralMeshBuilder.build_heightfield(_make_spec(99, 10, 10)).value as ArrayMesh
	var stats: Dictionary = ProceduralMeshBuilder.inspect_mesh(mesh)
	ctx.assert_gt(float(stats["avg_normal_y"]), 0.5, "heightfield normals must face +Y")

	var arrays: Array = mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	for n: Vector3 in normals:
		ctx.assert_gt(n.y, 0.0, "every terrain vertex normal must have positive Y")


func _test_flat_plane(ctx: TestContext) -> void:
	var spec: MeshSpec = _make_spec(7, 4, 4)
	spec.height_scale = 0.0
	var mesh: ArrayMesh = ProceduralMeshBuilder.build_heightfield(spec).value as ArrayMesh
	var stats: Dictionary = ProceduralMeshBuilder.inspect_mesh(mesh)
	ctx.assert_true(bool(stats["valid"]))
	ctx.assert_approx(float(stats["avg_normal_y"]), 1.0, 0.0001)
	var aabb: AABB = stats["aabb"] as AABB
	ctx.assert_approx(aabb.size.y, 0.0, 0.0001)


func _test_determinism(ctx: TestContext) -> void:
	var mesh_a: ArrayMesh = ProceduralMeshBuilder.build_heightfield(_make_spec(1234)).value as ArrayMesh
	var mesh_b: ArrayMesh = ProceduralMeshBuilder.build_heightfield(_make_spec(1234)).value as ArrayMesh
	var mesh_c: ArrayMesh = ProceduralMeshBuilder.build_heightfield(_make_spec(5678)).value as ArrayMesh

	var digest_a: String = ProceduralMeshBuilder.compute_mesh_digest(mesh_a)
	var digest_b: String = ProceduralMeshBuilder.compute_mesh_digest(mesh_b)
	var digest_c: String = ProceduralMeshBuilder.compute_mesh_digest(mesh_c)
	ctx.assert_eq(digest_a, digest_b, "identical seeds must produce identical mesh geometry")
	ctx.assert_ne(digest_a, digest_c, "different seeds must produce different mesh geometry")
	ctx.record_metric("mesh_digest_seed_1234", digest_a)


func _test_box_volume_and_integrity(ctx: TestContext) -> void:
	var size := Vector3(2.0, 3.0, 4.0)
	var res: LabResult = ProceduralMeshBuilder.build_box(size)
	ctx.assert_true(res.ok)
	var mesh: ArrayMesh = res.value as ArrayMesh
	var stats: Dictionary = ProceduralMeshBuilder.inspect_mesh(mesh)
	ctx.assert_true(bool(stats["valid"]))
	ctx.assert_eq(int(stats["vertex_count"]), 24)
	ctx.assert_eq(int(stats["triangle_count"]), 12)
	ctx.assert_approx(float(stats["signed_volume"]), 24.0, 0.001, "closed box volume must equal 2*3*4 = 24 with outward winding")
	var aabb: AABB = stats["aabb"] as AABB
	ctx.assert_approx(aabb.size.x, 2.0, 0.0001)
	ctx.assert_approx(aabb.size.y, 3.0, 0.0001)
	ctx.assert_approx(aabb.size.z, 4.0, 0.0001)
	ctx.record_metric("box_signed_volume", snappedf(float(stats["signed_volume"]), 0.001))
