class_name InventoryItem
extends RefCounted
## Immutable-by-convention item definition registered in InventorySystem.

var id: String = ""
var display_name: String = ""
var max_stack: int = 1
var weight: float = 0.0
var tags: PackedStringArray = PackedStringArray()
var metadata: Dictionary = {}


func _init(
	item_id: String = "",
	item_name: String = "",
	stack_limit: int = 1,
	item_weight: float = 0.0,
	item_tags: PackedStringArray = PackedStringArray(),
	item_metadata: Dictionary = {}
) -> void:
	id = item_id
	display_name = item_name if not item_name.is_empty() else item_id
	max_stack = stack_limit
	weight = item_weight
	tags = item_tags.duplicate()
	metadata = item_metadata.duplicate(true)


func is_valid() -> bool:
	if id.strip_edges().is_empty():
		return false
	if max_stack < 1:
		return false
	if is_nan(weight) or is_inf(weight) or weight < 0.0:
		return false
	return true


func has_tag(tag: String) -> bool:
	return tags.has(tag)
