class_name ProceduralMapGenerator
extends RefCounted
## Deterministic procedural cave/room map generator using cellular automata and BFS.


static func generate(config: MapConfig) -> LabResult:
	if config == null:
		return LabResult.failure("NULL_CONFIG", "MapConfig cannot be null")
	var validation: LabResult = config.validate()
	if not validation.ok:
		return validation

	var rng := RandomNumberGenerator.new()
	rng.seed = config.seed_value

	var map := MapData.new(config.width, config.height, config.seed_value)
	var border: int = config.border_thickness

	# Step 1: Deterministic random fill inside solid border.
	for y: int in range(config.height):
		for x: int in range(config.width):
			if x < border or x >= config.width - border or y < border or y >= config.height - border:
				map.set_tile(x, y, MapData.Tile.WALL)
			elif rng.randf() < config.fill_probability:
				map.set_tile(x, y, MapData.Tile.WALL)
			else:
				map.set_tile(x, y, MapData.Tile.FLOOR)

	# Step 2: Cellular automata smoothing with double buffer.
	for _step: int in range(config.smoothing_steps):
		var next_tiles: PackedByteArray = map.tiles.duplicate()
		for y: int in range(border, config.height - border):
			for x: int in range(border, config.width - border):
				var wall_neighbors: int = _count_wall_neighbors(map, x, y)
				if wall_neighbors >= config.wall_threshold:
					next_tiles[y * config.width + x] = MapData.Tile.WALL
				elif wall_neighbors <= config.wall_threshold - 2:
					next_tiles[y * config.width + x] = MapData.Tile.FLOOR
		map.tiles = next_tiles

	# Ensure border stays sealed.
	_enforce_border(map, border)

	# Guarantee at least a small central floor patch for extreme seeds.
	if map.get_walkable_count() < 2:
		var cx: int = config.width / 2
		var cy: int = config.height / 2
		map.set_tile(cx, cy, MapData.Tile.FLOOR)
		map.set_tile(mini(cx + 1, config.width - border - 1), cy, MapData.Tile.FLOOR)

	# Step 3: Connect isolated floor regions deterministically.
	if config.ensure_connectivity:
		map.regions_connected = _connect_all_regions(map, border)

	# Step 4: Place START and EXIT at maximally separated walkable cells (double BFS).
	var first_floor: Vector2i = _find_first_floor(map)
	if first_floor == Vector2i(-1, -1):
		return LabResult.failure("NO_FLOOR_TILES", "Generated map contains no walkable tiles")

	var dist_from_first: Dictionary = map.bfs_distances(first_floor)
	var start_cell: Vector2i = _find_farthest_cell(dist_from_first, first_floor)
	var dist_from_start: Dictionary = map.bfs_distances(start_cell)
	var exit_cell: Vector2i = _find_farthest_cell(dist_from_start, start_cell)

	map.start_pos = start_cell
	map.exit_pos = exit_cell
	map.set_tile(start_cell.x, start_cell.y, MapData.Tile.START)
	if exit_cell != start_cell:
		map.set_tile(exit_cell.x, exit_cell.y, MapData.Tile.EXIT)

	return LabResult.success(map)


static func _count_wall_neighbors(map: MapData, cx: int, cy: int) -> int:
	var walls: int = 0
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			if map.get_tile(cx + dx, cy + dy) == MapData.Tile.WALL:
				walls += 1
	return walls


static func _enforce_border(map: MapData, thickness: int) -> void:
	for y: int in range(map.height):
		for x: int in range(map.width):
			if x < thickness or x >= map.width - thickness or y < thickness or y >= map.height - thickness:
				map.set_tile(x, y, MapData.Tile.WALL)


static func _find_first_floor(map: MapData) -> Vector2i:
	for y: int in range(map.height):
		for x: int in range(map.width):
			if map.is_walkable(x, y):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


static func _find_farthest_cell(distances: Dictionary, fallback: Vector2i) -> Vector2i:
	var best_cell: Vector2i = fallback
	var best_dist: int = -1
	for cell_variant: Variant in distances.keys():
		var cell: Vector2i = cell_variant as Vector2i
		var dist: int = int(distances[cell])
		if dist > best_dist:
			best_dist = dist
			best_cell = cell
		elif dist == best_dist:
			# Deterministic tie-breaker by row-major order.
			if cell.y < best_cell.y or (cell.y == best_cell.y and cell.x < best_cell.x):
				best_cell = cell
	return best_cell


static func _connect_all_regions(map: MapData, border: int) -> int:
	var regions: Array[Array] = _extract_regions(map)
	if regions.size() <= 1:
		return 0

	# Sort largest region first; deterministic tie-breaker by first cell.
	regions.sort_custom(func(a: Array, b: Array) -> bool:
		if a.size() != b.size():
			return a.size() > b.size()
		var pa: Vector2i = a[0] as Vector2i
		var pb: Vector2i = b[0] as Vector2i
		if pa.y != pb.y:
			return pa.y < pb.y
		return pa.x < pb.x
	)

	var main_region: Array = regions[0]
	var corridors_carved: int = 0
	for r_idx: int in range(1, regions.size()):
		var secondary: Array = regions[r_idx]
		var pair: Array[Vector2i] = _find_closest_pair(main_region, secondary)
		_carve_corridor(map, pair[0], pair[1], border)
		main_region.append_array(secondary)
		corridors_carved += 1
	return corridors_carved


static func _extract_regions(map: MapData) -> Array[Array]:
	var visited: Dictionary = {}
	var regions: Array[Array] = []
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0),
		Vector2i(-1, 0),
		Vector2i(0, 1),
		Vector2i(0, -1),
	]

	for y: int in range(map.height):
		for x: int in range(map.width):
			var start := Vector2i(x, y)
			if not map.is_walkable(x, y) or visited.has(start):
				continue
			var region: Array = []
			var queue: Array[Vector2i] = [start]
			var head: int = 0
			visited[start] = true
			while head < queue.size():
				var current: Vector2i = queue[head]
				head += 1
				region.append(current)
				for d: Vector2i in dirs:
					var next_pos: Vector2i = current + d
					if map.is_walkable(next_pos.x, next_pos.y) and not visited.has(next_pos):
						visited[next_pos] = true
						queue.append(next_pos)
			regions.append(region)

	return regions


static func _find_closest_pair(region_a: Array, region_b: Array) -> Array[Vector2i]:
	var best_a: Vector2i = region_a[0] as Vector2i
	var best_b: Vector2i = region_b[0] as Vector2i
	var best_dist_sq: int = best_a.distance_squared_to(best_b)
	for a_var: Variant in region_a:
		var a: Vector2i = a_var as Vector2i
		for b_var: Variant in region_b:
			var b: Vector2i = b_var as Vector2i
			var d_sq: int = a.distance_squared_to(b)
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				best_a = a
				best_b = b
	return [best_a, best_b]


static func _carve_corridor(map: MapData, from: Vector2i, to: Vector2i, border: int) -> void:
	var min_x: int = border
	var max_x: int = map.width - border - 1
	var min_y: int = border
	var max_y: int = map.height - border - 1

	var x: int = clampi(from.x, min_x, max_x)
	var y: int = clampi(from.y, min_y, max_y)
	var target_x: int = clampi(to.x, min_x, max_x)
	var target_y: int = clampi(to.y, min_y, max_y)

	while x != target_x:
		map.set_tile(x, y, MapData.Tile.FLOOR)
		x += 1 if target_x > x else -1
	while y != target_y:
		map.set_tile(x, y, MapData.Tile.FLOOR)
		y += 1 if target_y > y else -1
	map.set_tile(target_x, target_y, MapData.Tile.FLOOR)
