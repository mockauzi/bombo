class_name InventorySystem
extends RefCounted
## Slot-based inventory with stacking, weight limits, atomic transfers, and signals.

signal item_added(item_id: String, amount: int, total_count: int)
signal item_removed(item_id: String, amount: int, total_count: int)
signal slot_changed(slot_index: int)
signal inventory_cleared

var max_slots: int = 16
var max_weight: float = 0.0 # 0.0 or less means unlimited weight.

var _catalog: Dictionary = {}
var _slots: Array[Dictionary] = []


func _init(slot_capacity: int = 16, weight_capacity: float = 0.0) -> void:
	max_slots = maxi(1, slot_capacity)
	max_weight = maxf(0.0, weight_capacity)
	_init_slots()


func register_item(item: InventoryItem) -> LabResult:
	if item == null or not item.is_valid():
		return LabResult.failure("INVALID_ITEM", "InventoryItem definition is invalid")
	_catalog[item.id] = item
	return LabResult.success(item.id)


func has_definition(item_id: String) -> bool:
	return _catalog.has(item_id)


func get_definition(item_id: String) -> InventoryItem:
	if not _catalog.has(item_id):
		return null
	return _catalog[item_id] as InventoryItem


func add_item(item_id: String, amount: int, allow_partial: bool = false) -> LabResult:
	if not _catalog.has(item_id):
		return LabResult.failure("UNKNOWN_ITEM", "Item not registered: %s" % [item_id])
	if amount <= 0:
		return LabResult.failure("INVALID_AMOUNT", "Amount must be > 0")

	var item: InventoryItem = _catalog[item_id] as InventoryItem
	var max_fit: int = _compute_max_fit(item)
	if max_fit == 0:
		return LabResult.failure("NO_CAPACITY", "Insufficient slots or weight capacity for %s" % [item_id], 0)

	var to_add: int = amount
	if amount > max_fit:
		if not allow_partial:
			return LabResult.failure(
				"INSUFFICIENT_CAPACITY",
				"Cannot fit %d of %s (capacity: %d)" % [amount, item_id, max_fit],
				max_fit
			)
		to_add = max_fit

	var remaining: int = to_add
	var changed_indices: Array[int] = []

	# Fill existing partial stacks first.
	for i: int in range(_slots.size()):
		if remaining <= 0:
			break
		var slot: Dictionary = _slots[i]
		if str(slot["item_id"]) == item_id and int(slot["count"]) < item.max_stack:
			var space: int = item.max_stack - int(slot["count"])
			var added: int = mini(space, remaining)
			slot["count"] = int(slot["count"]) + added
			remaining -= added
			changed_indices.append(i)

	# Place leftovers into empty slots.
	for i: int in range(_slots.size()):
		if remaining <= 0:
			break
		var slot: Dictionary = _slots[i]
		if str(slot["item_id"]).is_empty():
			var added: int = mini(item.max_stack, remaining)
			slot["item_id"] = item_id
			slot["count"] = added
			remaining -= added
			changed_indices.append(i)

	for idx: int in changed_indices:
		slot_changed.emit(idx)

	var actually_added: int = to_add - remaining
	var total: int = get_item_count(item_id)
	item_added.emit(item_id, actually_added, total)
	return LabResult.success({
		"added": actually_added,
		"leftover": amount - actually_added,
		"total": total,
	})


func remove_item(item_id: String, amount: int) -> LabResult:
	if amount <= 0:
		return LabResult.failure("INVALID_AMOUNT", "Amount must be > 0")
	var current_total: int = get_item_count(item_id)
	if current_total < amount:
		return LabResult.failure(
			"INSUFFICIENT_ITEMS",
			"Requested %d of %s but only %d available" % [amount, item_id, current_total],
			current_total
		)

	var remaining: int = amount
	var changed_indices: Array[int] = []
	# Remove from the last slots first so earlier full stacks stay tidy.
	for i: int in range(_slots.size() - 1, -1, -1):
		if remaining <= 0:
			break
		var slot: Dictionary = _slots[i]
		if str(slot["item_id"]) != item_id:
			continue
		var slot_count: int = int(slot["count"])
		var taken: int = mini(slot_count, remaining)
		var new_count: int = slot_count - taken
		slot["count"] = new_count
		if new_count == 0:
			slot["item_id"] = ""
		remaining -= taken
		changed_indices.append(i)

	for idx: int in changed_indices:
		slot_changed.emit(idx)

	var new_total: int = get_item_count(item_id)
	item_removed.emit(item_id, amount, new_total)
	return LabResult.success({
		"removed": amount,
		"total": new_total,
	})


func transfer_to(target: InventorySystem, item_id: String, amount: int) -> LabResult:
	if target == null:
		return LabResult.failure("INVALID_TARGET", "Target inventory is null")
	if target == self:
		return LabResult.failure("SAME_INVENTORY", "Cannot transfer to the same inventory")
	if amount <= 0:
		return LabResult.failure("INVALID_AMOUNT", "Amount must be > 0")
	if not has_item(item_id, amount):
		return LabResult.failure("INSUFFICIENT_ITEMS", "Source lacks %d of %s" % [amount, item_id])

	if not target.has_definition(item_id):
		var source_def: InventoryItem = get_definition(item_id)
		if source_def == null:
			return LabResult.failure("UNKNOWN_ITEM", "Item not registered: %s" % [item_id])
		var reg_res: LabResult = target.register_item(source_def)
		if not reg_res.ok:
			return reg_res

	var target_fit: int = target._compute_max_fit(target.get_definition(item_id))
	if target_fit < amount:
		return LabResult.failure(
			"TARGET_FULL",
			"Target cannot fit %d of %s (capacity: %d)" % [amount, item_id, target_fit]
		)

	var rm_res: LabResult = remove_item(item_id, amount)
	if not rm_res.ok:
		return rm_res
	var add_res: LabResult = target.add_item(item_id, amount)
	if not add_res.ok:
		# Roll back source removal to preserve atomicity.
		add_item(item_id, amount)
		return add_res
	return LabResult.success({"transferred": amount})


func swap_slots(index_a: int, index_b: int) -> LabResult:
	if index_a < 0 or index_a >= _slots.size() or index_b < 0 or index_b >= _slots.size():
		return LabResult.failure("INVALID_SLOT_INDEX", "Slot index out of bounds")
	if index_a == index_b:
		return LabResult.success()

	var temp: Dictionary = _slots[index_a].duplicate()
	_slots[index_a] = _slots[index_b].duplicate()
	_slots[index_b] = temp
	slot_changed.emit(index_a)
	slot_changed.emit(index_b)
	return LabResult.success()


func has_item(item_id: String, min_amount: int = 1) -> bool:
	return get_item_count(item_id) >= min_amount


func get_item_count(item_id: String) -> int:
	var total: int = 0
	for slot: Dictionary in _slots:
		if str(slot["item_id"]) == item_id:
			total += int(slot["count"])
	return total


func get_used_slots() -> int:
	var used: int = 0
	for slot: Dictionary in _slots:
		if not str(slot["item_id"]).is_empty():
			used += 1
	return used


func get_free_slots() -> int:
	return _slots.size() - get_used_slots()


func get_total_weight() -> float:
	var total: float = 0.0
	for slot: Dictionary in _slots:
		var item_id: String = str(slot["item_id"])
		if item_id.is_empty():
			continue
		var item: InventoryItem = _catalog.get(item_id) as InventoryItem
		if item != null:
			total += item.weight * float(int(slot["count"]))
	return total


func find_by_tag(tag: String) -> PackedStringArray:
	var found: Array[String] = []
	for slot: Dictionary in _slots:
		var item_id: String = str(slot["item_id"])
		if item_id.is_empty() or found.has(item_id):
			continue
		var item: InventoryItem = _catalog.get(item_id) as InventoryItem
		if item != null and item.has_tag(tag):
			found.append(item_id)
	found.sort()
	return PackedStringArray(found)


func get_slots_snapshot() -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	for slot: Dictionary in _slots:
		snapshot.append(slot.duplicate())
	return snapshot


func clear() -> void:
	_init_slots()
	inventory_cleared.emit()


func _init_slots() -> void:
	_slots.clear()
	for _i: int in range(max_slots):
		_slots.append({"item_id": "", "count": 0})


func _compute_max_fit(item: InventoryItem) -> int:
	if item == null:
		return 0
	var slot_fit: int = 0
	for slot: Dictionary in _slots:
		var slot_id: String = str(slot["item_id"])
		if slot_id == item.id:
			slot_fit += maxi(0, item.max_stack - int(slot["count"]))
		elif slot_id.is_empty():
			slot_fit += item.max_stack

	if max_weight <= 0.0 or item.weight <= 0.0:
		return slot_fit

	var available_weight: float = maxf(0.0, max_weight - get_total_weight())
	# Small epsilon avoids losing an exact fit to binary float representation.
	var weight_fit: int = int(floor((available_weight + 0.000001) / item.weight))
	return mini(slot_fit, weight_fit)
