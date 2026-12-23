extends SceneTree
## Headless automated test runner for GDScript Specialist Lab v0.1.
##
## Usage:
##   godot --headless --path . --script res://tests/framework/test_runner.gd -- [options]
##
## Options:
##   --suite=<substring>   Run only suites whose name contains substring
##   --test=<substring>    Run only tests whose name contains substring
##   --report=<path>       Write structured JSON report to path
##   --verbose             Print passing tests as well as failures
##   --strict-version      Fail unless running Godot 4.8 stable


func _initialize() -> void:
	var exit_code: int = _run()
	quit(exit_code)


func _run() -> int:
	var opts: Dictionary = _parse_args(OS.get_cmdline_user_args())
	var version_info: Dictionary = Engine.get_version_info()
	var report := TestReport.new()
	report.godot_version = version_info
	report.suite_filter = str(opts["suite"])
	report.test_filter = str(opts["test"])
	report.started_at_utc = Time.get_datetime_string_from_system(true, true) + "Z"

	print("=== %s v%s ===" % [LabConstants.LAB_NAME, LabConstants.LAB_VERSION])
	print("Godot Version: %s" % [str(version_info.get("string", "unknown"))])

	if bool(opts["strict_version"]) and not _is_expected_godot_version(version_info):
		printerr("ERROR: Expected Godot %d.%d-%s, got %s" % [
			LabConstants.EXPECTED_GODOT_MAJOR,
			LabConstants.EXPECTED_GODOT_MINOR,
			LabConstants.EXPECTED_GODOT_STATUS,
			str(version_info.get("string", "unknown")),
		])
		return LabConstants.EXIT_CONFIG_ERROR

	var load_result: LabResult = TestRegistry.load_suites()
	if not load_result.ok:
		printerr("ERROR [%s]: %s" % [load_result.error_code, load_result.message])
		return LabConstants.EXIT_CONFIG_ERROR

	var suites: Array[LabTestCase] = load_result.value as Array[LabTestCase]
	var total_start_us: int = Time.get_ticks_usec()
	var suite_filter_lower: String = str(opts["suite"]).to_lower()
	var test_filter_lower: String = str(opts["test"]).to_lower()
	var verbose: bool = bool(opts["verbose"])

	for suite: LabTestCase in suites:
		var suite_name: String = suite.get_suite_name()
		if not suite_filter_lower.is_empty() and not suite_name.to_lower().contains(suite_filter_lower):
			continue

		var tests_map: Dictionary = suite.get_tests()
		var test_names: Array[String] = []
		for key_variant: Variant in tests_map.keys():
			var name_str: String = str(key_variant)
			if test_filter_lower.is_empty() or name_str.to_lower().contains(test_filter_lower):
				test_names.append(name_str)
		test_names.sort()

		if test_names.is_empty():
			continue

		print("\n[Suite] %s (%d tests)" % [suite_name, test_names.size()])
		var suite_start_us: int = Time.get_ticks_usec()
		var suite_passed: int = 0
		var suite_failed: int = 0
		var suite_assertions: int = 0
		var case_results: Array[Dictionary] = []

		for test_name: String in test_names:
			var test_callable: Callable = tests_map[test_name] as Callable
			var ctx := TestContext.new()
			var case_start_us: int = Time.get_ticks_usec()

			suite.before_each()
			if test_callable.is_valid():
				test_callable.call(ctx)
			else:
				ctx.fail("Test callable is invalid for '%s'" % [test_name])
			suite.after_each()
			ctx.cleanup()

			var case_duration_ms: float = float(Time.get_ticks_usec() - case_start_us) / 1000.0
			var passed: bool = not ctx.has_failures()
			suite_assertions += ctx.assertions
			if passed:
				suite_passed += 1
				if verbose:
					print("  PASS %s (%.2f ms, %d assertions)" % [test_name, case_duration_ms, ctx.assertions])
			else:
				suite_failed += 1
				print("  FAIL %s (%.2f ms)" % [test_name, case_duration_ms])
				for failure_msg: String in ctx.failures:
					print("       - %s" % [failure_msg])

			case_results.append({
				"name": test_name,
				"passed": passed,
				"duration_ms": snappedf(case_duration_ms, 0.001),
				"assertions": ctx.assertions,
				"failures": ctx.failures.duplicate(),
				"metrics": ctx.metrics.duplicate(true),
			})

		var suite_duration_ms: float = float(Time.get_ticks_usec() - suite_start_us) / 1000.0
		print("  -> %d/%d passed (%.2f ms, %d assertions)" % [
			suite_passed,
			test_names.size(),
			suite_duration_ms,
			suite_assertions,
		])

		report.add_suite_result({
			"name": suite_name,
			"total": test_names.size(),
			"passed": suite_passed,
			"failed": suite_failed,
			"assertions": suite_assertions,
			"duration_ms": snappedf(suite_duration_ms, 0.001),
			"tests": case_results,
		})

	report.duration_ms = snappedf(float(Time.get_ticks_usec() - total_start_us) / 1000.0, 0.001)
	report.finished_at_utc = Time.get_datetime_string_from_system(true, true) + "Z"

	var report_path: String = str(opts["report"])
	if not report_path.is_empty():
		var write_res: LabResult = report.write_json(report_path)
		if write_res.ok:
			print("\nReport written: %s" % [str(write_res.value)])
		else:
			printerr("ERROR [%s]: %s" % [write_res.error_code, write_res.message])
			return LabConstants.EXIT_CONFIG_ERROR

	print("\n=== Summary ===")
	print("Suites: %d | Tests: %d | Passed: %d | Failed: %d | Assertions: %d | Duration: %.2f ms" % [
		report.suites.size(),
		report.total_tests,
		report.passed_tests,
		report.failed_tests,
		report.total_assertions,
		report.duration_ms,
	])

	if report.total_tests == 0:
		printerr("ERROR: No tests matched the current filters.")
		return LabConstants.EXIT_CONFIG_ERROR

	if report.failed_tests > 0:
		print("RESULT: FAILED")
		return LabConstants.EXIT_TEST_FAILURE

	print("RESULT: PASSED")
	return LabConstants.EXIT_OK


func _is_expected_godot_version(version_info: Dictionary) -> bool:
	return (
		int(version_info.get("major", 0)) == LabConstants.EXPECTED_GODOT_MAJOR
		and int(version_info.get("minor", 0)) == LabConstants.EXPECTED_GODOT_MINOR
		and str(version_info.get("status", "")) == LabConstants.EXPECTED_GODOT_STATUS
	)


func _parse_args(args: PackedStringArray) -> Dictionary:
	var parsed: Dictionary = {
		"suite": "",
		"test": "",
		"report": "",
		"verbose": false,
		"strict_version": false,
	}
	for arg: String in args:
		if arg == "--verbose":
			parsed["verbose"] = true
		elif arg == "--strict-version":
			parsed["strict_version"] = true
		elif arg.begins_with("--suite="):
			parsed["suite"] = arg.trim_prefix("--suite=")
		elif arg.begins_with("--test="):
			parsed["test"] = arg.trim_prefix("--test=")
		elif arg.begins_with("--report="):
			parsed["report"] = arg.trim_prefix("--report=")
	return parsed
