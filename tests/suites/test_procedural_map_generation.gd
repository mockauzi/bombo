extends LabTestCase
## Test suite for ProceduralMapGenerator covering determinism, borders, connectivity, and paths.


func get_suite_name() -> String:
	return "ProceduralMapGeneration"


func get_tests() -> Dictionary:
	return {
		"invalid_config_rejected": _test_invalid_config,
		"deterministic_output_for_same_seed": _test_determinism,
		"different_seeds_produce_different_maps": _test_seed_variation,
		"solid_border_preserved": _test_solid_border,
		"full_connectivity_across_multiple_seeds": _test_connectivity_multi_seed,
		"valid_start_exit_and_shortest_path": _test_start_exit_and_path,
		"ascii_export_dimensions_match": _test_ascii_export,
	}


func _make_config(seed_val: int, w: int = 32, h: int = 24) -> MapConfig:
	var cfg := MapConfig.new()
	cfg.width = w
	cfg.height = h
	cfg.seed_value = seed_val
	cfg.fill_probability = 0.45
	cfg.smoothing_steps = 4
	cfg.wall_threshold = 5
	cfg.border_thickness = 1
	cfg.ensure_connectivity = true
	return cfg


func _test_invalid_config(ctx: TestContext) -> void:
	ctx.assert_false(ProceduralMapGenerator.generate(null).ok)

	var too_small := _make_config(1, 4, 4)
	ctx.assert_false(ProceduralMapGenerator.generate(too_small).ok)

	var bad_prob := _make_config(1)
	bad_prob.fill_probability = 0.99
	ctx.assert_false(ProceduralMapGenerator.generate(bad_prob).ok)

	var bad_border := _make_config(1, 10, 10)
	bad_border.border_thickness = 5
	ctx.assert_false(ProceduralMapGenerator.generate(bad_border).ok)


func _test_determinism(ctx: TestContext) -> void:
	var res_a: LabResult = ProceduralMapGenerator.generate(_make_config(202608))
	var res_b: LabResult = ProceduralMapGenerator.generate(_make_config(202608))
	ctx.assert_true(res_a.ok)
	ctx.assert_true(res_b.ok)

	var map_a: MapData = res_a.value as MapData
	var map_b: MapData = res_b.value as MapData
	var hash_a: String = map_a.compute_checksum()
	var hash_b: String = map_b.compute_checksum()
	ctx.assert_eq(hash_a, hash_b, "identical seeds must generate byte-identical maps")
	ctx.assert_eq(map_a.start_pos, map_b.start_pos)
	ctx.assert_eq(map_a.exit_pos, map_b.exit_pos)
	ctx.record_metric("checksum_seed_202608", hash_a)
	ctx.record_metric("walkable_ratio", snappedf(map_a.get_walkable_ratio(), 0.001))


func _test_seed_variation(ctx: TestContext) -> void:
	var map_a: MapData = ProceduralMapGenerator.generate(_make_config(101)).value as MapData
	var map_b: MapData = ProceduralMapGenerator.generate(_make_config(202)).value as MapData
	ctx.assert_ne(
		map_a.compute_checksum(),
		map_b.compute_checksum(),
		"different seeds should yield distinct maps"
	)


func _test_solid_border(ctx: TestContext) -> void:
	var cfg: MapConfig = _make_config(777, 28, 20)
	cfg.border_thickness = 2
	var res: LabResult = ProceduralMapGenerator.generate(cfg)
	ctx.assert_true(res.ok)
	var map: MapData = res.value as MapData
	ctx.assert_true(map.has_solid_border(2), "border of thickness 2 must remain WALL")


func _test_connectivity_multi_seed(ctx: TestContext) -> void:
	var seeds: Array[int] = [1, 42, 99, 1337, 9001]
	var total_corridors: int = 0
	for s: int in seeds:
		var res: LabResult = ProceduralMapGenerator.generate(_make_config(s, 32, 24))
		ctx.assert_true(res.ok, "seed %d should succeed" % [s])
		var map: MapData = res.value as MapData
		ctx.assert_true(map.is_fully_connected(), "seed %d map must be fully connected" % [s])
		ctx.assert_gt(map.get_walkable_count(), 1, "seed %d map must have walkable tiles" % [s])
		total_corridors += map.regions_connected
	ctx.record_metric("corridors_carved_total", total_corridors)


func _test_start_exit_and_path(ctx: TestContext) -> void:
	var map: MapData = ProceduralMapGenerator.generate(_make_config(1337, 32, 24)).value as MapData
	ctx.assert_eq(map.count_tiles(MapData.Tile.START), 1)
	ctx.assert_eq(map.count_tiles(MapData.Tile.EXIT), 1)
	ctx.assert_ne(map.start_pos, map.exit_pos)

	var path: Array[Vector2i] = map.find_path(map.start_pos, map.exit_pos)
	ctx.assert_gt(path.size(), 1, "valid path must exist from START to EXIT")
	ctx.assert_eq(path[0], map.start_pos)
	ctx.assert_eq(path[path.size() - 1], map.exit_pos)

	for i: int in range(path.size() - 1):
		var step_dist: int = absi(path[i + 1].x - path[i].x) + absi(path[i + 1].y - path[i].y)
		ctx.assert_eq(step_dist, 1, "path steps must be 4-connected")
		ctx.assert_true(map.is_walkable(path[i].x, path[i].y))
	ctx.record_metric("start_exit_path_length", path.size())


func _test_ascii_export(ctx: TestContext) -> void:
	var map: MapData = ProceduralMapGenerator.generate(_make_config(55, 16, 12)).value as MapData
	var lines: PackedStringArray = map.to_ascii().split("\n")
	ctx.assert_eq(lines.size(), 12)
	for line: String in lines:
		ctx.assert_eq(line.length(), 16)
	ctx.assert_has(map.to_ascii(), "S")
	ctx.assert_has(map.to_ascii(), "E")
