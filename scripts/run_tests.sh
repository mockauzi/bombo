#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

find_godot() {
  if [[ -n "${GODOT_BIN:-}" && -x "${GODOT_BIN}" ]]; then
    echo "${GODOT_BIN}"
    return 0
  fi
  if command -v godot >/dev/null 2>&1; then
    command -v godot
    return 0
  fi
  if command -v godot4 >/dev/null 2>&1; then
    command -v godot4
    return 0
  fi
  if [[ -x "${HOME}/.local/bin/godot" ]]; then
    echo "${HOME}/.local/bin/godot"
    return 0
  fi
  return 1
}

GODOT_EXE="$(find_godot || true)"
if [[ -z "${GODOT_EXE}" ]]; then
  echo "ERROR: Godot 4.8 Stable executable not found. Set GODOT_BIN or install godot in PATH." >&2
  exit 2
fi

GODOT_VER="$("${GODOT_EXE}" --version | tr -d '\r')"
echo "Using Godot binary: ${GODOT_EXE}"
echo "Reported version:   ${GODOT_VER}"
if [[ "${GODOT_VER}" != 4.8.stable* ]]; then
  echo "ERROR: Expected Godot 4.8 Stable (4.8.stable.*), got: ${GODOT_VER}" >&2
  exit 2
fi

mkdir -p "${REPO_ROOT}/reports"

# Ensure global script class cache is up to date on clean checkouts.
"${GODOT_EXE}" --headless --path "${REPO_ROOT}" --import --quit >/dev/null 2>&1 || \
  "${GODOT_EXE}" --headless --path "${REPO_ROOT}" --editor --quit >/dev/null 2>&1

REPORT_ARGS=()
HAS_REPORT=0
for arg in "$@"; do
  if [[ "${arg}" == --report=* ]]; then
    HAS_REPORT=1
    break
  fi
done
if [[ "${HAS_REPORT}" -eq 0 ]]; then
  REPORT_ARGS+=("--report=reports/test_report.json")
fi

exec "${GODOT_EXE}" --headless --path "${REPO_ROOT}" \
  --script res://tests/framework/test_runner.gd \
  -- --strict-version "${REPORT_ARGS[@]}" "$@"
