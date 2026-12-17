#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 3 ]]; then
  printf 'Usage: install-goose-recipes SOURCE_ROOT DESTINATION_ROOT RECIPE...\n' >&2
  exit 64
fi

source_root=$1
destination_root=$2
shift 2
if [[ "$source_root" != /* || ! -d "$source_root" || "$destination_root" != /* ]]; then
  printf 'Source and destination roots must be absolute; the source root must exist.\n' >&2
  exit 64
fi

mkdir -p -- "$destination_root"
staging_root=$(mktemp -d "$destination_root/.home-manager-recipes.XXXXXX")
trap 'rm -rf -- "${staging_root:?}"' EXIT

# Stage the complete set first. A missing source or duplicate output name must
# leave every existing destination untouched.
for recipe in "$@"; do
  case "$recipe" in
    '' | /* | .. | ../* | */.. | */../*)
      printf 'Unsafe recipe path: %s\n' "$recipe" >&2
      exit 64
      ;;
  esac
  source_path="$source_root/$recipe"
  output_name="${recipe##*/}"
  staged_path="$staging_root/$output_name"
  if [[ ! -f "$source_path" ]]; then
    printf 'Missing recipe source: %s\n' "$source_path" >&2
    exit 64
  fi
  if [[ -e "$staged_path" ]]; then
    printf 'Duplicate recipe output name: %s\n' "$output_name" >&2
    exit 64
  fi
  cp -- "$source_path" "$staged_path"
done

installed_destinations=()
preserved_destinations=()
preserved_backups=()

rollback_commit() {
  local rollback_failed=0
  local i destination backup

  # Undo installations first, then put preserved originals back. Both lists are
  # traversed in reverse order; backups from earlier invocations are untouched.
  for ((i = ${#installed_destinations[@]} - 1; i >= 0; i--)); do
    destination=${installed_destinations[$i]}
    if [[ -e "$destination" || -L "$destination" ]]; then
      if ! rm -f -- "$destination"; then
        printf 'Rollback could not remove new recipe: %s\n' "$destination" >&2
        rollback_failed=1
      fi
    fi
  done
  for ((i = ${#preserved_destinations[@]} - 1; i >= 0; i--)); do
    destination=${preserved_destinations[$i]}
    backup=${preserved_backups[$i]}
    if [[ -e "$destination" || -L "$destination" ]]; then
      printf 'Rollback could not replace unexpected destination: %s\n' "$destination" >&2
      rollback_failed=1
    elif [[ ! -e "$backup" && ! -L "$backup" ]]; then
      printf 'Rollback backup is missing: %s\n' "$backup" >&2
      rollback_failed=1
    elif ! mv -- "$backup" "$destination"; then
      printf 'Rollback could not restore original recipe: %s\n' "$destination" >&2
      rollback_failed=1
    fi
  done
  return "$rollback_failed"
}

rollback_and_fail() {
  printf 'Recipe installation failed; rolling back this invocation.\n' >&2
  if ! rollback_commit; then
    printf 'Recipe rollback was incomplete; inspect the destination and its backups.\n' >&2
  fi
  exit 1
}

for recipe in "$@"; do
  output_name="${recipe##*/}"
  destination="$destination_root/$output_name"
  if [[ -e "$destination" || -L "$destination" ]]; then
    backup="$destination.backup"
    suffix=0
    while [[ -e "$backup" || -L "$backup" ]]; do
      suffix=$((suffix + 1))
      backup="$destination.backup.$suffix"
    done
    # Rename the exact directory entry. In particular, preserve a symlink as a
    # symlink rather than copying through it into its external target.
    if ! mv -- "$destination" "$backup"; then
      rollback_and_fail
    fi
    preserved_destinations+=("$destination")
    preserved_backups+=("$backup")
  fi
  # The staged file and destination share a filesystem, so this is an atomic
  # rename of a regular file into the now-vacant destination.
  if ! mv -- "$staging_root/$output_name" "$destination"; then
    rollback_and_fail
  fi
  installed_destinations+=("$destination")
done
