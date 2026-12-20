#!/usr/bin/env bash
# MongoDB 首次安装。不会替换系统镜像源或覆盖已有安装。
main() {
  set -euo pipefail
  die() { echo "[MongoDB] $*" >&2; exit 1; }
  existing() { die "已有 MongoDB 程序、配置或数据，已停止。请先检查原来的安装。"; }
  command -v mongod >/dev/null 2>&1 && existing
  for file in /etc/mongod.conf /var/lib/mongodb /var/lib/mongo /data/db /opt/homebrew/var/mongodb /usr/local/var/mongodb /opt/homebrew/etc/mongod.conf /usr/local/etc/mongod.conf; do
    [ ! -e "$file" ] || existing
  done
  if (: > /dev/tcp/127.0.0.1/27017) 2>/dev/null; then
    die "端口 27017 已被占用，请确认是否装过 MongoDB"
  fi

  case "$(uname -s)" in
    Darwin)
      [ "$(id -u)" -ne 0 ] || die "请在 Mac 终端直接运行，不要加 sudo"
      if [ -x /opt/homebrew/bin/brew ]; then eval "$(/opt/homebrew/bin/brew shellenv)"
      elif [ -x /usr/local/bin/brew ]; then eval "$(/usr/local/bin/brew shellenv)"; fi
      if ! command -v brew >/dev/null 2>&1; then
        echo "正在安装 Homebrew，请按提示输入 Mac 登录密码并按回车。"
        installer=$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
        /bin/bash -c "$installer" </dev/tty
        if [ -x /opt/homebrew/bin/brew ]; then eval "$(/opt/homebrew/bin/brew shellenv)"
        else eval "$(/usr/local/bin/brew shellenv)"; fi
      fi
      prefix=$(brew --prefix)
      if ! grep -q 'brew shellenv' "$HOME/.zprofile" 2>/dev/null; then
        printf '\neval "$(%s/bin/brew shellenv)"\n' "$prefix" >> "$HOME/.zprofile"
      fi
      [ ! -d "$prefix/opt/mongodb-community" ] || existing
      brew tap mongodb/brew
      brew install mongodb-community
      brew services start mongodb-community
      ;;
    Linux)
      [ "$(id -u)" -eq 0 ] || die "请按教程使用 sudo bash"
      [ -d /run/systemd/system ] || die "需要 systemd 管理服务，请改用 Docker 安装"
      . /etc/os-release
      case "$ID" in
        ubuntu|debian)
          export DEBIAN_FRONTEND=noninteractive
          series="${MONGO_SERIES:-9.0}"
          [[ "$series" =~ ^[0-9]+\.[0-9]+$ ]] || die "MongoDB 版本格式错误"
          case "$ID:${VERSION_CODENAME:-}" in
            ubuntu:noble|ubuntu:jammy|ubuntu:resolute) component=multiverse ;;
            debian:bookworm|debian:trixie) component=main ;;
            *) die "当前发行版不在支持列表中，请改用 Docker 安装" ;;
          esac
          case "$(dpkg --print-architecture)" in amd64|arm64) ;; *) die "不支持此处理器架构" ;; esac
          key="/usr/share/keyrings/am-mongodb-$series.asc"
          list="/etc/apt/sources.list.d/am-mongodb-$series.list"
          [ ! -e "$key" ] && [ ! -e "$list" ] || existing
          apt-get update
          apt-get install -y ca-certificates gnupg
          key_version=${series%%.*}
          if [ "$key_version" -lt 9 ]; then key_version=$series; fi
          curl -fsSL "https://pgp.mongodb.com/server-$key_version.asc" -o "$key"
          echo "deb [signed-by=$key] https://repo.mongodb.org/apt/$ID $VERSION_CODENAME/mongodb-org/$series $component" > "$list"
          chmod 644 "$key" "$list"
          apt-get update
          apt-get install -y mongodb-org mongodb-mongosh
          unit=mongod
          ;;
        *) die "当前发行版暂不支持，请改用 Docker 安装" ;;
      esac
      systemctl enable --now "$unit"
      ;;
    *) die "请按教程选择对应系统的命令" ;;
  esac

  echo "正在验证连接..."
  for ((i=0; i<30; i++)); do
    if answer=$(mongosh --quiet --eval 'db.runCommand({ping:1}).ok' 2>/dev/null) && [ "$answer" = 1 ]; then
      echo "MongoDB 安装成功！已收到 { ok: 1 }。"
      return 0
    fi
    sleep 2
  done
  die "连接验证未通过。Mac 请运行 brew services list，Linux 请运行 systemctl status ${unit:-mongod}。"
}
main "$@"
