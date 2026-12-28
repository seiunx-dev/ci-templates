#!/usr/bin/env bash
# Runs the "Check private files" step of rust-release.yml: every path listed in `private-files`
# must exist (and a directory must hold something), because upload-artifact alone only fails
# when nothing at all matches.
#
#   bash tests/private_files_test.sh
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT

python3 - "$root/.github/workflows/rust-release.yml" "$work/check.sh" <<'PY'
import sys, yaml
doc = yaml.safe_load(open(sys.argv[1]))
steps = doc["jobs"]["build"]["steps"]
names = [s.get("name") for s in steps]
check, upload = names.index("Check private files"), names.index("Upload private files")
if upload != check + 1:
    sys.exit("the check must run right before the upload")
for step in (steps[check], steps[upload]):
    if step.get("if") != "inputs.private-files != ''":
        sys.exit(f"{step['name']!r} must only run when private-files is set")
if steps[upload]["with"]["if-no-files-found"] != "error":
    sys.exit("the upload must fail when nothing matches")
open(sys.argv[2], "w").write(steps[check]["run"])
PY

fail=0
# expect <name> <exit status> <private-files value> [text the output must contain]
expect() {
  local out status=0
  out=$(cd "$work/tree" && PRIVATE_FILES="$3" bash "$work/check.sh" 2>&1) || status=$?
  if [ "$status" != "$2" ]; then echo "FAIL $1: exit $status, want $2"; echo "$out"; fail=1; return; fi
  if [ -n "${4:-}" ] && ! grep -qF -- "$4" <<< "$out"; then echo "FAIL $1: output lacks '$4'"; echo "$out"; fail=1; return; fi
  echo "ok   $1"
}

mkdir -p "$work/tree/out/full" "$work/tree/out/empty"
echo x > "$work/tree/out/full/a.bin"
echo x > "$work/tree/out/one file.json"

expect "a file and a directory" 0 $'out/one file.json\nout/full'
expect "blank lines and indentation are ignored" 0 $'\n  out/full  \n\n'
expect "a missing file fails" 1 $'out/full\nout/missing.age' "private-files: out/missing.age does not exist"
expect "an empty directory fails" 1 'out/empty' "private-files: out/empty is an empty directory"
expect "every missing path is reported" 1 $'nope-1\nnope-2' "private-files: nope-2 does not exist"
exit "$fail"
