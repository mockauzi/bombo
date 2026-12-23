class_name MapData
extends RefCounted
## Compact grid representation for generated 2D procedural maps.

enum Tile {
	WALL = 0,
	FLOOR = 1,
	START = 2,
	EXIT = 3,
}

var width: int = 0
var height: int = 0
var seed_value: int = 0
var tiles: PackedByteArray = PackedByteArray()
var start_pos: Vector2i = Vector2i(-1, -1)
var exit_pos: Vector2i = Vector2i(-1, -1)
var regions_connected: int = 0


func _init(map_width: int = 0, map_height: int = 0, map_seed: int = 0) -> void:
	width = maxi(0, map_width)
	height = maxi(0, map_height)
	seed_value = map_seed
	tiles.resize(width * height)
	tiles.fill(Tile.WALL)


func is_in_bounds(x: int, y: int) -> bool:
	return x >= 0 and x < width and y >= 0 and y < height


func get_tile(x: int, y: int) -> int:
	if not is_in_bounds(x, y):
		return Tile.WALL
	return int(tiles[y * width + x])


func set_tile(x: int, y: int, tile_type: int) -> void:
	if not is_in_bounds(x, y):
		return
	tiles[y * width + x] = tile_type


func is_walkable(x: int, y: int) -> bool:
	if not is_in_bounds(x, y):
		return false
	return get_tile(x, y) != Tile.WALL


func count_tiles(tile_type: int) -> int:
	var count: int = 0
	for b: int in tiles:
		if b == tile_type:
			count += 1
	return count


func get_walkable_count() -> int:
	var count: int = 0
	for b: int in tiles:
		if b != Tile.WALL:
			count += 1
	return count


func get_walkable_ratio() -> float:
	if tiles.is_empty():
		return 0.0
	return float(get_walkable_count()) / float(tiles.size())


func has_solid_border(thickness: int = 1) -> bool:
	for y: int in range(height):
		for x: int in range(width):
			var on_border: bool = (
				x < thickness
				or x >= width - thickness
				or y < thickness
				or y >= height - thickness
			)
			if on_border and get_tile(x, y) != Tile.WALL:
				return false
	return true


func compute_checksum() -> String:
	var payload: String = "%dx%d|%d|%d,%d|%d,%d|" % [
		width,
		height,
		seed_value,
		start_pos.x,
		start_pos.y,
		exit_pos.x,
		exit_pos.y,
	]
	var bytes: PackedByteArray = payload.to_utf8_buffer()
	bytes.append_array(tiles)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()


func bfs_distances(origin: Vector2i) -> Dictionary:
	var distances: Dictionary = {}
	if not is_walkable(origin.x, origin.y):
		return distances

	var queue: Array[Vector2i] = [origin]
	var head: int = 0
	distances[origin] = 0

	var dirs: Array[Vector2i] = [
		Vector2i(1, 0),
		Vector2i(-1, 0),
		Vector2i(0, 1),
		Vector2i(0, -1),
	]

	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		var current_dist: int = int(distances[current])
		for d: Vector2i in dirs:
			var next_pos: Vector2i = current + d
			if is_walkable(next_pos.x, next_pos.y) and not distances.has(next_pos):
				distances[next_pos] = current_dist + 1
				queue.append(next_pos)

	return distances


func is_fully_connected() -> bool:
	var total_walkable: int = get_walkable_count()
	if total_walkable == 0:
		return false
	var origin: Vector2i = start_pos
	if not is_walkable(origin.x, origin.y):
		for y: int in range(height):
			for x: int in range(width):
				if is_walkable(x, y):
					origin = Vector2i(x, y)
					break
			if is_walkable(origin.x, origin.y):
				break
	var reachable: Dictionary = bfs_distances(origin)
	return reachable.size() == total_walkable


func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if not is_walkable(from.x, from.y) or not is_walkable(to.x, to.y):
		return path
	if from == to:
		path.append(from)
		return path

	var queue: Array[Vector2i] = [from]
	var head: int = 0
	var came_from: Dictionary = {from: from}
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0),
		Vector2i(-1, 0),
		Vector2i(0, 1),
		Vector2i(0, -1),
	]

	var found: bool = false
	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		if current == to:
			found = true
			break
		for d: Vector2i in dirs:
			var next_pos: Vector2i = current + d
			if is_walkable(next_pos.x, next_pos.y) and not came_from.has(next_pos):
				came_from[next_pos] = current
				queue.append(next_pos)

	if not found:
		return path

	var step: Vector2i = to
	while step != from:
		path.append(step)
		step = came_from[step] as Vector2i
	path.append(from)
	path.reverse()
	return path


func to_ascii() -> String:
	var lines: PackedStringArray = PackedStringArray()
	for y: int in range(height):
		var row: String = ""
		for x: int in range(width):
			match get_tile(x, y):
				Tile.WALL:
					row += "#"
				Tile.FLOOR:
					row += "."
				Tile.START:
					row += "S"
				Tile.EXIT:
					row += "E"
				_:
					row += "?"
		lines.append(row)
	return "\n".join(lines)
