# MongoDB Docker 一键安装（Windows）
# 远程执行: irm https://raw.githubusercontent.com/<owner>/mongodb-install/main/scripts/install-docker.ps1 | iex
# 可选环境变量见下方默认值；如需 Docker 镜像加速，请在 Docker Desktop 设置中配置
& {
  $ErrorActionPreference = 'Stop'
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

  function Info($m) { Write-Host "[MongoDB] $m" -ForegroundColor Green }
  function Die($m)  { Write-Host "[MongoDB] 错误: $m" -ForegroundColor Red; throw $m }

  $port = if ($env:MONGO_PORT) { $env:MONGO_PORT } else { '27017' }
  $user = if ($env:MONGO_ROOT_USERNAME) { $env:MONGO_ROOT_USERNAME } else { 'admin' }
  $rootPwd = if ($env:MONGO_ROOT_PASSWORD) { $env:MONGO_ROOT_PASSWORD } else { 'mongo123456' }
  $image = if ($env:MONGO_IMAGE) { $env:MONGO_IMAGE } else { 'mongo:9.0' }
  $workdir = if ($env:MONGO_DOCKER_DIR) { $env:MONGO_DOCKER_DIR } else { Join-Path $HOME 'mongodb-docker' }

  if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Die '未检测到 docker。请先安装 Docker Desktop：参见 docker-install 仓库（https://github.com/<owner>/docker-install）'
  }
  docker compose version *> $null
  if ($LASTEXITCODE -ne 0) { Die '未检测到 docker compose。请先安装 Docker Desktop：参见 docker-install 仓库（https://github.com/<owner>/docker-install）' }
  docker info *> $null
  if ($LASTEXITCODE -ne 0) { Die 'Docker 未运行。请先启动 Docker Desktop，待其显示运行中后再执行本脚本' }

  Info "创建工作目录: $workdir"
  New-Item -ItemType Directory -Force -Path (Join-Path $workdir 'data') | Out-Null

  @("MONGO_PORT=$port", "MONGO_ROOT_USERNAME=$user", "MONGO_ROOT_PASSWORD=$rootPwd", "MONGO_IMAGE=$image") | Set-Content -Path (Join-Path $workdir '.env') -Encoding ASCII

  @'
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
'@ | Set-Content -Path (Join-Path $workdir 'docker-compose.yml') -Encoding ASCII

  Info "拉取镜像并启动容器"
  Push-Location $workdir
  try {
    docker compose up -d
    if ($LASTEXITCODE -ne 0) { Die 'docker compose up 失败' }
  } finally { Pop-Location }

  Info '等待 MongoDB 启动...'
  $ok = $false
  for ($i = 0; $i -lt 45; $i++) {
    $pong = docker exec mongodb mongosh --quiet -u "$user" -p "$rootPwd" --authenticationDatabase admin --eval 'db.runCommand({ ping: 1 }).ok' 2>$null
    if ("$pong".Trim() -eq '1') { $ok = $true }
    if ($ok) { break }
    Start-Sleep -Seconds 2
  }
  $state = (docker inspect -f '{{.State.Status}}' mongodb 2>$null)
  if ($state -ne 'running') { Die "容器未运行（状态: $state），请查看日志: docker logs mongodb" }
  if (-not $ok) { Info '容器已运行，但服务仍在初始化，稍后再试连接' }

  Write-Host ''
  Write-Host '==================== MongoDB (Docker) 安装完成 ===================='
  Write-Host "  容器状态 : $state"
  Write-Host "  工作目录 : $workdir   （数据保存在 $workdir\data）"
  Write-Host "  地址     : 127.0.0.1:$port"
  Write-Host "  用户     : $user"
  Write-Host "  密码     : $rootPwd"
  Write-Host "  连接串   : mongodb://$($user):$rootPwd@127.0.0.1:$port/?authSource=admin"
  Write-Host ''
  Write-Host '  进入命令行: docker exec -it mongodb mongosh -u admin -p --authenticationDatabase admin'
  Write-Host ''
  Write-Host "  停止 / 启动: cd $workdir; docker compose stop   或   docker compose start"
  Write-Host '=================================================================='
}
