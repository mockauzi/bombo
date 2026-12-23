class_name HealthSystem
extends RefCounted
## Pure GDScript health and shield management system with signals and strict validation.

signal health_changed(previous: float, current: float, max_value: float)
signal shield_changed(previous: float, current: float, max_value: float)
signal damaged(amount: float, remaining_health: float)
signal healed(amount: float, current_health: float)
signal died
signal revived(current_health: float)

var max_health: float = 100.0
var current_health: float = 100.0
var max_shield: float = 0.0
var current_shield: float = 0.0
var invulnerable: bool = false
var is_alive: bool = true


func _init(initial_max_health: float = 100.0, initial_max_shield: float = 0.0) -> void:
	configure(initial_max_health, initial_max_shield)


func configure(new_max_health: float, new_max_shield: float = 0.0) -> LabResult:
	if not _is_valid_finite_positive(new_max_health):
		return LabResult.failure("INVALID_MAX_HEALTH", "max_health must be a finite value > 0")
	if is_nan(new_max_shield) or is_inf(new_max_shield) or new_max_shield < 0.0:
		return LabResult.failure("INVALID_MAX_SHIELD", "max_shield must be a finite value >= 0")

	max_health = new_max_health
	current_health = new_max_health
	max_shield = new_max_shield
	current_shield = new_max_shield
	is_alive = true
	invulnerable = false
	return LabResult.success()


func take_damage(amount: float, ignore_shield: bool = false) -> float:
	if not is_alive or invulnerable:
		return 0.0
	if not _is_valid_finite_positive(amount):
		return 0.0

	var remaining_damage: float = amount
	var total_applied: float = 0.0

	if not ignore_shield and current_shield > 0.0:
		var prev_shield: float = current_shield
		var absorbed: float = minf(current_shield, remaining_damage)
		current_shield -= absorbed
		remaining_damage -= absorbed
		total_applied += absorbed
		shield_changed.emit(prev_shield, current_shield, max_shield)

	if remaining_damage > 0.0:
		var prev_health: float = current_health
		var health_loss: float = minf(current_health, remaining_damage)
		current_health -= health_loss
		total_applied += health_loss
		health_changed.emit(prev_health, current_health, max_health)

	if total_applied > 0.0:
		damaged.emit(total_applied, current_health)

	if current_health <= 0.0 and is_alive:
		current_health = 0.0
		is_alive = false
		died.emit()

	return total_applied


func heal(amount: float) -> float:
	if not is_alive:
		return 0.0
	if not _is_valid_finite_positive(amount):
		return 0.0
	if current_health >= max_health:
		return 0.0

	var prev_health: float = current_health
	current_health = minf(max_health, current_health + amount)
	var actual_healed: float = current_health - prev_health
	if actual_healed > 0.0:
		health_changed.emit(prev_health, current_health, max_health)
		healed.emit(actual_healed, current_health)
	return actual_healed


func restore_shield(amount: float) -> float:
	if not is_alive or max_shield <= 0.0:
		return 0.0
	if not _is_valid_finite_positive(amount):
		return 0.0
	if current_shield >= max_shield:
		return 0.0

	var prev_shield: float = current_shield
	current_shield = minf(max_shield, current_shield + amount)
	var restored: float = current_shield - prev_shield
	if restored > 0.0:
		shield_changed.emit(prev_shield, current_shield, max_shield)
	return restored


func set_max_health(new_max: float, clamp_current: bool = true) -> LabResult:
	if not _is_valid_finite_positive(new_max):
		return LabResult.failure("INVALID_MAX_HEALTH", "max_health must be a finite value > 0")

	var prev_health: float = current_health
	max_health = new_max
	if clamp_current and current_health > max_health:
		current_health = max_health
	health_changed.emit(prev_health, current_health, max_health)
	return LabResult.success()


func set_invulnerable(value: bool) -> void:
	invulnerable = value


func kill() -> void:
	if not is_alive:
		return
	var prev_health: float = current_health
	current_health = 0.0
	is_alive = false
	if prev_health != 0.0:
		health_changed.emit(prev_health, 0.0, max_health)
	died.emit()


func revive(health_ratio: float = 1.0) -> LabResult:
	if is_alive:
		return LabResult.failure("ALREADY_ALIVE", "Cannot revive an alive entity")
	if is_nan(health_ratio) or is_inf(health_ratio) or health_ratio <= 0.0:
		return LabResult.failure("INVALID_RATIO", "health_ratio must be finite and > 0")

	var clamped_ratio: float = minf(health_ratio, 1.0)
	var prev_health: float = current_health
	current_health = maxf(1.0, max_health * clamped_ratio) if max_health >= 1.0 else max_health * clamped_ratio
	current_health = minf(current_health, max_health)
	is_alive = true
	health_changed.emit(prev_health, current_health, max_health)
	revived.emit(current_health)
	return LabResult.success(current_health)


func reset() -> void:
	var prev_health: float = current_health
	var prev_shield: float = current_shield
	current_health = max_health
	current_shield = max_shield
	is_alive = true
	invulnerable = false
	if prev_health != current_health:
		health_changed.emit(prev_health, current_health, max_health)
	if prev_shield != current_shield:
		shield_changed.emit(prev_shield, current_shield, max_shield)


func get_health_ratio() -> float:
	if max_health <= 0.0:
		return 0.0
	return current_health / max_health


func get_shield_ratio() -> float:
	if max_shield <= 0.0:
		return 0.0
	return current_shield / max_shield


func to_dict() -> Dictionary:
	return {
		"max_health": max_health,
		"current_health": current_health,
		"max_shield": max_shield,
		"current_shield": current_shield,
		"invulnerable": invulnerable,
		"is_alive": is_alive,
	}


static func _is_valid_finite_positive(value: float) -> bool:
	return not is_nan(value) and not is_inf(value) and value > 0.0
