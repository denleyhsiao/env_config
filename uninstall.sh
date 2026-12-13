#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${REPO_DIR}/config"
PURGE=false

if [[ -t 1 ]]; then
  C_INFO='\033[0;32m'
  C_WARN='\033[0;33m'
  C_ERR='\033[0;31m'
  C_RESET='\033[0m'
else
  C_INFO=''
  C_WARN=''
  C_ERR=''
  C_RESET=''
fi

info() { printf "${C_INFO}[INFO]${C_RESET} %s\n" "$*"; }
warn() { printf "${C_WARN}[WARN]${C_RESET} %s\n" "$*" >&2; }
err()  { printf "${C_ERR}[ERROR]${C_RESET} %s\n" "$*" >&2; }

usage() {
  cat <<'EOF'
Usage: ./uninstall.sh [options]

Unlink dotfiles managed by this repository and restore the latest backups if present.

Options:
  --purge     Also remove installed plugin managers, plugins, and ~/.local/bin/zoxide
  -h, --help  Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --purge)
      PURGE=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      err "Unknown option: $1"
      usage
      exit 1
      ;;
  esac
done

unlink_file() {
  local src="$1"
  local dst="$2"

  if [[ -L "${dst}" && "$(readlink "${dst}")" == "${src}" ]]; then
    rm "${dst}"
    info "Removed symlink: ${dst}"

    local latest_backup=""
    local candidate
    for candidate in "${dst}".bak.*; do
      [[ -e "${candidate}" || -L "${candidate}" ]] || continue
      latest_backup="${candidate}"
    done

    if [[ -n "${latest_backup}" ]]; then
      mv "${latest_backup}" "${dst}"
      info "Restored backup: ${latest_backup} -> ${dst}"
    fi
  elif [[ -e "${dst}" || -L "${dst}" ]]; then
    warn "Skipping ${dst} (not managed by ${REPO_DIR})"
  else
    info "Not present: ${dst}"
  fi
}

unlink_file "${CONFIG_DIR}/antigen-zshrc"    "${HOME}/.zshrc"
unlink_file "${CONFIG_DIR}/vimrc"            "${HOME}/.vimrc"
unlink_file "${CONFIG_DIR}/tmux.conf"        "${HOME}/.tmux.conf"
unlink_file "${CONFIG_DIR}/gitconfig"        "${HOME}/.gitconfig"
unlink_file "${CONFIG_DIR}/gitignore_global" "${HOME}/.gitignore_global"

if [[ "${PURGE}" == "true" ]]; then
  info "Purging installed plugin managers, plugins, and local zoxide binary..."
  rm -rf \
    "${HOME}/.zsh/antigen" \
    "${HOME}/.antigen" \
    "${HOME}/.cache/zsh/zasync" \
    "${HOME}/.vim/autoload/plug.vim" \
    "${HOME}/.vim/bundle" \
    "${HOME}/.tmux/plugins" \
    "${HOME}/.local/bin/zoxide"
fi

info "Uninstall complete."
