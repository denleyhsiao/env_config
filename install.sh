#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${REPO_DIR}/config"

GITHUB_PROXY="${GITHUB_PROXY:-}"
ENV_PROFILE="${ENV_PROFILE:-}"
ZOXIDE_VERSION="${ZOXIDE_VERSION:-0.9.9}"
SKIP_PKGS=false
SKIP_PLUGINS=false
SKIP_CHSH=false
UPDATE_PLUGINS=false

OS_KEY=""
PROFILE=""
PROFILE_STATE_FILE="${HOME}/.config/env_config/profile"

TMP_DIR=""
BACKUP_STAMP="$(date +%Y%m%d_%H%M%S)"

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

cleanup() {
  if [[ -n "${TMP_DIR}" && -d "${TMP_DIR}" ]]; then
    rm -rf "${TMP_DIR}"
  fi
}
trap cleanup EXIT

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

One-command native environment restore for macOS and Linux.

Options:
  --profile <dev|prod>  Environment profile: dev or prod (also env ENV_PROFILE)
                        Defaults to saved profile, or 'dev' on macOS / 'prod' on Linux
  --github-proxy <url>  GitHub proxy prefix for domestic networks
                        (e.g. https://ghfast.top or env GITHUB_PROXY=...)
  --skip-pkgs           Skip installing system packages and zoxide
  --skip-plugins        Skip installing zsh/vim/tmux plugins
  --no-chsh             Do not change the default login shell to zsh
  --update              Update already-installed plugin managers/plugins
  -h, --help            Show this help message

Examples:
  ./install.sh
  ./install.sh --profile dev
  ./install.sh --profile prod --github-proxy https://ghfast.top
  GITHUB_PROXY=https://ghfast.top ./install.sh
EOF
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --profile)
        [[ $# -ge 2 ]] || { err "--profile requires an argument (dev or prod)"; exit 1; }
        ENV_PROFILE="$2"
        shift 2
        ;;
      --profile=*)
        ENV_PROFILE="${1#*=}"
        shift
        ;;
      --github-proxy)
        [[ $# -ge 2 ]] || { err "--github-proxy requires a URL argument"; exit 1; }
        GITHUB_PROXY="$2"
        shift 2
        ;;
      --github-proxy=*)
        GITHUB_PROXY="${1#*=}"
        shift
        ;;
      --skip-pkgs)
        SKIP_PKGS=true
        shift
        ;;
      --skip-plugins)
        SKIP_PLUGINS=true
        shift
        ;;
      --no-chsh)
        SKIP_CHSH=true
        shift
        ;;
      --update)
        UPDATE_PLUGINS=true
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

  if [[ -n "${GITHUB_PROXY}" ]]; then
    GITHUB_PROXY="${GITHUB_PROXY%/}/"
  fi
}

normalize_profile() {
  case "$1" in
    dev|development) printf 'dev\n' ;;
    prod|production) printf 'prod\n' ;;
    *)
      err "Invalid profile: '$1'. Expected 'dev' or 'prod'."
      exit 1
      ;;
  esac
}

detect_os_and_profile() {
  case "$(uname -s)" in
    Darwin)               OS_KEY="darwin" ;;
    Linux)                OS_KEY="linux" ;;
    MINGW*|MSYS*|CYGWIN*) OS_KEY="windows" ;;
    *)                    OS_KEY="" ;;
  esac

  if [[ -n "${ENV_PROFILE}" ]]; then
    PROFILE="$(normalize_profile "${ENV_PROFILE}")"
  elif [[ -f "${PROFILE_STATE_FILE}" ]]; then
    local saved_profile
    saved_profile="$(tr -d '[:space:]' < "${PROFILE_STATE_FILE}")"
    if [[ -n "${saved_profile}" ]]; then
      PROFILE="$(normalize_profile "${saved_profile}")"
    fi
  fi

  if [[ -z "${PROFILE}" ]]; then
    if [[ "${OS_KEY}" == "darwin" ]]; then
      PROFILE="dev"
    else
      PROFILE="prod"
    fi
  fi

  info "Target platform: ${OS_KEY:-unknown}, profile: ${PROFILE}"
}

gh_url() {
  local url="$1"
  if [[ -n "${GITHUB_PROXY}" ]]; then
    printf '%s%s\n' "${GITHUB_PROXY}" "${url}"
  else
    printf '%s\n' "${url}"
  fi
}

curl_download() {
  local url="$1"
  local dest="$2"
  local progress_flag=(-sS)
  if [[ -t 2 ]]; then
    progress_flag=(--progress-bar)
  fi
  curl -fL "${progress_flag[@]}" \
    --connect-timeout 15 \
    --speed-time 15 \
    --speed-limit 1024 \
    --max-time 60 \
    --retry 1 \
    -o "${dest}" "${url}"
}

setup_git_proxy_shim() {
  [[ -n "${GITHUB_PROXY}" ]] || return 0

  local real_git
  real_git="$(command -v git)"
  TMP_DIR="${TMP_DIR:-$(mktemp -d)}"
  mkdir -p "${TMP_DIR}/bin"

  cat > "${TMP_DIR}/bin/git" <<EOF
#!/usr/bin/env sh
exec "${real_git}" \\
  -c "url.${GITHUB_PROXY}https://github.com/.insteadOf=https://github.com/" \\
  -c "url.${GITHUB_PROXY}https://github.com/.insteadOf=https://git::@github.com/" \\
  -c "url.${GITHUB_PROXY}https://github.com/.insteadOf=git://github.com/" \\
  -c "http.lowSpeedLimit=1000" \\
  -c "http.lowSpeedTime=20" \\
  "\$@"
EOF
  chmod +x "${TMP_DIR}/bin/git"
  export PATH="${TMP_DIR}/bin:${PATH}"
  info "Enabled temporary GitHub proxy for git/curl: ${GITHUB_PROXY}"
}

run_as_root() {
  if [[ "$(id -u)" -eq 0 ]]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  else
    return 126
  fi
}

install_packages() {
  if [[ "${SKIP_PKGS}" == "true" ]]; then
    info "Skipping system package installation (--skip-pkgs)."
    return 0
  fi

  local missing=()
  local cmd
  for cmd in git curl zsh vim tmux; do
    if ! command -v "${cmd}" >/dev/null 2>&1; then
      missing+=("${cmd}")
    fi
  done

  if [[ ${#missing[@]} -eq 0 ]]; then
    info "Core tools already installed (git, curl, zsh, vim, tmux)."
  else
    info "Missing core tools: ${missing[*]}"
    local os
    os="$(uname -s)"

    if [[ "${os}" == "Darwin" ]]; then
      if command -v brew >/dev/null 2>&1; then
        info "Installing missing tools via Homebrew..."
        brew install "${missing[@]}"
      else
        warn "Homebrew not found. Please install Homebrew or install manually: ${missing[*]}"
      fi
    elif [[ "${os}" == "Linux" ]]; then
      if command -v apt-get >/dev/null 2>&1; then
        info "Installing missing tools via apt-get..."
        if run_as_root apt-get update && run_as_root env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get install -y "${missing[@]}" ca-certificates; then
          :
        else
          warn "Could not run apt-get (no root/sudo?). Continuing with available tools."
        fi
      elif command -v dnf >/dev/null 2>&1; then
        info "Installing missing tools via dnf..."
        local dnf_pkgs=()
        for cmd in "${missing[@]}"; do
          if [[ "${cmd}" == "vim" ]]; then
            dnf_pkgs+=(vim-enhanced)
          else
            dnf_pkgs+=("${cmd}")
          fi
        done
        if ! run_as_root dnf install -y "${dnf_pkgs[@]}" ca-certificates; then
          warn "Could not run dnf (no root/sudo?). Continuing with available tools."
        fi
      elif command -v yum >/dev/null 2>&1; then
        info "Installing missing tools via yum..."
        local yum_pkgs=()
        for cmd in "${missing[@]}"; do
          if [[ "${cmd}" == "vim" ]]; then
            yum_pkgs+=(vim-enhanced)
          else
            yum_pkgs+=("${cmd}")
          fi
        done
        if ! run_as_root yum install -y "${yum_pkgs[@]}" ca-certificates; then
          warn "Could not run yum (no root/sudo?). Continuing with available tools."
        fi
      elif command -v apk >/dev/null 2>&1; then
        info "Installing missing tools via apk..."
        if ! run_as_root apk add --no-cache "${missing[@]}" ca-certificates ncurses coreutils; then
          warn "Could not run apk (no root/sudo?). Continuing with available tools."
        fi
      elif command -v pacman >/dev/null 2>&1; then
        info "Installing missing tools via pacman..."
        if ! run_as_root pacman -Sy --noconfirm --needed "${missing[@]}"; then
          warn "Could not run pacman (no root/sudo?). Continuing with available tools."
        fi
      else
        warn "Unsupported Linux package manager. Please install manually: ${missing[*]}"
      fi
    else
      warn "Unsupported OS (${os}). Please install manually: ${missing[*]}"
    fi
  fi

  install_zoxide
}

brew_has_bottle() {
  local formula="$1"
  local brew_info
  brew_info="$(HOMEBREW_NO_AUTO_UPDATE=1 brew info "${formula}" 2>/dev/null || true)"
  [[ -n "${brew_info}" ]] || return 1
  printf '%s\n' "${brew_info}" | head -n 1 | grep -q '(bottled)' || return 1
  if printf '%s\n' "${brew_info}" | grep -q '^Installs from source: yes$'; then
    return 1
  fi
  return 0
}

install_zoxide() {
  export PATH="${HOME}/.local/bin:${PATH}"
  if command -v zoxide >/dev/null 2>&1; then
    info "zoxide already installed: $(command -v zoxide)"
    return 0
  fi

  local os arch target
  os="$(uname -s)"
  arch="$(uname -m)"

  if [[ "${os}" == "Darwin" ]] && command -v brew >/dev/null 2>&1; then
    if brew_has_bottle zoxide; then
      info "Installing zoxide via Homebrew..."
      if brew install --force-bottle zoxide; then
        return 0
      fi
    else
      info "No Homebrew bottle available for zoxide on this macOS; using pre-built binary instead."
    fi
  elif [[ "${os}" == "Linux" ]]; then
    if command -v apt-get >/dev/null 2>&1 && apt-cache show zoxide >/dev/null 2>&1; then
      info "Installing zoxide via apt-get..."
      if run_as_root env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get install -y zoxide; then
        return 0
      fi
    elif command -v dnf >/dev/null 2>&1; then
      if run_as_root dnf install -y zoxide 2>/dev/null; then
        return 0
      fi
    elif command -v apk >/dev/null 2>&1 && run_as_root apk add --no-cache zoxide 2>/dev/null; then
      return 0
    elif command -v pacman >/dev/null 2>&1 && run_as_root pacman -Sy --noconfirm --needed zoxide 2>/dev/null; then
      return 0
    fi
  fi

  case "${arch}" in
    x86_64|amd64)   arch="x86_64" ;;
    aarch64|arm64)  arch="aarch64" ;;
    *)
      warn "Skipping zoxide binary fallback for unsupported architecture: ${arch}"
      return 0
      ;;
  esac

  case "${os}" in
    Linux)  target="${arch}-unknown-linux-musl" ;;
    Darwin) target="${arch}-apple-darwin" ;;
    *)
      warn "Skipping zoxide binary fallback for unsupported OS: ${os}"
      return 0
      ;;
  esac

  if ! command -v curl >/dev/null 2>&1 || ! command -v tar >/dev/null 2>&1; then
    warn "curl or tar unavailable; skipping zoxide installation."
    return 0
  fi

  TMP_DIR="${TMP_DIR:-$(mktemp -d)}"
  local archive="${TMP_DIR}/zoxide.tar.gz"
  local url
  url="$(gh_url "https://github.com/ajeetdsouza/zoxide/releases/download/v${ZOXIDE_VERSION}/zoxide-${ZOXIDE_VERSION}-${target}.tar.gz")"

  info "Downloading zoxide v${ZOXIDE_VERSION} (${url}) -> ~/.local/bin/zoxide..."
  if curl_download "${url}" "${archive}"; then
    mkdir -p "${HOME}/.local/bin" "${TMP_DIR}/zoxide"
    if tar -xzf "${archive}" -C "${TMP_DIR}/zoxide" zoxide; then
      mv "${TMP_DIR}/zoxide/zoxide" "${HOME}/.local/bin/zoxide"
      chmod +x "${HOME}/.local/bin/zoxide"
      info "Installed zoxide to ${HOME}/.local/bin/zoxide"
    else
      warn "Failed to extract zoxide archive; continuing without zoxide."
    fi
  else
    warn "Failed to download zoxide from ${url}; continuing without zoxide."
  fi
}

link_file() {
  local src="$1"
  local dst="$2"

  if [[ ! -e "${src}" ]]; then
    err "Source config file not found: ${src}"
    exit 1
  fi

  if [[ -L "${dst}" ]]; then
    local current_target
    current_target="$(readlink "${dst}")"
    if [[ "${current_target}" == "${src}" ]]; then
      info "Already linked: ${dst} -> ${src}"
      return 0
    elif [[ "${current_target}" == "${CONFIG_DIR}/"* ]]; then
      ln -sfn "${src}" "${dst}"
      info "Switched link: ${dst} -> ${src}"
      return 0
    fi
  fi

  if [[ -e "${dst}" || -L "${dst}" ]]; then
    local backup="${dst}.bak.${BACKUP_STAMP}"
    mv "${dst}" "${backup}"
    warn "Backed up existing ${dst} -> ${backup}"
  fi

  ln -s "${src}" "${dst}"
  info "Linked: ${dst} -> ${src}"
}

link_dotfiles() {
  info "Linking dotfiles from ${CONFIG_DIR}..."
  mkdir -p "${HOME}/.cache"

  link_file "${CONFIG_DIR}/antigen-zshrc"    "${HOME}/.zshrc"
  link_file "${CONFIG_DIR}/vimrc"            "${HOME}/.vimrc"
  link_file "${CONFIG_DIR}/tmux.conf"        "${HOME}/.tmux.conf"
  link_file "${CONFIG_DIR}/gitconfig"        "${HOME}/.gitconfig"
  link_file "${CONFIG_DIR}/gitignore_global" "${HOME}/.gitignore_global"

  mkdir -p "$(dirname "${PROFILE_STATE_FILE}")"
  printf '%s\n' "${PROFILE}" > "${PROFILE_STATE_FILE}"

  if [[ -n "${OS_KEY}" && -f "${CONFIG_DIR}/os/${OS_KEY}/gitconfig" ]]; then
    link_file "${CONFIG_DIR}/os/${OS_KEY}/gitconfig" "${HOME}/.gitconfig.os"
  fi

  link_file "${CONFIG_DIR}/profiles/${PROFILE}/gitconfig" "${HOME}/.gitconfig.profile"
  link_file "${CONFIG_DIR}/profiles/${PROFILE}/zshrc"     "${HOME}/.zshrc.profile"
}

install_ssh_config() {
  local src="${CONFIG_DIR}/ssh_config"
  [[ -f "${src}" ]] || return 0

  local ssh_dir="${HOME}/.ssh"
  local ssh_conf_d="${ssh_dir}/config.d"
  local dst="${ssh_conf_d}/env_config.conf"
  local ssh_config="${ssh_dir}/config"

  mkdir -p "${ssh_conf_d}"
  chmod 700 "${ssh_dir}" "${ssh_conf_d}"

  if [[ -f "${dst}" ]] && cmp -s "${src}" "${dst}"; then
    chmod 600 "${dst}"
    info "SSH config already up to date: ${dst}"
  else
    cp "${src}" "${dst}"
    chmod 600 "${dst}"
    info "Installed SSH config: ${dst} (chmod 600)"
  fi

  if [[ ! -e "${ssh_config}" ]]; then
    : > "${ssh_config}"
    chmod 600 "${ssh_config}"
  else
    chmod 600 "${ssh_config}"
  fi

  if grep -qF "# >>> env_config ssh include >>>" "${ssh_config}" \
    || grep -qE '^[[:space:]]*Include[[:space:]]+(~\/\.ssh\/)?config\.d\/\*\.conf([[:space:]]|$)' "${ssh_config}"; then
    info "SSH config already includes config.d/*.conf: ${ssh_config}"
  else
    if [[ -s "${ssh_config}" ]]; then
      printf '\n' >> "${ssh_config}"
    fi
    cat >> "${ssh_config}" <<'EOF'
# >>> env_config ssh include >>>
Match all
Include ~/.ssh/config.d/*.conf
# <<< env_config ssh include <<<
EOF
    chmod 600 "${ssh_config}"
    info "Added Include ~/.ssh/config.d/*.conf to ${ssh_config}"
  fi
}

clone_or_update() {
  local repo_url="$1"
  local dest="$2"

  if [[ -d "${dest}/.git" ]]; then
    if [[ "${UPDATE_PLUGINS}" == "true" ]]; then
      info "Updating ${dest}..."
      git -C "${dest}" pull --ff-only || warn "Failed to update ${dest}, keeping existing version."
    else
      info "Already present: ${dest}"
    fi
  else
    if [[ -e "${dest}" ]]; then
      warn "Removing incomplete directory: ${dest}"
      rm -rf "${dest}"
    fi
    mkdir -p "$(dirname "${dest}")"
    info "Cloning ${repo_url} -> ${dest}..."
    git clone --depth=1 "${repo_url}" "${dest}"
  fi
}

install_zasync_if_needed() {
  local async_file="${HOME}/.antigen/bundles/marlonrichert/zsh-autocomplete-main/Functions/Init/.autocomplete__async"
  [[ -f "${async_file}" ]] || return 0

  local zasync_commit
  zasync_commit="$(sed -n 's/.*zasync_commit=\([0-9a-f]*\).*/\1/p' "${async_file}")"
  [[ -n "${zasync_commit}" ]] || return 0

  local zasync_dir="${HOME}/.cache/zsh/zasync"
  if [[ -d "${zasync_dir}/.git" ]]; then
    local head_commit
    head_commit="$(git -C "${zasync_dir}" rev-parse HEAD 2>/dev/null || true)"
    if [[ "${head_commit}" == "${zasync_commit}" ]]; then
      info "zasync already at ${zasync_commit}"
      return 0
    fi
  fi

  info "Pre-fetching zasync (${zasync_commit})..."
  mkdir -p "${zasync_dir}"
  git init -q "${zasync_dir}"
  git -C "${zasync_dir}" fetch -q --depth 1 -- https://github.com/marlonrichert/zasync.git "${zasync_commit}"
  git -C "${zasync_dir}" checkout -q --detach "${zasync_commit}"
}

install_plugins() {
  if [[ "${SKIP_PLUGINS}" == "true" ]]; then
    info "Skipping plugin installation (--skip-plugins)."
    return 0
  fi

  for cmd in git curl; do
    if ! command -v "${cmd}" >/dev/null 2>&1; then
      err "'${cmd}' is required to install plugins. Please install it first."
      exit 1
    fi
  done

  setup_git_proxy_shim

  # 1. Zsh (antigen)
  clone_or_update "https://github.com/zsh-users/antigen.git" "${HOME}/.zsh/antigen"
  if command -v zsh >/dev/null 2>&1; then
    info "Installing zsh plugins via antigen..."
    _ANTIGEN_INTERACTIVE=false zsh -c 'source "${HOME}/.zshrc"'
    if [[ "${UPDATE_PLUGINS}" == "true" ]]; then
      info "Updating zsh plugins via antigen..."
      _ANTIGEN_INTERACTIVE=false zsh -c 'source "${HOME}/.zshrc" && antigen update'
    fi
    install_zasync_if_needed
  else
    warn "zsh not found; skipped antigen bundle pre-installation."
  fi

  # 2. Vim (vim-plug)
  local plug_vim="${HOME}/.vim/autoload/plug.vim"
  if [[ ! -f "${plug_vim}" || "${UPDATE_PLUGINS}" == "true" ]]; then
    info "Downloading vim-plug..."
    mkdir -p "$(dirname "${plug_vim}")"
    curl_download "$(gh_url "https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim")" "${plug_vim}"
  else
    info "Already present: ${plug_vim}"
  fi

  if command -v vim >/dev/null 2>&1; then
    local vim_plug_cmd='PlugInstall --sync'
    if [[ "${UPDATE_PLUGINS}" == "true" ]]; then
      vim_plug_cmd='PlugUpdate --sync'
    fi
    info "Installing/updating vim plugins via vim-plug (${vim_plug_cmd})..."
    if vim --help 2>&1 | grep -q -- '--not-a-term'; then
      vim --not-a-term -u "${HOME}/.vimrc" +"${vim_plug_cmd}" +qa </dev/null >/dev/null 2>&1
    else
      vim -es -u "${HOME}/.vimrc" +"${vim_plug_cmd}" +qa </dev/null >/dev/null 2>&1 || true
    fi
    if [[ -t 1 ]]; then
      stty sane 2>/dev/null || true
    fi
  else
    warn "vim not found; skipped vim plugin installation."
  fi

  # 3. Tmux (tpm)
  clone_or_update "https://github.com/tmux-plugins/tpm.git" "${HOME}/.tmux/plugins/tpm"
  if [[ -x "${HOME}/.tmux/plugins/tpm/bin/install_plugins" ]]; then
    if command -v tmux >/dev/null 2>&1; then
      tmux set-environment -g TMUX_PLUGIN_MANAGER_PATH "${HOME}/.tmux/plugins/" 2>/dev/null || true
    fi
    info "Installing tmux plugins via tpm..."
    TMUX_PLUGIN_MANAGER_PATH="${HOME}/.tmux/plugins/" "${HOME}/.tmux/plugins/tpm/bin/install_plugins"
  fi
  if [[ "${UPDATE_PLUGINS}" == "true" && -x "${HOME}/.tmux/plugins/tpm/bin/update_plugins" ]]; then
    info "Updating tmux plugins via tpm..."
    TMUX_PLUGIN_MANAGER_PATH="${HOME}/.tmux/plugins/" "${HOME}/.tmux/plugins/tpm/bin/update_plugins" all
  fi
}

get_login_shell() {
  local user="${USER:-$(id -un)}"
  if [[ "$(uname -s)" == "Darwin" ]] && command -v dscl >/dev/null 2>&1; then
    dscl . -read "/Users/${user}" UserShell 2>/dev/null | awk '{print $2}'
  elif command -v getent >/dev/null 2>&1; then
    getent passwd "${user}" 2>/dev/null | cut -d: -f7
  else
    printf '%s\n' "${SHELL:-}"
  fi
}

maybe_set_default_shell() {
  if [[ "${SKIP_CHSH}" == "true" ]]; then
    return 0
  fi

  if ! command -v zsh >/dev/null 2>&1; then
    return 0
  fi

  local zsh_path current_shell
  zsh_path="$(command -v zsh)"
  current_shell="$(get_login_shell)"

  if [[ "${current_shell}" == "${zsh_path}" ]]; then
    info "Default login shell is already zsh (${zsh_path})."
    return 0
  fi

  if [[ -t 0 ]] && command -v chsh >/dev/null 2>&1; then
    info "Setting default login shell to ${zsh_path}..."
    if ! chsh -s "${zsh_path}"; then
      warn "chsh failed. You can switch manually later with: chsh -s ${zsh_path}"
    fi
  else
    info "To set zsh as your default shell, run: chsh -s ${zsh_path}"
  fi
}

check_local_git_identity() {
  command -v git >/dev/null 2>&1 || return 0
  local git_name git_email
  git_name="$(git config --global --includes --get user.name 2>/dev/null || true)"
  git_email="$(git config --global --includes --get user.email 2>/dev/null || true)"
  if [[ -z "${git_name}" || -z "${git_email}" ]]; then
    warn "Git user.name or user.email is not configured."
    info "Configure your personal identity in ~/.gitconfig.local (not tracked by git):"
    info "  cp \"${CONFIG_DIR}/gitconfig.local.example\" \"\${HOME}/.gitconfig.local\""
    info "  git config --file \"\${HOME}/.gitconfig.local\" user.name \"Your Name\""
    info "  git config --file \"\${HOME}/.gitconfig.local\" user.email \"you@example.com\""
  fi
}

main() {
  parse_args "$@"
  detect_os_and_profile
  install_packages
  link_dotfiles
  install_ssh_config
  install_plugins
  maybe_set_default_shell
  check_local_git_identity

  info "Done! Start a new zsh session with: exec zsh"
}

main "$@"
