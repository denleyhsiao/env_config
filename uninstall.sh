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

unlink_managed_file() {
  local dst="$1"

  if [[ -L "${dst}" ]]; then
    local target
    target="$(readlink "${dst}")"
    if [[ "${target}" == "${CONFIG_DIR}/"* ]]; then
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
      return 0
    fi
  fi

  if [[ -e "${dst}" || -L "${dst}" ]]; then
    warn "Skipping ${dst} (not managed by ${REPO_DIR})"
  else
    info "Not present: ${dst}"
  fi
}

unlink_managed_file "${HOME}/.zshrc"
unlink_managed_file "${HOME}/.zshrc.profile"
unlink_managed_file "${HOME}/.vimrc"
unlink_managed_file "${HOME}/.tmux.conf"
unlink_managed_file "${HOME}/.gitconfig"
unlink_managed_file "${HOME}/.gitconfig.os"
unlink_managed_file "${HOME}/.gitconfig.profile"
unlink_managed_file "${HOME}/.gitignore_global"

if [[ -f "${HOME}/.config/env_config/profile" ]]; then
  rm -f "${HOME}/.config/env_config/profile"
  rmdir "${HOME}/.config/env_config" 2>/dev/null || true
  info "Removed saved profile state."
fi

uninstall_ssh_config() {
  local ssh_dir="${HOME}/.ssh"
  local ssh_conf_d="${ssh_dir}/config.d"
  local managed_conf="${ssh_conf_d}/env_config.conf"
  local ssh_config="${ssh_dir}/config"

  if [[ -e "${managed_conf}" || -L "${managed_conf}" ]]; then
    rm -f "${managed_conf}"
    info "Removed SSH config: ${managed_conf}"
  fi

  if [[ -d "${ssh_conf_d}" ]]; then
    rmdir "${ssh_conf_d}" 2>/dev/null || true
  fi

  if [[ -f "${ssh_config}" ]] && grep -qF "# >>> env_config ssh include >>>" "${ssh_config}"; then
    local tmp_file
    tmp_file="$(mktemp)"
    awk '
      /^# >>> env_config ssh include >>>$/ { skip=1; next }
      /^# <<< env_config ssh include <<<$/ { skip=0; next }
      !skip { lines[++n] = $0 }
      END {
        while (n > 0 && lines[n] == "") n--
        for (i = 1; i <= n; i++) print lines[i]
      }
    ' "${ssh_config}" > "${tmp_file}"

    if [[ -s "${tmp_file}" ]]; then
      chmod 600 "${tmp_file}"
      mv "${tmp_file}" "${ssh_config}"
      info "Removed env_config Include block from ${ssh_config}"
    else
      rm -f "${tmp_file}" "${ssh_config}"
      info "Removed empty ${ssh_config}"
    fi
  fi
}

uninstall_ssh_config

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
