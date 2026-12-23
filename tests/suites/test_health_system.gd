extends LabTestCase
## Test suite for HealthSystem covering damage, shields, healing, death, revive, and signals.


func get_suite_name() -> String:
	return "HealthSystem"


func get_tests() -> Dictionary:
	return {
		"initial_state_and_configuration": _test_initial_state,
		"invalid_configuration_rejected": _test_invalid_config,
		"damage_reduces_health_and_clamps_zero": _test_damage_and_clamp,
		"shield_absorbs_and_overflows_damage": _test_shield_absorption,
		"ignore_shield_bypasses_shield": _test_ignore_shield,
		"invulnerability_blocks_damage": _test_invulnerability,
		"invalid_damage_and_heal_inputs_ignored": _test_invalid_inputs,
		"heal_clamps_to_max_and_respects_death": _test_heal_rules,
		"death_emits_once_and_revive_restores": _test_death_and_revive,
		"set_max_health_and_reset": _test_set_max_health_and_reset,
	}


func _test_initial_state(ctx: TestContext) -> void:
	var hp := HealthSystem.new(120.0, 40.0)
	ctx.assert_approx(hp.max_health, 120.0)
	ctx.assert_approx(hp.current_health, 120.0)
	ctx.assert_approx(hp.max_shield, 40.0)
	ctx.assert_approx(hp.current_shield, 40.0)
	ctx.assert_true(hp.is_alive)
	ctx.assert_false(hp.invulnerable)
	ctx.assert_approx(hp.get_health_ratio(), 1.0)
	ctx.assert_approx(hp.get_shield_ratio(), 1.0)


func _test_invalid_config(ctx: TestContext) -> void:
	var hp := HealthSystem.new(100.0, 0.0)
	ctx.assert_false(hp.configure(0.0).ok, "zero max_health must fail")
	ctx.assert_false(hp.configure(-50.0).ok, "negative max_health must fail")
	ctx.assert_false(hp.configure(NAN).ok, "NaN max_health must fail")
	ctx.assert_false(hp.configure(INF).ok, "INF max_health must fail")
	ctx.assert_false(hp.configure(100.0, -5.0).ok, "negative max_shield must fail")
	ctx.assert_approx(hp.max_health, 100.0, 0.0001, "state preserved on failed configure")


func _test_damage_and_clamp(ctx: TestContext) -> void:
	var hp := HealthSystem.new(100.0, 0.0)
	ctx.watch_signal(hp, &"health_changed")
	ctx.watch_signal(hp, &"damaged")
	ctx.watch_signal(hp, &"died")

	var dealt1: float = hp.take_damage(35.0)
	ctx.assert_approx(dealt1, 35.0)
	ctx.assert_approx(hp.current_health, 65.0)
	ctx.assert_true(hp.is_alive)
	ctx.assert_signal_not_emitted(hp, &"died")

	var dealt2: float = hp.take_damage(500.0)
	ctx.assert_approx(dealt2, 65.0, 0.0001, "overkill clamped to remaining health")
	ctx.assert_approx(hp.current_health, 0.0)
	ctx.assert_false(hp.is_alive)
	ctx.assert_signal_emitted(hp, &"died", 1)
	ctx.assert_signal_emitted(hp, &"damaged", 2)
	ctx.assert_signal_emitted(hp, &"health_changed", 2)


func _test_shield_absorption(ctx: TestContext) -> void:
	var hp := HealthSystem.new(100.0, 50.0)
	ctx.watch_signal(hp, &"shield_changed")
	ctx.watch_signal(hp, &"health_changed")

	var dealt1: float = hp.take_damage(30.0)
	ctx.assert_approx(dealt1, 30.0)
	ctx.assert_approx(hp.current_shield, 20.0)
	ctx.assert_approx(hp.current_health, 100.0)
	ctx.assert_signal_emitted(hp, &"shield_changed", 1)
	ctx.assert_signal_not_emitted(hp, &"health_changed")

	var dealt2: float = hp.take_damage(45.0)
	ctx.assert_approx(dealt2, 45.0)
	ctx.assert_approx(hp.current_shield, 0.0)
	ctx.assert_approx(hp.current_health, 75.0)
	ctx.assert_signal_emitted(hp, &"shield_changed", 2)
	ctx.assert_signal_emitted(hp, &"health_changed", 1)

	var restored: float = hp.restore_shield(200.0)
	ctx.assert_approx(restored, 50.0)
	ctx.assert_approx(hp.current_shield, 50.0)


func _test_ignore_shield(ctx: TestContext) -> void:
	var hp := HealthSystem.new(100.0, 50.0)
	var dealt: float = hp.take_damage(25.0, true)
	ctx.assert_approx(dealt, 25.0)
	ctx.assert_approx(hp.current_shield, 50.0, 0.0001, "shield untouched when bypassed")
	ctx.assert_approx(hp.current_health, 75.0)


func _test_invulnerability(ctx: TestContext) -> void:
	var hp := HealthSystem.new(100.0, 20.0)
	hp.set_invulnerable(true)
	ctx.watch_signal(hp, &"damaged")
	ctx.assert_approx(hp.take_damage(999.0), 0.0)
	ctx.assert_approx(hp.current_health, 100.0)
	ctx.assert_approx(hp.current_shield, 20.0)
	ctx.assert_signal_not_emitted(hp, &"damaged")


func _test_invalid_inputs(ctx: TestContext) -> void:
	var hp := HealthSystem.new(100.0, 25.0)
	ctx.assert_approx(hp.take_damage(0.0), 0.0)
	ctx.assert_approx(hp.take_damage(-10.0), 0.0)
	ctx.assert_approx(hp.take_damage(NAN), 0.0)
	ctx.assert_approx(hp.take_damage(INF), 0.0)
	hp.take_damage(50.0)
	ctx.assert_approx(hp.heal(0.0), 0.0)
	ctx.assert_approx(hp.heal(-5.0), 0.0)
	ctx.assert_approx(hp.heal(NAN), 0.0)
	ctx.assert_approx(hp.heal(INF), 0.0)
	ctx.assert_approx(hp.restore_shield(-5.0), 0.0)
	ctx.assert_approx(hp.current_health, 75.0)


func _test_heal_rules(ctx: TestContext) -> void:
	var hp := HealthSystem.new(100.0, 0.0)
	ctx.watch_signal(hp, &"healed")
	ctx.assert_approx(hp.heal(20.0), 0.0, 0.0001, "cannot overheal full health")

	hp.take_damage(60.0)
	ctx.assert_approx(hp.heal(25.0), 25.0)
	ctx.assert_approx(hp.current_health, 65.0)
	ctx.assert_approx(hp.heal(100.0), 35.0)
	ctx.assert_approx(hp.current_health, 100.0)
	ctx.assert_signal_emitted(hp, &"healed", 2)

	hp.kill()
	ctx.assert_approx(hp.heal(50.0), 0.0, 0.0001, "cannot heal while dead")
	ctx.assert_approx(hp.current_health, 0.0)


func _test_death_and_revive(ctx: TestContext) -> void:
	var hp := HealthSystem.new(100.0, 0.0)
	ctx.watch_signal(hp, &"died")
	ctx.watch_signal(hp, &"revived")

	hp.kill()
	hp.kill()
	ctx.assert_signal_emitted(hp, &"died", 1, "died signal must fire only once")
	ctx.assert_false(hp.is_alive)
	ctx.assert_false(hp.revive(0.0).ok)
	ctx.assert_false(hp.revive(-1.0).ok)

	var rev: LabResult = hp.revive(0.5)
	ctx.assert_true(rev.ok)
	ctx.assert_true(hp.is_alive)
	ctx.assert_approx(hp.current_health, 50.0)
	ctx.assert_signal_emitted(hp, &"revived", 1)
	ctx.assert_false(hp.revive(1.0).ok, "cannot revive while already alive")


func _test_set_max_health_and_reset(ctx: TestContext) -> void:
	var hp := HealthSystem.new(100.0, 30.0)
	ctx.assert_false(hp.set_max_health(0.0).ok)
	ctx.assert_true(hp.set_max_health(60.0, true).ok)
	ctx.assert_approx(hp.current_health, 60.0)
	hp.take_damage(70.0)
	hp.reset()
	ctx.assert_true(hp.is_alive)
	ctx.assert_approx(hp.current_health, 60.0)
	ctx.assert_approx(hp.current_shield, 30.0)
