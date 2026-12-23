class_name MeshSpec
extends RefCounted
## Parameters for deterministic procedural 3D heightfield mesh generation.

var width_segments: int = 8
var depth_segments: int = 8
var size_x: float = 10.0
var size_z: float = 10.0
var height_scale: float = 1.5
var frequency: float = 0.6
var seed_value: int = 42


func validate() -> LabResult:
	if width_segments < 1 or depth_segments < 1:
		return LabResult.failure("INVALID_SEGMENTS", "Segment counts must be >= 1")
	if width_segments > 256 or depth_segments > 256:
		return LabResult.failure("SEGMENTS_TOO_HIGH", "Segment counts must be <= 256")
	if is_nan(size_x) or is_inf(size_x) or size_x <= 0.0:
		return LabResult.failure("INVALID_SIZE_X", "size_x must be finite and > 0")
	if is_nan(size_z) or is_inf(size_z) or size_z <= 0.0:
		return LabResult.failure("INVALID_SIZE_Z", "size_z must be finite and > 0")
	if is_nan(height_scale) or is_inf(height_scale) or height_scale < 0.0:
		return LabResult.failure("INVALID_HEIGHT_SCALE", "height_scale must be finite and >= 0")
	if is_nan(frequency) or is_inf(frequency) or frequency <= 0.0:
		return LabResult.failure("INVALID_FREQUENCY", "frequency must be finite and > 0")
	return LabResult.success()
