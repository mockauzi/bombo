# GDScript Specialist Lab v0.1 (`bombo`)

مختبر هندسي مؤتمت لاختبار وقياس أنظمة **GDScript** داخل **Godot 4.8 Stable** (`4.8.stable.official.6b1d9928d`) بدون أصول خارجية وبدون خدمات مدفوعة.

## بنية المشروع

```text
bombo/
├── .github/workflows/godot-tests.yml   # تشغيل الاختبارات تلقائيًا على GitHub Actions
├── docs/
│   ├── ADDING_TESTS.md                 # دليل إضافة اختبارات جديدة
│   └── READING_RESULTS.md              # دليل قراءة نتائج الكونسول وتقارير JSON
├── scenes/
│   └── main.tscn                       # مشهد دخول بسيط للمشروع
├── scripts/
│   └── run_tests.sh                    # مشغّل اختبارات headless مع فرض Godot 4.8 Stable
├── src/
│   ├── core/
│   │   ├── lab_constants.gd            # ثوابت المختبر وأكواد الخروج وإصدار المحرك المطلوب
│   │   └── result.gd                   # مغلّف نتائج صريح (LabResult)
│   ├── scenes/
│   │   └── main.gd                     # سكريبت مشهد الدخول
│   └── systems/
│       ├── health/
│       │   └── health_system.gd        # نظام الصحة والدرع والإشارات والموت/الإحياء
│       ├── inventory/
│       │   ├── inventory_item.gd       # تعريف العنصر (InventoryItem)
│       │   └── inventory_system.gd     # نظام المخزون (تكديس، وزن، نقل ذري، وسوم)
│       ├── map_gen/
│       │   ├── map_config.gd           # إعدادات توليد الخريطة والتحقق منها
│       │   ├── map_data.gd             # تمثيل الشبكة وBFS والمسار وبصمة SHA-256
│       │   └── procedural_map_generator.gd # مولّد خرائط Cellular Automata حتمي
│       └── mesh_3d/
│           ├── mesh_spec.gd            # مواصفات الشبكة ثلاثية الأبعاد
│           └── procedural_mesh_builder.gd  # بنّاء ArrayMesh (تضاريس وصندوق) ومدقق هندسي
├── tests/
│   ├── framework/
│   │   ├── test_case.gd                # الفئة الأساسية (LabTestCase)
│   │   ├── test_context.gd             # سياق التحقق ومراقبة الإشارات (TestContext)
│   │   ├── test_registry.gd            # اكتشاف تلقائي لمجموعات الاختبار
│   │   ├── test_report.gd              # تجميع النتائج وتصدير JSON
│   │   └── test_runner.gd              # مشغّل SceneTree Headless
│   └── suites/
│       ├── test_health_system.gd
│       ├── test_inventory_system.gd
│       ├── test_procedural_map_generation.gd
│       └── test_procedural_3d_mesh.gd
└── project.godot
```

## المتطلبات

- **Godot 4.8 Stable** فقط (الإصدار الرسمي `4.8.stable.*`).
- Linux / bash لتشغيل `scripts/run_tests.sh` مباشرة (أو تشغيل `godot --headless` على أي نظام).

### تثبيت Godot 4.8 Stable رسميًا على Linux x86_64 مع التحقق من السلامة

```bash
GODOT_TAG="4.8-stable"
GODOT_ZIP="Godot_v4.8-stable_linux.x86_64.zip"
GODOT_SHA256="df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893"
BASE_URL="https://github.com/godotengine/godot/releases/download/${GODOT_TAG}"

curl -fsSL "${BASE_URL}/${GODOT_ZIP}" -o "${GODOT_ZIP}"
echo "${GODOT_SHA256}  ${GODOT_ZIP}" | sha256sum -c -
curl -fsSL "${BASE_URL}/SHA512-SUMS.txt" -o SHA512-SUMS.txt
grep "${GODOT_ZIP}" SHA512-SUMS.txt | sha512sum -c -
unzip -o "${GODOT_ZIP}"
```

## تشغيل الاختبارات محليًا

```bash
chmod +x ./scripts/run_tests.sh
./scripts/run_tests.sh --verbose
```

خيارات التصفية والتقارير:

```bash
# تشغيل مجموعة محددة فقط
./scripts/run_tests.sh --suite=HealthSystem --verbose

# تشغيل اختبار محدد فقط
./scripts/run_tests.sh --test=determinism --verbose

# تحديد مسار مخصص لتقرير JSON
./scripts/run_tests.sh --report=reports/custom.json
```

إذا لم يكن `godot` داخل `PATH`، يمكنك تحديد المسار عبر `GODOT_BIN`:

```bash
GODOT_BIN="$HOME/.local/bin/godot" ./scripts/run_tests.sh --verbose
```

## التوثيق الإضافي

- [إضافة اختبارات جديدة](docs/ADDING_TESTS.md)
- [قراءة النتائج وتقارير JSON](docs/READING_RESULTS.md)
