# dev_config
我的开发配置环境

## git
* 执行`./git/git.sh`初始化GIT配置

## vim
* 执行`./vim/vimrc.sh`初始化VIM配置

## tmux
* 执行`./tmux/tmux.sh`初始化tmux配置

## zsh
* 执行`./zsh/zshrc.sh`初始化zsh配置

## docker
* 构建并启动开发环境容器：
  ```bash
  docker compose up -d --build
  ```
* 进入容器终端（默认 `zsh`，也可直接启动 `tmux`）：
  ```bash
  docker compose exec denley_config zsh
  ```
* 如需挂载宿主机指定代码目录到 `/home/denley/workspace`：
  ```bash
  WORKSPACE_DIR=~/work docker compose up -d
  ```
* 停止并清理容器：
  ```bash
  docker compose down
  ```
