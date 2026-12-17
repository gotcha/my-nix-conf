#!/usr/bin/env bash
# Exercise identity validation without changing an account or invoking HM.
set -euo pipefail

script="${OMARCHY_WRAPPER_UNDER_TEST:?Set OMARCHY_WRAPPER_UNDER_TEST to the generated wrapper.}"
work=$(mktemp -d "${TMPDIR:-/tmp}/omarchy-account-test.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
mock_bin="$work/bin"
case_home="$work/home"
log="$work/home-manager-calls"
mkdir -p "$mock_bin" "$case_home"

cat > "$mock_bin/id" <<'EOF'
#!/usr/bin/env bash
set -eu
case "${1:-}" in
  -u)
    if [[ $# == 1 ]]; then
      printf '%s\n' "$MOCK_UID"
    elif [[ $# == 2 ]]; then
      [[ -n "${MOCK_QUERY_UID:-}" ]] || exit 2
      printf '%s\n' "$MOCK_QUERY_UID"
    else
      exit 2
    fi
    ;;
  -un)
    [[ $# == 1 ]] || exit 2
    printf '%s\n' "$MOCK_ACCOUNT"
    ;;
  *) exit 2 ;;
esac
EOF
cat > "$mock_bin/getent" <<'EOF'
#!/usr/bin/env bash
set -eu
[[ "${MOCK_PASSWD_FAIL:-0}" != 1 ]] || exit 2
[[ $# -eq 2 ]] || exit 2
[[ $1 == passwd ]] || exit 2
[[ $2 == "${MOCK_ACCOUNT:-}" ]] || exit 2
printf '%s\n' "$MOCK_PASSWD_RECORD"
EOF
cat > "$mock_bin/home-manager" <<'EOF'
#!/usr/bin/env bash
set -eu
{
  printf 'USER=%s\nHOME=%s\n' "$USER" "$HOME"
  printf 'arg=%s\n' "$@"
} > "$CALL_LOG"
EOF
chmod +x "$mock_bin/id" "$mock_bin/getent" "$mock_bin/home-manager"

fail() {
  printf '%s\n' "$*" >&2
  exit 1
}

reset_case() {
  uid=1000
  account=vmtest
  query_uid=1000
  inherited_home="$case_home"
  passwd_record="$account:x:1000:1000:Test User:$case_home:/bin/zsh"
  passwd_fail=0
  skill_root=
  rm -f "$log"
}

run_wrapper() {
  env -i \
    PATH="$mock_bin:$PATH" \
    HOME="$inherited_home" \
    USER=untrusted-environment \
    MOCK_UID="$uid" \
    MOCK_ACCOUNT="$account" \
    MOCK_QUERY_UID="$query_uid" \
    MOCK_PASSWD_RECORD="$passwd_record" \
    MOCK_PASSWD_FAIL="$passwd_fail" \
    OMARCHY_SKILLS_ROOT="$skill_root" \
    OMARCHY_FLAKE=git+file:///test-flake \
    HOME_MANAGER="$mock_bin/home-manager" \
    CALL_LOG="$log" \
    bash "$script" "$@"
}

expect_reject() {
  local expected=$1
  local output
  shift
  if output=$(run_wrapper "$@" 2>&1); then
    fail "Expected rejection ($expected), got success: $output"
  fi
  [[ "$output" == *"$expected"* ]] || fail "Wrong rejection: $output"
  [[ ! -e "$log" ]] || fail "A rejected case invoked Home Manager: $expected"
}

reset_case
output=$(run_wrapper print-account)
[[ "$output" == "username=vmtest
home=$case_home" ]] || fail "Unexpected account output: $output"
[[ ! -e "$log" ]] || fail "print-account invoked Home Manager"

run_wrapper build
diff -u <(
  printf '%s\n' \
    "USER=vmtest" \
    "HOME=$case_home" \
    arg=build arg=--flake arg=git+file:///test-flake#omarchy arg=--impure
) "$log"
rm -f "$log"
run_wrapper switch
diff -u <(
  printf '%s\n' \
    "USER=vmtest" \
    "HOME=$case_home" \
    arg=switch arg=--flake arg=git+file:///test-flake#omarchy arg=--impure arg=-b arg=backup
) "$log"

reset_case
expect_reject Usage invalid
reset_case
uid=0
account=root
expect_reject 'without sudo' print-account
reset_case
account=MixedCase
expect_reject 'unsafe or inconsistent identity' print-account
reset_case
query_uid=1001
expect_reject 'unsafe or inconsistent identity' print-account
reset_case
passwd_fail=1
expect_reject 'one passwd record' print-account
reset_case
passwd_record=
expect_reject 'one passwd record' print-account
reset_case
passwd_record="$passwd_record"$'\n'"vmtest:x:1000:1000:Other:$case_home:/bin/zsh"
expect_reject 'one passwd record' print-account
reset_case
passwd_record="other:x:1000:1000:Test User:$case_home:/bin/zsh"
expect_reject 'inconsistent account identity' print-account
reset_case
passwd_record="$account:x:1001:1000:Test User:$case_home:/bin/zsh"
expect_reject 'inconsistent account identity' print-account

for unsafe in / /root relative; do
  reset_case
  inherited_home="$unsafe"
  passwd_record="$account:x:1000:1000:Test User:$unsafe:/bin/zsh"
  expect_reject 'unsafe home-directory or passwd entry' print-account
done

reset_case
passwd_record="$account:x:1000:1000:Test User:$case_home"
expect_reject 'exactly seven fields' print-account
reset_case
passwd_record="$account:x:1000:1000:Test User:$case_home:/bin/zsh:extra"
expect_reject 'exactly seven fields' print-account
reset_case
passwd_record="$account:x:1000:1000:Test User::/bin/zsh"
expect_reject 'unsafe home-directory or passwd entry' print-account

reset_case
inherited_home="$work/other-home"
expect_reject 'HOME must be' print-account
reset_case
rm -rf "$case_home"
expect_reject 'HOME must be' print-account
mkdir "$case_home"
reset_case
inherited_home=/etc
passwd_record="$account:x:1000:1000:Test User:/etc:/bin/zsh"
expect_reject 'HOME must be' print-account

reset_case
skill_root=relative
expect_reject 'existing absolute directory' print-account
reset_case
skill_root="$work/missing-sources"
expect_reject 'existing absolute directory' print-account
reset_case
skill_root="$work/incomplete-sources"
mkdir -p "$skill_root/skills"
expect_reject 'source is incomplete' print-account

skill_root="$work/complete-sources"
required_sources=(
@REQUIRED_SOURCES@
)
for source in "${required_sources[@]}"; do
  mkdir -p "$skill_root/$(dirname "$source")"
  if [[ $(basename "$source") == *.* ]]; then
    : > "$skill_root/$source"
  else
    mkdir -p "$skill_root/$source"
  fi
done
run_wrapper print-account > /dev/null
for source in "${required_sources[@]}"; do
  rm -rf -- "${skill_root:?}/$source"
  expect_reject 'source is incomplete' print-account
  mkdir -p "$skill_root/$(dirname "$source")"
  if [[ $(basename "$source") == *.* ]]; then
    : > "$skill_root/$source"
  else
    mkdir -p "$skill_root/$source"
  fi
done

printf 'Account-wrapper tests passed: valid build/switch, identity rejection, home ownership, and source validation.\n'
