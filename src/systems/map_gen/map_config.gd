class_name MapConfig
extends RefCounted
## Configuration parameters for deterministic cellular-automata map generation.

var width: int = 32
var height: int = 24
var seed_value: int = 1337
var fill_probability: float = 0.45
var smoothing_steps: int = 4
var wall_threshold: int = 5
var border_thickness: int = 1
var ensure_connectivity: bool = true


func validate() -> LabResult:
	if width < 8 or height < 8:
		return LabResult.failure("INVALID_DIMENSIONS", "Map dimensions must be at least 8x8")
	if width > 512 or height > 512:
		return LabResult.failure("MAP_TOO_LARGE", "Map dimensions must not exceed 512x512")
	if is_nan(fill_probability) or fill_probability <= 0.05 or fill_probability >= 0.95:
		return LabResult.failure("INVALID_FILL_PROBABILITY", "fill_probability must be in (0.05, 0.95)")
	if smoothing_steps < 0 or smoothing_steps > 20:
		return LabResult.failure("INVALID_SMOOTHING_STEPS", "smoothing_steps must be in [0, 20]")
	if wall_threshold < 1 or wall_threshold > 8:
		return LabResult.failure("INVALID_WALL_THRESHOLD", "wall_threshold must be in [1, 8]")
	if border_thickness < 1 or border_thickness * 2 >= mini(width, height):
		return LabResult.failure("INVALID_BORDER", "border_thickness is too large for map size")
	return LabResult.success()
