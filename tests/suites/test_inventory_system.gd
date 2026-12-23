extends LabTestCase
## Test suite for InventorySystem covering stacking, capacity, weight, atomic transfers, and tags.


func get_suite_name() -> String:
	return "InventorySystem"


func get_tests() -> Dictionary:
	return {
		"register_and_validate_items": _test_register_and_validate,
		"stacking_across_multiple_slots": _test_stacking,
		"atomic_vs_partial_add": _test_atomic_vs_partial,
		"weight_limit_enforcement": _test_weight_limit,
		"remove_items_and_slot_release": _test_remove_items,
		"atomic_transfer_between_inventories": _test_transfer,
		"swap_slots_and_bounds_check": _test_swap_slots,
		"tag_search_and_clear": _test_tags_and_clear,
		"signals_emitted_accurately": _test_signals,
	}


func _make_default_inventory(slots: int = 4, weight_cap: float = 0.0) -> InventorySystem:
	var inv := InventorySystem.new(slots, weight_cap)
	inv.register_item(InventoryItem.new("potion", "Health Potion", 5, 0.5, PackedStringArray(["consumable", "healing"])))
	inv.register_item(InventoryItem.new("sword", "Iron Sword", 1, 3.0, PackedStringArray(["weapon", "metal"])))
	inv.register_item(InventoryItem.new("ore", "Copper Ore", 10, 1.0, PackedStringArray(["material", "metal"])))
	return inv


func _test_register_and_validate(ctx: TestContext) -> void:
	var inv := InventorySystem.new(4)
	ctx.assert_false(inv.register_item(null).ok)
	ctx.assert_false(inv.register_item(InventoryItem.new("", "No ID", 1, 0.0)).ok)
	ctx.assert_false(inv.register_item(InventoryItem.new("bad_stack", "Bad", 0, 0.0)).ok)
	ctx.assert_false(inv.register_item(InventoryItem.new("bad_weight", "Bad", 1, -1.0)).ok)
	ctx.assert_false(inv.add_item("unknown_item", 1).ok)
	ctx.assert_true(inv.register_item(InventoryItem.new("key", "Brass Key", 1, 0.1)).ok)
	ctx.assert_true(inv.has_definition("key"))


func _test_stacking(ctx: TestContext) -> void:
	var inv: InventorySystem = _make_default_inventory(4)
	var res: LabResult = inv.add_item("potion", 12)
	ctx.assert_true(res.ok)
	ctx.assert_eq(inv.get_item_count("potion"), 12)
	ctx.assert_eq(inv.get_used_slots(), 3, "12 potions with max_stack=5 use 3 slots")
	ctx.assert_eq(inv.get_free_slots(), 1)
	ctx.assert_approx(inv.get_total_weight(), 6.0)

	# Adding 3 fills the existing partial slot without consuming the 4th slot.
	ctx.assert_true(inv.add_item("potion", 3).ok)
	ctx.assert_eq(inv.get_item_count("potion"), 15)
	ctx.assert_eq(inv.get_used_slots(), 3)


func _test_atomic_vs_partial(ctx: TestContext) -> void:
	var inv: InventorySystem = _make_default_inventory(2)
	ctx.assert_true(inv.add_item("potion", 7).ok) # capacity left: 3

	var atomic_fail: LabResult = inv.add_item("potion", 5, false)
	ctx.assert_false(atomic_fail.ok, "atomic add exceeding capacity must fail")
	ctx.assert_eq(inv.get_item_count("potion"), 7, "inventory unchanged after failed atomic add")

	var partial_ok: LabResult = inv.add_item("potion", 5, true)
	ctx.assert_true(partial_ok.ok)
	var payload: Dictionary = partial_ok.value as Dictionary
	ctx.assert_eq(int(payload["added"]), 3)
	ctx.assert_eq(int(payload["leftover"]), 2)
	ctx.assert_eq(inv.get_item_count("potion"), 10)


func _test_weight_limit(ctx: TestContext) -> void:
	var inv: InventorySystem = _make_default_inventory(10, 10.0)
	ctx.assert_true(inv.add_item("sword", 2).ok) # weight 6.0
	ctx.assert_approx(inv.get_total_weight(), 6.0)

	ctx.assert_false(inv.add_item("sword", 2).ok, "would weigh 12.0 > 10.0")
	ctx.assert_true(inv.add_item("ore", 4).ok, "weight reaches exact 10.0 limit")
	ctx.assert_approx(inv.get_total_weight(), 10.0)
	ctx.assert_false(inv.add_item("potion", 1).ok, "over weight cap even with free slots")


func _test_remove_items(ctx: TestContext) -> void:
	var inv: InventorySystem = _make_default_inventory(4)
	inv.add_item("potion", 12) # slots: 5, 5, 2
	ctx.assert_false(inv.remove_item("potion", 0).ok)
	ctx.assert_false(inv.remove_item("potion", 99).ok, "insufficient remove must fail atomically")
	ctx.assert_eq(inv.get_item_count("potion"), 12)

	ctx.assert_true(inv.remove_item("potion", 7).ok)
	ctx.assert_eq(inv.get_item_count("potion"), 5)
	ctx.assert_eq(inv.get_used_slots(), 1, "two emptied slots must be released")


func _test_transfer(ctx: TestContext) -> void:
	var src: InventorySystem = _make_default_inventory(4)
	var dst := InventorySystem.new(2, 5.0)
	src.add_item("ore", 8)
	src.add_item("sword", 1)

	ctx.assert_false(src.transfer_to(src, "ore", 1).ok, "self-transfer forbidden")
	ctx.assert_false(src.transfer_to(null, "ore", 1).ok, "null target forbidden")
	ctx.assert_false(src.transfer_to(dst, "ore", 6).ok, "exceeds target weight 5.0")
	ctx.assert_eq(src.get_item_count("ore"), 8, "source unchanged after failed transfer")
	ctx.assert_eq(dst.get_item_count("ore"), 0)

	ctx.assert_true(src.transfer_to(dst, "ore", 5).ok)
	ctx.assert_eq(src.get_item_count("ore"), 3)
	ctx.assert_eq(dst.get_item_count("ore"), 5)
	ctx.assert_approx(dst.get_total_weight(), 5.0)


func _test_swap_slots(ctx: TestContext) -> void:
	var inv: InventorySystem = _make_default_inventory(3)
	inv.add_item("sword", 1)
	inv.add_item("potion", 2)
	ctx.assert_false(inv.swap_slots(-1, 0).ok)
	ctx.assert_false(inv.swap_slots(0, 3).ok)
	ctx.assert_true(inv.swap_slots(0, 2).ok)

	var snap: Array[Dictionary] = inv.get_slots_snapshot()
	ctx.assert_eq(str(snap[0]["item_id"]), "")
	ctx.assert_eq(str(snap[2]["item_id"]), "sword")
	ctx.assert_eq(int(snap[2]["count"]), 1)


func _test_tags_and_clear(ctx: TestContext) -> void:
	var inv: InventorySystem = _make_default_inventory(4)
	inv.add_item("sword", 1)
	inv.add_item("ore", 3)
	inv.add_item("potion", 2)

	var metal_items: PackedStringArray = inv.find_by_tag("metal")
	ctx.assert_eq(metal_items.size(), 2)
	ctx.assert_eq(metal_items[0], "ore")
	ctx.assert_eq(metal_items[1], "sword")

	inv.clear()
	ctx.assert_eq(inv.get_used_slots(), 0)
	ctx.assert_eq(inv.get_free_slots(), 4)
	ctx.assert_approx(inv.get_total_weight(), 0.0)


func _test_signals(ctx: TestContext) -> void:
	var inv: InventorySystem = _make_default_inventory(3)
	ctx.watch_signal(inv, &"item_added")
	ctx.watch_signal(inv, &"item_removed")
	ctx.watch_signal(inv, &"slot_changed")
	ctx.watch_signal(inv, &"inventory_cleared")

	inv.add_item("potion", 6) # touches 2 slots
	ctx.assert_signal_emitted(inv, &"item_added", 1)
	ctx.assert_signal_emitted(inv, &"slot_changed", 2)
	inv.remove_item("potion", 2)
	ctx.assert_signal_emitted(inv, &"item_removed", 1)
	inv.clear()
	ctx.assert_signal_emitted(inv, &"inventory_cleared", 1)
