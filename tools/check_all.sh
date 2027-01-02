#!/bin/bash
# Full addon verification: Lua syntax/globals, general suites, current Forever Lua/XML contract.
set -u
cd "$(dirname "$0")/.." || exit 1

fail=0

echo "=== GroupGuardLFG verification source ==="
if command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "HEAD: $(git rev-parse HEAD)"
fi
grep '^## Version:' GroupGuardLFG.toc GroupGuardLFG_Camelot.toc || true
grep -n 'HARNESS_REVISION' tools/tests_lfgfilters_forever.lua tools/tests_forever_browse.lua || true
echo

LUAC="${LUAC:-}"
LUA="${LUA:-}"

if [ -z "$LUAC" ]; then
  for candidate in luac5.1 luac; do
    if command -v "$candidate" >/dev/null 2>&1; then LUAC="$candidate"; break; fi
  done
fi
if [ -z "$LUA" ]; then
  for candidate in lua5.1 lua; do
    if command -v "$candidate" >/dev/null 2>&1; then LUA="$candidate"; break; fi
  done
fi

if [ -z "$LUAC" ] || [ -z "$LUA" ]; then
  echo "Lua 5.1 runtime/compiler is required (lua5.1 + luac5.1)."
  exit 2
fi

if ! python3 -c 'import lupa.lua51' >/dev/null 2>&1; then
  echo "Install CI dependencies: python3 -m pip install -r tools/requirements-ci.txt"
  exit 2
fi

while IFS= read -r -d '' f; do
  if ! "$LUAC" -p "$f" >/dev/null 2>&1; then
    echo "SYNTAX FAIL $f"
    "$LUAC" -p "$f" 2>&1 || true
    fail=1
  fi
done < <(find . -name "*.lua" -not -path "./tools/*" -print0)

while IFS= read -r -d '' f; do
  out=$("$LUAC" -l -p "$f" 2>/dev/null | grep SETGLOBAL | sed 's/.*; //' | sort -u | grep -v '^SLASH_' | tr '\n' ' ' || true)
  if [ -n "$out" ]; then
    echo "GLOBAL LEAK $f -> $out"
    fail=1
  fi
done < <(find . -name "*.lua" -not -path "./tools/*" -print0)

rm -f luac.out
(
  cd tools || exit 1
  "$LUA" tests.lua
) || fail=1
(
  cd tools || exit 1
  "$LUA" tests_extra.lua
) || fail=1
(
  cd tools || exit 1
  "$LUA" tests_deathguard.lua
) || fail=1
(
  cd tools || exit 1
  "$LUA" tests_raid_tools.lua
) || fail=1
(
  cd tools || exit 1
  "$LUA" tests_lfgfilters_forever.lua
) || fail=1
(
  cd tools || exit 1
  "$LUA" tests_lfg_metadata.lua
) || fail=1
(
  cd tools || exit 1
  "$LUA" tests_retail_filters.lua
) || fail=1

(
  cd tools || exit 1
  "$LUA" tests_forever_languages.lua
) || fail=1

(
  cd tools || exit 1
  "$LUA" tests_runtime_audit.lua
) || fail=1

(
  cd tools || exit 1
  "$LUA" tests_settings_ui.lua
) || fail=1
(
  cd tools || exit 1
  "$LUA" tests_stability.lua
) || fail=1
(
  cd tools || exit 1
  "$LUA" tests_instance.lua
) || fail=1
(
  cd tools || exit 1
  "$LUA" tests_inspect.lua
) || fail=1

# tests_forever_browse.lua requires the actual XML and ScrollBox Lua sources.
# The shared runner fetches the pinned, hash-verified files outside the addon,
# or verifies GROUPGUARD_CLIENT_SOURCE when a local cache is supplied.
python3 tools/forever_checks.py || fail=1

[ "$fail" -eq 0 ] && echo "✓ all checks passed" || echo "✗ checks failed"
exit "$fail"
