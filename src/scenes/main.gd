extends Node
## Entry scene for GDScript Specialist Lab v0.1.


func _ready() -> void:
	var info: Dictionary = Engine.get_version_info()
	print("%s v%s (Godot %s)" % [
		LabConstants.LAB_NAME,
		LabConstants.LAB_VERSION,
		info.get("string", "unknown"),
	])
	print("Run automated tests with: ./scripts/run_tests.sh")
