#!/usr/bin/env bash
set -euo pipefail

installer="${OMARCHY_RECIPE_INSTALLER:?Set OMARCHY_RECIPE_INSTALLER to the installer under test.}"
work=$(mktemp -d "${TMPDIR:-/tmp}/omarchy-recipe-test.XXXXXX")
trap 'rm -rf -- "$work"' EXIT

fail() {
  printf '%s\n' "$*" >&2
  exit 1
}

assert_content() {
  local expected=$1
  local file=$2
  [[ -f "$file" ]] || fail "Missing regular file: $file"
  [[ "$(cat "$file")" == "$expected" ]] || fail "Unexpected content in $file"
}

run_installer() {
  bash "$installer" "$@"
}

# A destination symlink must be replaced, not followed into an unrelated file.
case_dir="$work/symlink"
source_root="$case_dir/source"
destination_root="$case_dir/destination"
mkdir -p "$source_root/recipes" "$destination_root"
printf '%s\n' 'from reviewed source' > "$source_root/recipes/poteto-mode.yaml"
printf '%s\n' 'unrelated original' > "$case_dir/external-target"
ln -s "$case_dir/external-target" "$destination_root/poteto-mode.yaml"
run_installer "$source_root" "$destination_root" recipes/poteto-mode.yaml
assert_content 'unrelated original' "$case_dir/external-target"
assert_content 'from reviewed source' "$destination_root/poteto-mode.yaml"
[[ ! -L "$destination_root/poteto-mode.yaml" ]] || fail 'The destination is still a symlink.'
[[ -L "$destination_root/poteto-mode.yaml.backup" ]] || fail 'The original symlink was not preserved.'
[[ "$(readlink "$destination_root/poteto-mode.yaml.backup")" == "$case_dir/external-target" ]] || fail 'The preserved symlink changed.'

# Existing regular files are retained, and later updates never clobber backups.
case_dir="$work/regular"
source_root="$case_dir/source"
destination_root="$case_dir/destination"
mkdir -p "$source_root/recipes" "$destination_root"
printf '%s\n' 'first source' > "$source_root/recipes/poteto-mode.yaml"
printf '%s\n' 'owner original' > "$destination_root/poteto-mode.yaml"
run_installer "$source_root" "$destination_root" recipes/poteto-mode.yaml
assert_content 'first source' "$destination_root/poteto-mode.yaml"
assert_content 'owner original' "$destination_root/poteto-mode.yaml.backup"
printf '%s\n' 'second source' > "$source_root/recipes/poteto-mode.yaml"
run_installer "$source_root" "$destination_root" recipes/poteto-mode.yaml
assert_content 'second source' "$destination_root/poteto-mode.yaml"
assert_content 'owner original' "$destination_root/poteto-mode.yaml.backup"
assert_content 'first source' "$destination_root/poteto-mode.yaml.backup.1"

# A missing source must not partially replace an existing destination.
case_dir="$work/missing-source"
source_root="$case_dir/source"
destination_root="$case_dir/destination"
mkdir -p "$source_root/recipes" "$destination_root"
printf '%s\n' 'owner original' > "$destination_root/dr-eggbot.yaml"
printf '%s\n' 'available source' > "$source_root/recipes/poteto-mode.yaml"
if run_installer "$source_root" "$destination_root" recipes/poteto-mode.yaml recipes/dr-eggbot.yaml; then
  fail 'The installer accepted a missing recipe source.'
fi
assert_content 'owner original' "$destination_root/dr-eggbot.yaml"
[[ ! -e "$destination_root/poteto-mode.yaml" ]] || fail 'A failed installation partially updated recipes.'

# Inject a single failure into each commit-phase mv. The real mv is used for all
# other invocations, including any rollback performed by the installer.
real_mv=$(command -v mv)
mock_bin="$work/mock-bin"
mkdir -p "$mock_bin"
cat > "$mock_bin/mv" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
count=$(cat "${OMARCHY_MV_COUNT_FILE:?}")
count=$((count + 1))
printf '%s\n' "$count" > "$OMARCHY_MV_COUNT_FILE"
if (( count == ${OMARCHY_MV_FAIL_AT:?} )); then
  printf 'Injected mv failure at invocation %s.\n' "$count" >&2
  exit 73
fi
exec "${OMARCHY_REAL_MV:?}" "$@"
EOF
chmod +x "$mock_bin/mv"

run_commit_case() (
  local fail_at=$1
  case_dir="$work/commit-$fail_at"
  source_root="$case_dir/source"
  destination_root="$case_dir/destination"
  expected_root="$case_dir/expected"
  count_file="$case_dir/mv-count"
  mkdir -p "$source_root/recipes" "$destination_root"
  printf '%s\n' 'new poteto' > "$source_root/recipes/poteto-mode.yaml"
  printf '%s\n' 'new dr-eggbot' > "$source_root/recipes/dr-eggbot.yaml"
  printf '%s\n' 'old poteto' > "$destination_root/poteto-mode.yaml"
  printf '%s\n' 'old dr-eggbot' > "$destination_root/dr-eggbot.yaml"
  printf '%s\n' 'retained poteto backup' > "$destination_root/poteto-mode.yaml.backup"
  printf '%s\n' 'retained poteto backup 2' > "$destination_root/poteto-mode.yaml.backup.2"
  printf '%s\n' 'retained dr backup' > "$destination_root/dr-eggbot.yaml.backup"
  printf '%s\n' 'retained dr backup 1' > "$destination_root/dr-eggbot.yaml.backup.1"
  cp -a "$destination_root" "$expected_root"
  printf '0\n' > "$count_file"

  if PATH="$mock_bin:$PATH" \
    OMARCHY_REAL_MV="$real_mv" \
    OMARCHY_MV_COUNT_FILE="$count_file" \
    OMARCHY_MV_FAIL_AT="$fail_at" \
    run_installer "$source_root" "$destination_root" \
    recipes/poteto-mode.yaml recipes/dr-eggbot.yaml \
    > "$case_dir/installer.log" 2>&1; then
    if (( fail_at != 0 )); then
      fail "The installer ignored injected mv failure $fail_at."
    fi
  elif (( fail_at == 0 )); then
    cat "$case_dir/installer.log" >&2
    fail 'The control installation failed without an injected mv failure.'
  fi

  [[ "$(cat "$count_file")" -ge "$fail_at" ]] || fail "The installer did not reach injected mv invocation $fail_at."
  if (( fail_at == 0 )); then
    [[ "$(cat "$count_file")" -eq 4 ]] || fail 'The control installation invoked unexpected extra mv commands.'
    assert_content 'new poteto' "$destination_root/poteto-mode.yaml"
    assert_content 'new dr-eggbot' "$destination_root/dr-eggbot.yaml"
    assert_content 'old poteto' "$destination_root/poteto-mode.yaml.backup.1"
    assert_content 'old dr-eggbot' "$destination_root/dr-eggbot.yaml.backup.2"
  elif ! diff -r "$expected_root" "$destination_root"; then
    cat "$case_dir/installer.log" >&2
    fail "Commit failure $fail_at did not restore the complete initial destination and backup state."
  fi
)

# With two pre-existing recipes, the four commit invocations are: preserve the
# first original, install it, preserve the second original, then install it.
run_commit_case 0
commit_failures=0
for fail_at in 1 2 3 4; do
  if ! run_commit_case "$fail_at"; then
    commit_failures=$((commit_failures + 1))
  fi
done
(( commit_failures == 0 )) || fail "$commit_failures commit-phase rollback cases failed."

printf 'Recipe-installer tests passed: symlink replacement, owner backups, backup retention, staging failure, and commit rollback.\n'
