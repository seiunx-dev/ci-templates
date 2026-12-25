#!/usr/bin/env bash
# Runs the "Coverage report" step of rust-ci.yml with a stubbed cargo: with --workspace every
# member that is not excluded must be named in all reports, with another selection none.
#
#   bash tests/rust_coverage_test.sh
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT

python3 - "$root/.github/workflows/rust-ci.yml" "$work/step.sh" <<'PY'
import sys, yaml
jobs = yaml.safe_load(open(sys.argv[1]))["jobs"].values()
steps = [s["run"] for j in jobs for s in j.get("steps", []) if s.get("name") == "Coverage report"]
assert steps and len(set(steps)) == 1, "the variants of the Test job differ"
open(sys.argv[2], "w").write(steps[0])
PY
mkdir "$work/bin"
cat > "$work/bin/cargo" <<'SH'
#!/usr/bin/env bash
if [ "$1" = metadata ]; then
  [ -z "${METADATA_FAILS:-}" ] || exit 101
  printf '{"packages":[{"name":"app"},{"name":"helper-a"},{"name":"helper-b"}]}\n'
else
  echo "$*" >> "$CALLS"; case "$*" in *--fail-under-lines*) exit "${GATE_RC:-0}" ;; esac
fi
SH
chmod +x "$work/bin/cargo"

fail=0
# NAME CARGO_ARGS FAIL_UNDER EXPECT_EXIT EXPECT_CALLS EXPECT_PACKAGES (of every call)
check() {
  local rc=0 calls packages; : > "$work/calls"
  PATH="$work/bin:$PATH" CALLS="$work/calls" GITHUB_WORKSPACE="$work" CARGO_ARGS=$2 FAIL_UNDER=$3 \
    bash "$work/step.sh" > /dev/null 2>&1 || rc=$?
  calls=$(grep -c . "$work/calls" || true)
  packages=$(sed -E 's/^llvm-cov report ?//; s/ ?--(lcov|summary-only).*//' "$work/calls" | sort -u)
  if [ "$rc" != "$4" ] || [ "$calls" != "$5" ] || [ "$packages" != "$6" ]; then
    echo "FAIL: $1 -> exit=$rc calls=$calls packages=[$packages] (want exit=$4 calls=$5 packages=[$6])"; fail=1
  else
    echo "ok:   $1"
  fi
}
all="-p app -p helper-a -p helper-b"
check "workspace"                --workspace              "" 0 2 "$all"
check "workspace with threshold" --workspace              90 0 3 "$all"
check "more arguments"           "--locked --all --tests" "" 0 2 "$all"
check "excluded members" "--workspace --exclude helper-a --exclude=helper-b" "" 0 2 "-p app"
check "one package"              "-p app"                 "" 0 2 ""
check "no package selection"     ""                       90 0 3 ""
GATE_RC=1 check "below the threshold" --workspace         90 1 3 "$all"
METADATA_FAILS=1 check "metadata fails" --workspace       "" 101 0 ""
exit "$fail"
