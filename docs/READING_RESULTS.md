# قراءة النتائج وتقارير الاختبار (Reading Results)

ينتج مشغّل الاختبارات `tests/framework/test_runner.gd` مخرجات في **الكونسول** وتقريرًا منظمًا بصيغة **JSON** (افتراضيًا في `reports/test_report.json` وهو مستثنى من Git عبر `.gitignore`).

## أكواد الخروج (Exit Codes)

| الكود | المعنى |
| :---: | :--- |
| `0` | نجحت جميع الاختبارات (مع تنفيذ اختبار واحد على الأقل). |
| `1` | فشل اختبار واحد أو أكثر (`RESULT: FAILED`). |
| `2` | خطأ إعداد/تشغيل (مثل عدم العثور على Godot 4.8 Stable، أو عدم تطابق الإصدار مع `--strict-version`، أو عدم وجود اختبارات مطابقة للتصفية، أو تعذّر تحميل ملف اختبار). |

## قراءة مخرجات الكونسول

مثال مختصر مع `--verbose`:

```text
=== GDScript Specialist Lab v0.1.0 ===
Godot Version: 4.8-stable (official)

[Suite] HealthSystem (10 tests)
  PASS damage_reduces_health_and_clamps_zero (0.12 ms, 7 assertions)
  ...
  -> 10/10 passed (1.45 ms, 72 assertions)

=== Summary ===
Suites: 4 | Tests: 32 | Passed: 32 | Failed: 0 | Assertions: ... | Duration: ... ms
RESULT: PASSED
```

عند فشل أي اختبار، تظهر سطور `FAIL` متبوعة برسالة كل تحقق فشل دون إيقاف بقية الاختبارات حتى تحصل على الصورة الكاملة.

## هيكل تقرير JSON (`reports/test_report.json`)

```json
{
  "schema_version": "1.0.0",
  "lab": {
    "name": "GDScript Specialist Lab",
    "version": "0.1.0"
  },
  "engine": {
    "string": "4.8-stable (official)",
    "major": 4,
    "minor": 8,
    "patch": 0,
    "status": "stable",
    "hash": "6b1d9928d..."
  },
  "started_at_utc": "2026-12-23T00:00:00Z",
  "finished_at_utc": "2026-12-23T00:00:01Z",
  "duration_ms": 12.34,
  "filters": { "suite": "", "test": "" },
  "summary": {
    "suites": 4,
    "total_tests": 32,
    "passed_tests": 32,
    "failed_tests": 0,
    "total_assertions": 200,
    "status": "passed"
  },
  "suites": [
    {
      "name": "ProceduralMapGeneration",
      "total": 7,
      "passed": 7,
      "failed": 0,
      "assertions": 40,
      "duration_ms": 8.5,
      "tests": [
        {
          "name": "deterministic_output_for_same_seed",
          "passed": true,
          "duration_ms": 1.2,
          "assertions": 4,
          "failures": [],
          "metrics": {
            "checksum_seed_202608": "..."
          }
        }
      ]
    }
  ]
}
```

## الفرق بين نتائج التشغيل المحلي وGitHub Actions

- **التشغيل المحلي (Local / Remote DevBox):** يُنفّذ عبر `./scripts/run_tests.sh` ويحفظ التقرير في `reports/test_report.json` على القرص المحلي.
- **GitHub Actions (CI):** يُنفّذ داخل `.github/workflows/godot-tests.yml` على `ubuntu-latest` بعد تحميل Godot 4.8 Stable رسميًا والتحقق من SHA-256 وSHA-512، ويعرض جدولًا في `Job Summary` ويرفع `godot-test-report` كـ Artifact قابل للتنزيل لمدة 14 يومًا.
