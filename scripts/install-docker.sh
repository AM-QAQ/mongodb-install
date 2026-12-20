#!/usr/bin/env bash
# 首次安装。可选环境变量：MONGO_PORT、MONGO_IMAGE、MONGO_DOCKER_DIR、MONGO_ROOT_PASSWORD、MONGO_ROOT_USERNAME
main() {
  set -euo pipefail
  umask 077
  die() { echo "[MongoDB] $*" >&2; exit 1; }
  port="${MONGO_PORT:-27017}"
  image="${MONGO_IMAGE:-mongo:9.0}"
  work="${MONGO_DOCKER_DIR:-$HOME/mongodb-docker}"
  password="${MONGO_ROOT_PASSWORD:-}"
  [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] && [ "$port" -le 65535 ] || die "端口应为 1 到 65535"
  [[ "$image" =~ ^[a-zA-Z0-9._/:@-]+$ ]] || die "镜像名无效"
  extra="${MONGO_ROOT_USERNAME:-admin}"
  [[ "$extra" =~ ^[a-zA-Z0-9_-]+$ ]] || die "MONGO_ROOT_USERNAME 只能包含字母、数字、下划线和短横线"
  if [ -z "$password" ]; then
    password="Aa7!$(od -An -N18 -tx1 /dev/urandom | tr -d ' \n')"
    [ "${#password}" -eq 40 ] || die "无法生成密码"
  fi
  [[ "$password" =~ ^[A-Za-z0-9_@%+=!.,:/-]+$ ]] || die "自定义密码请使用字母、数字或 _@%+=!.,:/-"

  docker compose version >/dev/null 2>&1 || die "请先安装 Docker 和 Compose：https://github.com/AM-QAQ/docker-install"
  docker info >/dev/null 2>&1 || die "请启动 Docker Desktop，Linux 请确认当前用户有 Docker 权限"
  [ ! -e "$work" ] || die "已有目录 $work，已停止以保留原有配置。"
  names=$(docker ps -a --format '{{.Names}}')
  volumes=$(docker volume ls -q)
  if grep -Fxq mongodb <<<"$names" || grep -Fxq am-mongodb_data <<<"$volumes"; then
    die "已有 MongoDB 容器或数据卷，已停止，未覆盖。"
  fi
  if (: >/dev/tcp/127.0.0.1/$port) 2>/dev/null; then
    die "端口 $port 已被占用，请先检查原来的安装。"
  fi
  echo "正在下载 $image，首次下载可能需要几分钟..."
  docker image inspect "$image" >/dev/null 2>&1 || docker pull "$image" || die "镜像下载失败，请检查网络后重试"
  mkdir -p "$(dirname "$work")"
  mkdir "$work"
  cd "$work"
  cat > .env <<EOF
MONGO_PORT=$port
MONGO_IMAGE=$image
MONGO_ROOT_PASSWORD=$password
MONGO_ROOT_USERNAME=$extra
EOF
  cat > docker-compose.yml <<'YAML'
name: am-mongodb
services:
  mongodb:
    image: ${MONGO_IMAGE:?}
    container_name: mongodb
    restart: unless-stopped
    ports:
      - "127.0.0.1:${MONGO_PORT:?}:27017"
    volumes:
      - data:/data/db
    environment:
      MONGO_INITDB_ROOT_USERNAME: ${MONGO_ROOT_USERNAME:?}
      MONGO_INITDB_ROOT_PASSWORD: ${MONGO_ROOT_PASSWORD:?}
volumes:
  data:
YAML
  docker compose -p am-mongodb --env-file .env -f docker-compose.yml up -d --no-recreate ||
    die "启动失败，请检查 $port 端口是否被占用。配置保存在 $work"
  echo "正在验证连接..."
  for ((i=0; i<60; i++)); do
    if result=$(docker exec mongodb sh -c 'mongosh --host 127.0.0.1 --quiet -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --eval "db.runCommand({ping:1}).ok"' 2>/dev/null) && [ "$result" = "1" ]; then
      echo "MongoDB 安装成功！地址 127.0.0.1:$port，用户 $extra"
      echo "密码：$password（请保存，仅供自己使用）"
      echo "配置与密码保存在 $work/.env"
      return 0
    fi
    sleep 2
  done
  die "连接验证未通过。请运行 docker logs mongodb 查看原因。配置保存在 $work"
}
main "$@"
