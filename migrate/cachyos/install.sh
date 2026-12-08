#!/usr/bin/env bash
# install.sh - install this NixOS desktop's package set on CachyOS/Arch.
#
# Usage:
#   ./install.sh              # repo packages, then AUR packages
#   ./install.sh --no-aur     # repo packages only
#   ./install.sh --no-upgrade # skip the full `pacman -Syu` first
#
# Safe to re-run: every install uses --needed.
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
do_aur=1
do_upgrade=1

for arg in "$@"; do
  case "$arg" in
    --no-aur) do_aur=0 ;;
    --no-upgrade) do_upgrade=0 ;;
    -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

if [[ ${EUID:-$(id -u)} -eq 0 ]]; then
  echo "Run this as your normal user; it calls sudo when needed." >&2
  exit 1
fi

# --- helpers -------------------------------------------------------------
read_list() {
  sed -e 's/#.*//' -e 's/[[:space:]]//g' "$1" | grep -v '^$'
}

have() { command -v "$1" >/dev/null 2>&1; }

# --- AUR helper ----------------------------------------------------------
helper=""
for h in paru yay pikaur; do
  if have "$h"; then helper=$h; break; fi
done

if [[ -z $helper && $do_aur -eq 1 ]]; then
  echo "==> No AUR helper found; bootstrapping paru-bin"
  sudo pacman -S --needed --noconfirm base-devel git
  tmp=$(mktemp -d)
  git clone --depth 1 https://aur.archlinux.org/paru-bin.git "$tmp/paru-bin"
  ( cd "$tmp/paru-bin" && makepkg -si --noconfirm )
  rm -rf "$tmp"
  helper=paru
fi

# --- read package lists --------------------------------------------------
mapfile -t repo_pkgs < <(read_list "$here/packages-repo.txt")
mapfile -t aur_pkgs  < <(read_list "$here/packages-aur.txt")
printf '==> %d repo packages, %d AUR packages\n' "${#repo_pkgs[@]}" "${#aur_pkgs[@]}"

# --- full upgrade first (partial upgrades are unsupported on Arch) ------
if [[ $do_upgrade -eq 1 ]]; then
  echo "==> Full system upgrade"
  sudo pacman -Syu --noconfirm
fi

# --- repo packages -------------------------------------------------------
# Drop names that are not in the enabled repos so one bad entry cannot abort
# the whole transaction.
declare -a repo_ok=() repo_skip=()
for p in "${repo_pkgs[@]}"; do
  if pacman -Si "$p" >/dev/null 2>&1; then repo_ok+=("$p"); else repo_skip+=("$p"); fi
done
if ((${#repo_skip[@]})); then
  printf '==> Skipping (not in enabled repos): %s\n' "${repo_skip[*]}" >&2
fi

if ((${#repo_ok[@]})); then
  echo "==> Installing repo packages"
  if ! sudo pacman -S --needed --noconfirm "${repo_ok[@]}"; then
    echo "==> Batch install failed; retrying one package at a time" >&2
    for p in "${repo_ok[@]}"; do
      sudo pacman -S --needed --noconfirm "$p" || echo "FAILED: $p" >&2
    done
  fi
fi

# --- AUR packages --------------------------------------------------------
if [[ $do_aur -eq 1 && ${#aur_pkgs[@]} -gt 0 ]]; then
  echo "==> Installing AUR packages with $helper (builds from source)"
  if ! "$helper" -S --needed --noconfirm "${aur_pkgs[@]}"; then
    echo "==> Batch AUR install failed; retrying one package at a time" >&2
    for p in "${aur_pkgs[@]}"; do
      "$helper" -S --needed --noconfirm "$p" || echo "FAILED: $p" >&2
    done
  fi
fi

echo
echo "==> Done. Reboot or log out/in before using the new Niri session."
echo "    Optional next step: ./system-setup.sh (services, groups, sysctl, zram)."
echo "    Step-by-step manual version: POSTINSTALL.md"
