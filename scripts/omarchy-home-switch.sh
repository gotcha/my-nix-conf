#!/usr/bin/env bash
set -eu

HOME_MANAGER="${HOME_MANAGER:-@HOME_MANAGER@}"
OMARCHY_FLAKE="${OMARCHY_FLAKE:-@OMARCHY_FLAKE@}"

mode="${1:-build}"
if [[ "$mode" != "build" && "$mode" != "switch" && "$mode" != "print-account" ]]; then
  printf 'Usage: omarchy-home-switch [build|switch|print-account]\n' >&2
  exit 64
fi

uid="$(id -u)"
if [[ "$uid" == "0" ]]; then
  printf 'Run this as your normal Omarchy account, without sudo.\n' >&2
  exit 64
fi

account="$(id -un)"
if [[ ! "$account" =~ ^[a-z_][a-z0-9_-]*$ ]] || [[ "$(id -u "$account")" != "$uid" ]]; then
  printf 'The effective account has an unsafe or inconsistent identity.\n' >&2
  exit 64
fi

if ! passwd_entry="$(getent passwd "$account")" || [[ -z "$passwd_entry" || "$passwd_entry" == *$'\n'* ]]; then
  printf 'Could not read one passwd record for this account.\n' >&2
  exit 64
fi
IFS=: read -r -a passwd_fields <<<"$passwd_entry"
if [[ "${#passwd_fields[@]}" != 7 ]]; then
  printf 'The passwd record must contain exactly seven fields.\n' >&2
  exit 64
fi
passwd_account="${passwd_fields[0]}"
passwd_uid="${passwd_fields[2]}"
account_home="${passwd_fields[5]}"
if [[ "$passwd_account" != "$account" || "$passwd_uid" != "$uid" ]]; then
  printf 'The passwd record has an inconsistent account identity.\n' >&2
  exit 64
fi
if [[ "$account_home" != /* || "$account_home" == "/" || "$account_home" == "/root" ]]; then
  printf 'The account has an unsafe home-directory or passwd entry.\n' >&2
  exit 64
fi
if [[ "${HOME:-}" != "$account_home" || ! -d "$account_home" || ! -O "$account_home" ]]; then
  printf 'HOME must be the existing, user-owned home from the account database.\n' >&2
  exit 64
fi

export USER="$account"
export HOME="$account_home"

skill_root="${OMARCHY_SKILLS_ROOT:-}"
if [[ -n "$skill_root" ]]; then
  if [[ "$skill_root" != /* || ! -d "$skill_root" ]]; then
    printf 'OMARCHY_SKILLS_ROOT must be an existing absolute directory.\n' >&2
    exit 64
  fi
  # The flake replaces this marker from agent-source-registry.nix. Keeping the
  # registry in Nix prevents the validator from drifting from the link set.
  required_sources=(
@REQUIRED_SOURCES@
  )
  for source in "${required_sources[@]}"; do
    if [[ ! -e "$skill_root/$source" ]]; then
      printf 'The optional skill source is incomplete: %s\n' \
        "$skill_root/$source" >&2
      exit 64
    fi
  done
fi

if [[ "$mode" == "print-account" ]]; then
  printf 'username=%s\nhome=%s\n' "$USER" "$HOME"
  exit 0
fi

# Only this validated invocation binds the flake to USER, HOME, and the
# explicitly selected optional source checkouts. No system operation occurs.
if [[ "$mode" == "switch" ]]; then
  exec "$HOME_MANAGER" switch --flake "$OMARCHY_FLAKE#omarchy" --impure -b backup
else
  exec "$HOME_MANAGER" build --flake "$OMARCHY_FLAKE#omarchy" --impure
fi
