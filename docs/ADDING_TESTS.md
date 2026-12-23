# إضافة اختبارات جديدة (Adding Tests)

يكتشف `TestRegistry` تلقائيًا كل ملف داخل `res://tests/suites/` يطابق النمط `test_*.gd` ويرث من `LabTestCase`، بترتيب أبجدي حتمي.

## خطوات إضافة مجموعة اختبار جديدة

1. أنشئ ملفًا جديدًا داخل `tests/suites/` باسم يبدأ بـ `test_` وينتهي بـ `.gd`، مثال:
   `tests/suites/test_damage_formula.gd`
2. اجعل الملف يرث من `LabTestCase`.
3. نفّذ الدالتين:
   - `get_suite_name() -> String`: اسم واضح للمجموعة.
   - `get_tests() -> Dictionary`: قاموس يربط اسم الاختبار بدالة (`Callable`) تستقبل معاملًا واحدًا `ctx: TestContext`.
4. (اختياري) استخدم `before_each()` و`after_each()` لتجهيز الحالة أو تنظيفها قبل/بعد كل اختبار.
5. شغّل `./scripts/run_tests.sh --verbose` للتحقق من اكتشاف المجموعة ونجاحها.

## قالب جاهز

```gdscript
extends LabTestCase


func get_suite_name() -> String:
	return "ExampleSystem"


func get_tests() -> Dictionary:
	return {
		"basic_math_assertion": _test_basic_math,
		"emits_expected_signal": _test_signal,
	}


func _test_basic_math(ctx: TestContext) -> void:
	ctx.assert_eq(2 + 2, 4, "addition should be exact")
	ctx.assert_approx(0.1 + 0.2, 0.3, 0.0001)
	ctx.record_metric("sample_value", 42)


func _test_signal(ctx: TestContext) -> void:
	var hp := HealthSystem.new(100.0, 0.0)
	ctx.watch_signal(hp, &"died")
	hp.take_damage(100.0)
	ctx.assert_signal_emitted(hp, &"died", 1)
```

## دوال التحقق المتاحة في `TestContext`

| الدالة | الاستخدام |
| :--- | :--- |
| `assert_true(cond, msg)` | التحقق من صحة شرط منطقي |
| `assert_false(cond, msg)` | التحقق من عدم صحة شرط منطقي |
| `assert_eq(actual, expected, msg)` | المساواة التامة |
| `assert_ne(actual, not_expected, msg)` | عدم المساواة |
| `assert_approx(actual, expected, tol, msg)` | مقارنة الأعداد العشرية ضمن سماحية ورفض `NaN`/`INF` |
| `assert_gt / assert_ge / assert_lt / assert_le` | مقارنات رقمية |
| `assert_null / assert_not_null` | التحقق من القيمة الفارغة أو غير الفارغة |
| `assert_has(container, key, msg)` | التحقق من احتواء `Dictionary`/`Array`/`String` على عنصر |
| `watch_signal(obj, &"name")` | مراقبة إشارة (يتم فصلها تلقائيًا بعد الاختبار) |
| `assert_signal_emitted(obj, &"name", count, msg)` | التحقق من إطلاق الإشارة (وبالعدد المطلوب إذا `count >= 0`) |
| `assert_signal_not_emitted(obj, &"name", msg)` | التحقق من عدم إطلاق الإشارة |
| `record_metric(key, value)` | تسجيل قياس رقمي أو بصمة داخل تقرير JSON |
| `fail(msg)` | تسجيل فشل مباشر مع رسالة |

## أفضل الممارسات

- **الحتمية (Determinism):** استخدم `RandomNumberGenerator.new()` ببذرة ثابتة داخل الاختبارات والأنظمة، وتجنب العشوائية العامة.
- **عزل الاختبارات:** لا تعتمد على ترتيب تنفيذ الاختبارات ولا تترك حالة مشتركة بين اختبار وآخر.
- **بدون أصول خارجية:** أنشئ البيانات والمشاهد والمجسمات برمجيًا باستخدام GDScript فقط.
- **التنميط الصارم (Static Typing):** اكتب أنواع المتغيرات والمعاملات والقيم المُعادة بالكامل؛ إعدادات `project.godot` تفعّل تحذيرات `untyped_declaration`.
