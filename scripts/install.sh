#!/usr/bin/env bash
# MongoDB 原生一键安装（Linux / macOS）
# Linux : curl -fsSL https://raw.githubusercontent.com/<owner>/mongodb-install/main/scripts/install.sh | sudo bash
# macOS : curl -fsSL https://raw.githubusercontent.com/<owner>/mongodb-install/main/scripts/install.sh | bash
# 可选环境变量: MONGO_SERIES（默认 9.0）  USE_MIRROR=0 关闭国内镜像加速（默认开启：Linux 使用清华 TUNA 镜像，macOS Homebrew 使用 TUNA 镜像）
main() {
  set -euo pipefail

  MONGO_SERIES="${MONGO_SERIES:-9.0}"
  USE_MIRROR="${USE_MIRROR:-1}"

  info() { printf '\033[1;32m[MongoDB]\033[0m %s\n' "$*"; }
  die()  { printf '\033[1;31m[MongoDB] 错误:\033[0m %s\n' "$*" >&2; exit 1; }

  install_linux() {
    local sudo_cmd=""
    if [ "$(id -u)" -ne 0 ]; then
      command -v sudo >/dev/null 2>&1 || die "请使用 root 运行，或先安装 sudo"
      sudo_cmd="sudo"
    fi
    # shellcheck disable=SC1091
    . /etc/os-release
    case "${ID:-}" in
      ubuntu|debian) ;;
      *) die "Linux 原生脚本支持 Ubuntu / Debian，当前: ${ID:-unknown}。其他发行版可使用 Docker 一键安装" ;;
    esac

    if [ "$USE_MIRROR" = "1" ]; then
      info "将 Ubuntu/Debian 软件源切换为清华 TUNA 镜像"
      $sudo_cmd sed -i -E 's@(https?://)([a-zA-Z0-9.-]*\.)?(archive|security|ports)\.ubuntu\.com@\1mirrors.tuna.tsinghua.edu.cn@g; s@(https?://)deb\.debian\.org@\1mirrors.tuna.tsinghua.edu.cn@g; s@(https?://)security\.debian\.org@\1mirrors.tuna.tsinghua.edu.cn@g' /etc/apt/sources.list 2>/dev/null || true
      $sudo_cmd find /etc/apt/sources.list.d -maxdepth 1 -type f \( -name '*.list' -o -name '*.sources' \) -exec sed -i -E 's@(https?://)([a-zA-Z0-9.-]*\.)?(archive|security|ports)\.ubuntu\.com@\1mirrors.tuna.tsinghua.edu.cn@g; s@(https?://)deb\.debian\.org@\1mirrors.tuna.tsinghua.edu.cn@g; s@(https?://)security\.debian\.org@\1mirrors.tuna.tsinghua.edu.cn@g' {} + 2>/dev/null || true
    fi

    info "安装 gnupg curl"
    $sudo_cmd apt-get update
    $sudo_cmd env DEBIAN_FRONTEND=noninteractive apt-get install -y gnupg curl

    local major="${MONGO_SERIES%%.*}"
    local codename="${VERSION_CODENAME:-}"
    local distro="ubuntu"
    [ "$ID" = "debian" ] && distro="debian"
    # MongoDB 官方软件源目前提供 noble / jammy / resolute（Ubuntu）
    if [ "$distro" = "ubuntu" ]; then
      case "$codename" in
        noble|jammy|resolute) ;;
        *) info "Ubuntu ${VERSION_ID:-} 不在官方源列表中，改用 noble 源"; codename="noble" ;;
      esac
    fi

    info "添加 MongoDB $MONGO_SERIES 官方软件源"
    curl -fsSL "https://pgp.mongodb.com/server-${major}.asc" | $sudo_cmd gpg --dearmor --yes -o "/usr/share/keyrings/mongodb-server-${major}.gpg"
    echo "deb [ arch=amd64,arm64 signed-by=/usr/share/keyrings/mongodb-server-${major}.gpg ] https://repo.mongodb.org/apt/${distro} ${codename}/mongodb-org/${MONGO_SERIES} multiverse" | $sudo_cmd tee "/etc/apt/sources.list.d/mongodb-org-${MONGO_SERIES}.list" >/dev/null

    info "安装 mongodb-org"
    $sudo_cmd apt-get update
    $sudo_cmd env DEBIAN_FRONTEND=noninteractive apt-get install -y mongodb-org mongodb-mongosh || $sudo_cmd env DEBIAN_FRONTEND=noninteractive apt-get install -y mongodb-org
    $sudo_cmd systemctl enable --now mongod
  }

  install_macos() {
    [ "$(id -u)" -ne 0 ] || die "macOS 请不要用 sudo 运行本脚本"
    if [ "$USE_MIRROR" = "1" ]; then
      export HOMEBREW_API_DOMAIN="https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api"
      export HOMEBREW_BOTTLE_DOMAIN="https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles"
      export HOMEBREW_BREW_GIT_REMOTE="https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git"
      export HOMEBREW_CORE_GIT_REMOTE="https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/homebrew-core.git"
      export HOMEBREW_PIP_INDEX_URL="https://pypi.tuna.tsinghua.edu.cn/simple"
    fi
    export HOMEBREW_NO_AUTO_UPDATE=1
    export NONINTERACTIVE=1

    if ! command -v brew >/dev/null 2>&1; then
      info "安装 Homebrew"
      /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" </dev/null
    fi
    if [ -x /opt/homebrew/bin/brew ]; then eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [ -x /usr/local/bin/brew ]; then eval "$(/usr/local/bin/brew shellenv)"; fi
    command -v brew >/dev/null 2>&1 || die "Homebrew 安装失败"

    info "安装 mongodb-community"
    brew tap mongodb/brew
    brew install mongodb-community
    brew services start mongodb-community || true

    local prefix
    prefix="$(brew --prefix)"
    if ! grep -q 'brew shellenv' "$HOME/.zprofile" 2>/dev/null; then
      printf 'eval "$(%s/bin/brew shellenv)"\n' "$prefix" >> "$HOME/.zprofile"
    fi
  }

  case "$(uname -s)" in
    Linux)  install_linux ;;
    Darwin) install_macos ;;
    *) die "不支持的系统: $(uname -s)（Windows 请使用 scripts/install.ps1）" ;;
  esac

  info "等待 MongoDB 启动..."
  local _
  for _ in $(seq 1 30); do
    if command -v mongosh >/dev/null 2>&1 && grep -q 1 <<< "$(mongosh --quiet --eval 'db.runCommand({ ping: 1 }).ok' 2>/dev/null || true)"; then break; fi
    sleep 2
  done
  mongod --version | head -n 1 || true

  cat <<'EOF'

==================== MongoDB 安装完成 ====================
  地址   : mongodb://127.0.0.1:27017

  进入   : mongosh
  测试   : db.runCommand({ ping: 1 })
==========================================================
EOF
}
main "$@"
