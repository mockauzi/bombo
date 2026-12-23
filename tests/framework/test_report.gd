class_name TestReport
extends RefCounted
## Collects structured test results and serializes them to JSON.

var started_at_utc: String = ""
var finished_at_utc: String = ""
var duration_ms: float = 0.0
var godot_version: Dictionary = {}
var suite_filter: String = ""
var test_filter: String = ""
var suites: Array[Dictionary] = []
var total_tests: int = 0
var passed_tests: int = 0
var failed_tests: int = 0
var total_assertions: int = 0


func add_suite_result(suite_result: Dictionary) -> void:
	suites.append(suite_result)
	total_tests += int(suite_result.get("total", 0))
	passed_tests += int(suite_result.get("passed", 0))
	failed_tests += int(suite_result.get("failed", 0))
	total_assertions += int(suite_result.get("assertions", 0))


func to_dict() -> Dictionary:
	return {
		"schema_version": LabConstants.REPORT_SCHEMA_VERSION,
		"lab": {
			"name": LabConstants.LAB_NAME,
			"version": LabConstants.LAB_VERSION,
		},
		"engine": {
			"string": str(godot_version.get("string", "")),
			"major": int(godot_version.get("major", 0)),
			"minor": int(godot_version.get("minor", 0)),
			"patch": int(godot_version.get("patch", 0)),
			"status": str(godot_version.get("status", "")),
			"hash": str(godot_version.get("hash", "")),
		},
		"started_at_utc": started_at_utc,
		"finished_at_utc": finished_at_utc,
		"duration_ms": duration_ms,
		"filters": {
			"suite": suite_filter,
			"test": test_filter,
		},
		"summary": {
			"suites": suites.size(),
			"total_tests": total_tests,
			"passed_tests": passed_tests,
			"failed_tests": failed_tests,
			"total_assertions": total_assertions,
			"status": "passed" if (failed_tests == 0 and total_tests > 0) else "failed",
		},
		"suites": suites,
	}


func write_json(output_path: String) -> LabResult:
	var resolved_path: String = output_path
	if not resolved_path.is_absolute_path() and not resolved_path.begins_with("res://") and not resolved_path.begins_with("user://"):
		resolved_path = ProjectSettings.globalize_path("res://").path_join(output_path)
	elif resolved_path.begins_with("res://") or resolved_path.begins_with("user://"):
		resolved_path = ProjectSettings.globalize_path(resolved_path)

	var parent_dir: String = resolved_path.get_base_dir()
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(parent_dir)
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		return LabResult.failure(
			"REPORT_DIR_ERROR",
			"Failed to create report directory '%s' (err=%d)" % [parent_dir, mk_err]
		)

	var file: FileAccess = FileAccess.open(resolved_path, FileAccess.WRITE)
	if file == null:
		return LabResult.failure(
			"REPORT_WRITE_ERROR",
			"Failed to open report file '%s' for writing (err=%d)" % [
				resolved_path,
				FileAccess.get_open_error(),
			]
		)

	file.store_string(JSON.stringify(to_dict(), "\t") + "\n")
	file.close()
	return LabResult.success(resolved_path)
