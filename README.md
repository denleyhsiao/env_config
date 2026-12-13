# env_config
我的开发配置环境（`zsh` / `vim` / `tmux` / `git` / `zoxide`），支持 macOS 与主流 Linux 发行版（Ubuntu / Debian / Alibaba Cloud Linux / CentOS / Alpine）一键还原。

## 新机器一键还原

* 海外或可直连 GitHub 的机器：
  ```bash
  git clone https://github.com/denleyhsiao/env_config.git ~/.env_config && ~/.env_config/install.sh
  ```
* 国内 / 阿里云服务器（通过 `GITHUB_PROXY` 指定 GitHub 代理前缀，克隆仓库及安装所有插件均走代理，且不会污染 `~/.gitconfig`）：
  ```bash
  GITHUB_PROXY=https://ghfast.top
  git clone "${GITHUB_PROXY}/https://github.com/denleyhsiao/env_config.git" ~/.env_config && GITHUB_PROXY="${GITHUB_PROXY}" ~/.env_config/install.sh
  ```
* `install.sh` 会幂等完成以下步骤：
  1. 自动检测系统包管理器（`brew` / `apt` / `dnf` / `yum` / `apk` / `pacman`）补齐缺失的基础工具（`git`、`curl`、`zsh`、`vim`、`tmux`），并在需要时安装 `zoxide` 到 `~/.local/bin/zoxide`。
  2. 将 `config/` 下的配置文件软链到 `~/`（已有原文件会自动备份为 `*.bak.<时间戳>`）。
  3. 预装 `antigen`（含 `zasync`）、`vim-plug`、`tpm` 及全部插件。
  4. 交互式终端下自动切换默认 Shell 为 `zsh`（或输出 `chsh` 命令）。

### 常用参数与日常维护
* 平时更新配置只需拉取仓库（软链立即生效）：
  ```bash
  git -C ~/.env_config pull
  ```
* 仅同步配置与插件（跳过系统包安装，适合无 `root` 权限的机器）：
  ```bash
  ~/.env_config/install.sh --skip-pkgs
  ```
* 更新已安装的插件管理器和插件：
  ```bash
  ~/.env_config/install.sh --update
  ```
* 卸载并自动恢复最近的备份文件（加 `--purge` 可一并清理插件目录与 `~/.local/bin/zoxide`）：
  ```bash
  ~/.env_config/uninstall.sh
  ```
* 查看全部参数：
  ```bash
  ~/.env_config/install.sh --help
  ```
