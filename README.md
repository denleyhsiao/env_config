# env_config
我的开发配置环境（`zsh` / `vim` / `tmux` / `git` / `zoxide`），支持 macOS 与主流 Linux 发行版（Ubuntu / Debian / Alibaba Cloud Linux / CentOS / Alpine）一键还原。

## 新机器一键还原

* 可直连 GitHub 的机器：
  ```bash
  git clone https://github.com/denleyhsiao/env_config.git ~/work/env_config && ~/work/env_config/install.sh
  ```
* 国内 / 阿里云服务器（通过 `GITHUB_PROXY` 指定 GitHub 代理前缀，仅安装第三方插件时走代理，不会污染 `~/.gitconfig`）：
  ```bash
  git clone https://github.com/denleyhsiao/env_config.git ~/work/env_config && GITHUB_PROXY=https://ghfast.top ~/work/env_config/install.sh
  ```
* `install.sh` 会幂等完成以下步骤：
  1. 自动检测系统包管理器（`brew` / `apt` / `dnf` / `yum` / `apk` / `pacman`）补齐缺失的基础工具（`git`、`curl`、`zsh`、`vim`、`tmux`）与 `zoxide`（系统源无 `zoxide` 时自动下载静态二进制到 `~/.local/bin/zoxide`）。
  2. 将 `config/` 下的配置文件软链到 `~/`（已有原文件会自动备份为 `*.bak.<时间戳>`），并将 `config/ssh_config` 以 `chmod 600` 拷贝到 `~/.ssh/config.d/env_config.conf`，在 `~/.ssh/config` 末尾追加 `Include ~/.ssh/config.d/*.conf`（不覆盖本机已有 SSH 配置，本机写在上面的条目优先级更高，可按机器覆写如 Tailscale IP）。
  3. 预装 `antigen`（含 `zasync`）、`vim-plug`、`tpm` 及全部插件。
  4. 交互式终端下自动切换默认 Shell 为 `zsh`（或输出 `chsh` 命令）。

### 常用参数与日常维护
* 平时更新配置只需拉取仓库（软链立即生效；若改动了 `config/ssh_config`，再跑一次轻量同步即可）：
  ```bash
  git -C ~/work/env_config pull
  ~/work/env_config/install.sh --skip-pkgs --skip-plugins --no-chsh
  ```
* 仅同步配置与插件（跳过系统包安装，适合无 `root` 权限的机器）：
  ```bash
  ~/work/env_config/install.sh --skip-pkgs
  ```
* 更新已安装的插件管理器和插件：
  ```bash
  ~/work/env_config/install.sh --update
  ```
* 卸载并自动恢复最近的备份文件（加 `--purge` 可一并清理插件目录与 `~/.local/bin/zoxide`）：
  ```bash
  ~/work/env_config/uninstall.sh
  ```
* 查看全部参数：
  ```bash
  ~/work/env_config/install.sh --help
  ```
