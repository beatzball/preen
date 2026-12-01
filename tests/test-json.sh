#!/usr/bin/env bash
# Exercise the public pipe and file paths. The Glow shim exposes the Markdown
# source it receives so fallback and fences can be checked without Glow in CI.
set -u
. "$(dirname "$0")/lib.sh"

mktmpd box preen-json
trap 'rm -rf "$box" "$_preen_dep_shim"' EXIT
cat > "$box/glow" <<'EOF'
#!/bin/sh
case "$1" in --version) printf 'glow version 3.0.0\n'; exit 0 ;; esac
printf '%s\n' "$4" > "$JSON_GLOW_WIDTH"
printf '%s\n' "$5" > "$JSON_GLOW_FILE"
cat "$5"
EOF
cat > "$box/less" <<'EOF'
#!/bin/sh
: > "$JSON_PAGER_MARK"
cat
EOF
chmod +x "$box/glow" "$box/less"
export PATH="$box:$PATH"
export JSON_GLOW_WIDTH="$box/width" JSON_GLOW_FILE="$box/rendered" JSON_PAGER_MARK="$box/paged"

object='{"nested":{"ok":true}}'
long_dir="$box/workspaces/terminal-tools/preen/integration-fixtures/narrow-terminal/very-long-project-directory"
mkdir -p "$long_dir"
long_path="$long_dir/format-output.json"
printf '%s\n' "$object" > "$long_path"
long_json="$(printf '{"path":"%s"}' "$long_path")"

if command -v jq >/dev/null; then
  out="$(printf '%s\n' "$object" | /bin/bash "$PREEN" | cat)"
  assert_contains "$(printf '%s\n' "$out" | strip_ansi)" $'\n  "nested": {\n    "ok": true' \
    "implicit stdin indents a nested JSON object"
  assert_contains "$out" $'\033[' "a stdout pipe keeps JSON color"
  [ ! -e "$JSON_PAGER_MARK" ]; assert_true $? "a stdout pipe skips less"

  out="$(printf '\n \t [1,2]\n' | /bin/bash "$PREEN" - | strip_ansi)"
  assert_eq "$out" $'[\n  1,\n  2\n]' "explicit stdin detects arrays after whitespace"

  out="$(printf '{"first":1}\n{"second":2}\nfalse\nnull\n' \
    | /bin/bash "$PREEN" - | strip_ansi)"
  assert_eq "$out" $'{\n  "first": 1\n}\n{\n  "second": 2\n}\nfalse\nnull' \
    "NDJSON shows every value, including false and null"

  invalid=$'\033[31m{broken\033[0m'
  out="$(printf '%s\n' "$invalid" | /bin/bash "$PREEN" - 2>"$box/stderr")"
  assert_eq "$out" "$invalid" "invalid JSON gives Glow the original input, with ANSI"
  assert_eq "$(cat "$box/stderr")" "" "a JSON parse error stays quiet"

  late=$'{"first":1}\n{"unfinished":'
  out="$(printf '%s\n' "$late" | /bin/bash "$PREEN" - 2>"$box/stderr")"
  assert_eq "$out" "$late" "a later parse error falls back without leaking earlier jq output"
  assert_eq "$(cat "$box/stderr")" "" "a later JSON parse error stays quiet"

  out="$(printf '%s\n' "$object" | jq -cC . | /bin/bash "$PREEN" -)"
  assert_contains "$out" $'\033[' "ANSI-colored JSON is parsed and recolored"
  assert_contains "$(printf '%s\n' "$out" | strip_ansi)" $'\n  "nested": {' \
    "ANSI-colored JSON is still indented"

  out="$(/bin/bash "$PREEN" "$long_path" | strip_ansi)"
  assert_contains "$out" $'\n  "nested": {' "a named .json file is indented"

  config="$box/tsconfig.json"
  cat > "$config" <<'EOF'
{
  "compilerOptions": {
    "paths": { "@app/*": ["./src/*"] },
  },
  "include": ["src/**/*.ts"],
}
EOF
  out="$(/bin/bash "$PREEN" "$config" 2>"$box/stderr")"
  assert_eq "$(cat "$JSON_GLOW_FILE")" "$config" "named JSONC falls back through its original path"
  assert_eq "$out" "$(cat "$config")" "named JSONC fallback receives both glob strings verbatim"
  assert_eq "$(cat "$box/stderr")" "" "named JSONC fallback stays quiet"

  out="$(printf '%s\n' "$long_json" | COLUMNS=40 /bin/bash "$PREEN" - | strip_ansi)"
  assert_contains "$out" $'\n  "path": '"\"$long_path\"" \
    "a long JSON path stays intact in indented output at 40 columns"
else
  printf '  SKIP: jq rendering assertions require jq\n'
fi

# An allowlist PATH makes jq genuinely absent. The existing temp helper
# forwards the renderer's requests to the real tool.
bare="$box/bare"
mkdir -p "$bare"
ln -s "$box/glow" "$bare/glow"
for tool in basename cat dirname grep head ps rm sed; do
  ln -s "$(command -v "$tool")" "$bare/$tool"
done
tmp_refused_for "$bare" preen-unused
( PATH="$bare"; ! command -v jq >/dev/null )
assert_true $? "the isolated PATH has no jq"

out="$(printf '%s\n' "$long_json" | PATH="$bare" COLUMNS=40 /bin/bash "$PREEN" -)"
assert_eq "$out" "$(printf '~~~json\n%s' "$long_json")" \
  "without jq, Glow gets a JSON fence with the original indentation"
assert_eq "$(cat "$JSON_GLOW_WIDTH")" 0 "without jq, the JSON fence disables Glow wrapping"

for link in '[Docs](guide.md)' '[Docs][guide]' '[guide]: guide.md'; do
  out="$(printf '\n%s\n' "$link" | PATH="$bare" /bin/bash "$PREEN" -)"
  assert_eq "$out" "$(printf '\n%s' "$link")" "without jq, $link stays Markdown"
done

array='["a ]( fragment"]'
out="$(printf '%s\n' "$array" | PATH="$bare" /bin/bash "$PREEN" -)"
assert_eq "$out" "$(printf '~~~json\n%s' "$array")" \
  "without jq, an array containing link punctuation still gets a JSON fence"
