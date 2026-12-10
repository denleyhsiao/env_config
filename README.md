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
* 默认将宿主机 `~/work` 挂载到容器 `/home/denley/work`；如需挂载其他目录：
  ```bash
  WORKSPACE_DIR=/path/to/your/work docker compose up -d
  ```
* 停止并清理容器：
  ```bash
  docker compose down
  ```

### 国内 / 阿里云部署
* 指定国内基础镜像与 Alpine APK 源构建（若服务器镜像加速器触发 BuildKit 校验报错，可加 `DOCKER_BUILDKIT=0`）：
  ```bash
  BASE_IMAGE=alpine:3.22 ALPINE_MIRROR=mirrors.aliyun.com docker compose up -d --build
  ```
* 推荐在本机构建 `linux/amd64` 镜像后通过阿里云 ACR（或 `docker save` / `docker load`）直接运行，避免服务器直连 GitHub 超时：
  ```bash
  # 本机构建并推送到阿里云 ACR
  docker buildx build --platform linux/amd64 -f docker/Dockerfile -t <ACR域名>/<命名空间>/env_config:alpine --push .

  # 服务器拉取并启动，无需重新构建
  IMAGE_NAME=<ACR域名>/<命名空间>/env_config:alpine docker compose up -d
  ```
