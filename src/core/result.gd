class_name LabResult
extends RefCounted
## Explicit success/error wrapper used across lab systems.

var ok: bool = false
var error_code: String = ""
var message: String = ""
var value: Variant = null


static func success(result_value: Variant = null, info_message: String = "") -> LabResult:
	var result := LabResult.new()
	result.ok = true
	result.value = result_value
	result.message = info_message
	return result


static func failure(code: String, error_message: String, result_value: Variant = null) -> LabResult:
	var result := LabResult.new()
	result.ok = false
	result.error_code = code
	result.message = error_message
	result.value = result_value
	return result


func to_dict() -> Dictionary:
	return {
		"ok": ok,
		"error_code": error_code,
		"message": message,
	}
