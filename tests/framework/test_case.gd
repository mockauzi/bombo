class_name LabTestCase
extends RefCounted
## Base class for all GDScript Specialist Lab test suites.
##
## Subclasses live under res://tests/suites/test_*.gd and implement
## get_suite_name() and get_tests().


func get_suite_name() -> String:
	return "UnnamedSuite"


func get_tests() -> Dictionary:
	return {}


func before_each() -> void:
	pass


func after_each() -> void:
	pass
