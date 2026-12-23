class_name TestContext
extends RefCounted
## Assertion and signal-capture context passed to each test method.

var assertions: int = 0
var failures: Array[String] = []
var metrics: Dictionary = {}
var _signal_records: Dictionary = {}
var _connected_signals: Array[Dictionary] = []


func fail(message: String) -> void:
	assertions += 1
	failures.append(message)


func record_metric(key: String, value: Variant) -> void:
	metrics[key] = value


func assert_true(condition: bool, message: String = "Expected condition to be true") -> bool:
	assertions += 1
	if not condition:
		failures.append(message)
		return false
	return true


func assert_false(condition: bool, message: String = "Expected condition to be false") -> bool:
	assertions += 1
	if condition:
		failures.append(message)
		return false
	return true


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> bool:
	assertions += 1
	if actual != expected:
		var detail: String = "Expected <%s> but got <%s>" % [str(expected), str(actual)]
		failures.append(detail if message.is_empty() else "%s (%s)" % [message, detail])
		return false
	return true


func assert_ne(actual: Variant, not_expected: Variant, message: String = "") -> bool:
	assertions += 1
	if actual == not_expected:
		var detail: String = "Expected value != <%s>" % [str(not_expected)]
		failures.append(detail if message.is_empty() else "%s (%s)" % [message, detail])
		return false
	return true


func assert_approx(
	actual: float,
	expected: float,
	tolerance: float = 0.0001,
	message: String = ""
) -> bool:
	assertions += 1
	if is_nan(actual) or is_inf(actual) or absf(actual - expected) > tolerance:
		var detail: String = "Expected ~%f (+/- %f) but got %f" % [expected, tolerance, actual]
		failures.append(detail if message.is_empty() else "%s (%s)" % [message, detail])
		return false
	return true


func assert_gt(actual: float, bound: float, message: String = "") -> bool:
	assertions += 1
	if not (actual > bound):
		var detail: String = "Expected %f > %f" % [actual, bound]
		failures.append(detail if message.is_empty() else "%s (%s)" % [message, detail])
		return false
	return true


func assert_ge(actual: float, bound: float, message: String = "") -> bool:
	assertions += 1
	if not (actual >= bound):
		var detail: String = "Expected %f >= %f" % [actual, bound]
		failures.append(detail if message.is_empty() else "%s (%s)" % [message, detail])
		return false
	return true


func assert_lt(actual: float, bound: float, message: String = "") -> bool:
	assertions += 1
	if not (actual < bound):
		var detail: String = "Expected %f < %f" % [actual, bound]
		failures.append(detail if message.is_empty() else "%s (%s)" % [message, detail])
		return false
	return true


func assert_le(actual: float, bound: float, message: String = "") -> bool:
	assertions += 1
	if not (actual <= bound):
		var detail: String = "Expected %f <= %f" % [actual, bound]
		failures.append(detail if message.is_empty() else "%s (%s)" % [message, detail])
		return false
	return true


func assert_not_null(value: Variant, message: String = "Expected value to be non-null") -> bool:
	assertions += 1
	if value == null:
		failures.append(message)
		return false
	return true


func assert_null(value: Variant, message: String = "Expected value to be null") -> bool:
	assertions += 1
	if value != null:
		failures.append("%s (got <%s>)" % [message, str(value)])
		return false
	return true


func assert_has(container: Variant, key: Variant, message: String = "") -> bool:
	assertions += 1
	var found: bool = false
	if container is Dictionary:
		found = (container as Dictionary).has(key)
	elif container is Array:
		found = (container as Array).has(key)
	elif container is String:
		found = (container as String).contains(str(key))
	if not found:
		var detail: String = "Expected container to contain <%s>" % [str(key)]
		failures.append(detail if message.is_empty() else "%s (%s)" % [message, detail])
		return false
	return true


func watch_signal(target: Object, signal_name: StringName) -> void:
	var key: String = _signal_key(target, signal_name)
	if _signal_records.has(key):
		return
	var events: Array = []
	_signal_records[key] = events
	var callback: Callable = func(
		a0: Variant = null,
		a1: Variant = null,
		a2: Variant = null,
		a3: Variant = null
	) -> void:
		events.append([a0, a1, a2, a3])
	target.connect(signal_name, callback)
	_connected_signals.append({
		"target": target,
		"signal_name": signal_name,
		"callback": callback,
	})


func get_signal_emit_count(target: Object, signal_name: StringName) -> int:
	var key: String = _signal_key(target, signal_name)
	if not _signal_records.has(key):
		return 0
	return (_signal_records[key] as Array).size()


func get_signal_events(target: Object, signal_name: StringName) -> Array:
	var key: String = _signal_key(target, signal_name)
	if not _signal_records.has(key):
		return []
	return _signal_records[key] as Array


func assert_signal_emitted(
	target: Object,
	signal_name: StringName,
	expected_count: int = -1,
	message: String = ""
) -> bool:
	assertions += 1
	var count: int = get_signal_emit_count(target, signal_name)
	if expected_count >= 0:
		if count != expected_count:
			var detail: String = "Signal '%s' expected %d emission(s), got %d" % [
				str(signal_name),
				expected_count,
				count,
			]
			failures.append(detail if message.is_empty() else "%s (%s)" % [message, detail])
			return false
		return true
	if count == 0:
		var detail: String = "Signal '%s' was never emitted" % [str(signal_name)]
		failures.append(detail if message.is_empty() else "%s (%s)" % [message, detail])
		return false
	return true


func assert_signal_not_emitted(
	target: Object,
	signal_name: StringName,
	message: String = ""
) -> bool:
	return assert_signal_emitted(
		target,
		signal_name,
		0,
		message if not message.is_empty() else "Signal '%s' should not have been emitted" % [str(signal_name)]
	)


func cleanup() -> void:
	for entry_variant: Variant in _connected_signals:
		var entry: Dictionary = entry_variant as Dictionary
		var target: Object = entry["target"] as Object
		var signal_name: StringName = entry["signal_name"] as StringName
		var callback: Callable = entry["callback"] as Callable
		if is_instance_valid(target) and target.is_connected(signal_name, callback):
			target.disconnect(signal_name, callback)
	_connected_signals.clear()
	_signal_records.clear()


func has_failures() -> bool:
	return not failures.is_empty()


func _signal_key(target: Object, signal_name: StringName) -> String:
	return "%d::%s" % [target.get_instance_id(), str(signal_name)]
