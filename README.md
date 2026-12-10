# env_config
我的开发配置环境

## docker
* 构建并启动开发环境容器（新机器若尚未创建 `~/.ssh`，请先执行 `mkdir -p ~/.ssh && chmod 700 ~/.ssh`）：
  ```bash
  docker compose up -d --build
  ```
* 进入容器终端（默认 `zsh`，也可直接启动 `tmux`）：
  ```bash
  docker compose exec env_config zsh
  ```
* 如需挂载宿主机指定代码目录到 `/home/denley/work`：
  ```bash
  WORKSPACE_DIR=~/work docker compose up -d
  ```
* 停止并清理容器：
  ```bash
  docker compose down
  ```
