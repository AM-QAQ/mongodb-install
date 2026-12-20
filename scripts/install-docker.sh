#!/usr/bin/env bash
# MongoDB Docker 一键安装（Linux / macOS）
# 远程执行: curl -fsSL https://raw.githubusercontent.com/<owner>/mongodb-install/main/scripts/install-docker.sh | bash
# 可选环境变量: MONGO_PORT MONGO_ROOT_USERNAME MONGO_ROOT_PASSWORD MONGO_IMAGE MONGO_DOCKER_DIR DOCKER_MIRROR
main() {
  set -euo pipefail

  MONGO_PORT="${MONGO_PORT:-27017}"
  MONGO_ROOT_USERNAME="${MONGO_ROOT_USERNAME:-admin}"
  MONGO_ROOT_PASSWORD="${MONGO_ROOT_PASSWORD:-mongo123456}"
  IMAGE="${MONGO_IMAGE:-mongo:9.0}"
  WORKDIR="${MONGO_DOCKER_DIR:-$HOME/mongodb-docker}"

  info() { printf '\033[1;32m[MongoDB]\033[0m %s\n' "$*"; }
  die()  { printf '\033[1;31m[MongoDB] 错误:\033[0m %s\n' "$*" >&2; exit 1; }

  command -v docker >/dev/null 2>&1 || die "未检测到 docker。请先安装 Docker：参见 docker-install 仓库（https://github.com/<owner>/docker-install）"
  docker compose version >/dev/null 2>&1 || die "未检测到 docker compose。请先安装 Docker Compose：参见 docker-install 仓库（https://github.com/<owner>/docker-install）"
  docker info >/dev/null 2>&1 || die "Docker 未运行或当前用户无权限。请先启动 Docker（macOS 请打开 Docker Desktop），Linux 可执行: sudo usermod -aG docker $USER 后重新登录"

  # 可选：配置 Docker 国内镜像加速，例如 DOCKER_MIRROR=https://docker.m.daocloud.io
  if [ -n "${DOCKER_MIRROR:-}" ] && [ "$(uname -s)" = "Linux" ] && command -v sudo >/dev/null 2>&1; then
    info "配置 Docker 镜像加速: $DOCKER_MIRROR"
    sudo mkdir -p /etc/docker
    printf '{\n  "registry-mirrors": ["%s"]\n}\n' "$DOCKER_MIRROR" | sudo tee /etc/docker/daemon.json >/dev/null
    sudo systemctl restart docker 2>/dev/null || true
  fi

  info "创建工作目录: $WORKDIR"
  mkdir -p "$WORKDIR/data"
  {
    echo "MONGO_PORT=$MONGO_PORT"
    echo "MONGO_ROOT_USERNAME=$MONGO_ROOT_USERNAME"
    echo "MONGO_ROOT_PASSWORD=$MONGO_ROOT_PASSWORD"
    echo "MONGO_IMAGE=$IMAGE"
  } > "$WORKDIR/.env"
  cat > "$WORKDIR/docker-compose.yml" <<'EOF'
services:
  mongo:
    image: ${MONGO_IMAGE:-mongo:9.0}
    container_name: mongodb
    restart: unless-stopped
    ports:
      - "${MONGO_PORT:-27017}:27017"
    environment:
      MONGO_INITDB_ROOT_USERNAME: ${MONGO_ROOT_USERNAME:-admin}
      MONGO_INITDB_ROOT_PASSWORD: ${MONGO_ROOT_PASSWORD:-mongo123456}
    volumes:
      - ./data:/data/db
EOF

  info "拉取镜像并启动容器: $IMAGE"
  ( cd "$WORKDIR" && docker compose up -d )

  info "等待 MongoDB 启动..."
  ok=0
  for _ in $(seq 1 45); do
    if grep -q 1 <<< "$(docker exec mongodb mongosh --quiet -u "$MONGO_ROOT_USERNAME" -p "$MONGO_ROOT_PASSWORD" --authenticationDatabase admin --eval 'db.runCommand({ ping: 1 }).ok' 2>/dev/null || true)"; then ok=1; break; fi
    sleep 2
  done
  state="$(docker inspect -f '{{.State.Status}}' mongodb 2>/dev/null || echo unknown)"
  [ "$state" = "running" ] || die "容器未运行（状态: $state），请查看日志: docker logs mongodb"
  [ "$ok" = "1" ] || info "容器已运行，但服务仍在初始化，稍后再试连接"

  cat <<EOF

==================== MongoDB (Docker) 安装完成 ====================
  容器状态 : $state
  工作目录 : $WORKDIR   （数据保存在 $WORKDIR/data）
  地址     : 127.0.0.1:$MONGO_PORT
  用户     : $MONGO_ROOT_USERNAME
  密码     : $MONGO_ROOT_PASSWORD
  连接串   : mongodb://$MONGO_ROOT_USERNAME:$MONGO_ROOT_PASSWORD@127.0.0.1:$MONGO_PORT/?authSource=admin

  进入命令行: docker exec -it mongodb mongosh -u $MONGO_ROOT_USERNAME -p --authenticationDatabase admin

  停止 / 启动: cd "$WORKDIR" && docker compose stop | docker compose start
==================================================================
EOF
}
main "$@"
