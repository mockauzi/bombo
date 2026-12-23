class_name TestRegistry
extends RefCounted
## Discovers test suites in res://tests/suites/ in deterministic alphabetical order.

const DEFAULT_SUITES_DIR: String = "res://tests/suites"


static func discover_suite_paths(suites_dir: String = DEFAULT_SUITES_DIR) -> PackedStringArray:
	var paths: Array[String] = []
	var dir: DirAccess = DirAccess.open(suites_dir)
	if dir == null:
		return PackedStringArray()

	dir.list_dir_begin()
	var file_name: String = dir.get_next()
	while not file_name.is_empty():
		if not dir.current_is_dir() and file_name.begins_with("test_") and file_name.ends_with(".gd"):
			paths.append(suites_dir.path_join(file_name))
		file_name = dir.get_next()
	dir.list_dir_end()

	paths.sort()
	return PackedStringArray(paths)


static func load_suites(suites_dir: String = DEFAULT_SUITES_DIR) -> LabResult:
	var paths: PackedStringArray = discover_suite_paths(suites_dir)
	if paths.is_empty():
		return LabResult.failure(
			"NO_SUITES_FOUND",
			"No test suites matching test_*.gd found in %s" % [suites_dir]
		)

	var suites: Array[LabTestCase] = []
	for path: String in paths:
		var script_res: Resource = load(path)
		if script_res == null or not (script_res is Script):
			return LabResult.failure("SUITE_LOAD_ERROR", "Failed to load suite script: %s" % [path])
		var instance: Variant = (script_res as Script).new()
		if not (instance is LabTestCase):
			return LabResult.failure(
				"INVALID_SUITE_TYPE",
				"Suite script does not extend LabTestCase: %s" % [path]
			)
		suites.append(instance as LabTestCase)

	return LabResult.success(suites)
