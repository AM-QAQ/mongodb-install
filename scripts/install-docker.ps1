# 首次安装 MongoDB（Docker Desktop）
& {
  $ErrorActionPreference = 'Stop'
  function New-Password {
    $buf = New-Object byte[] 18
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($buf) } finally { $rng.Dispose() }
    'Aa7!' + [Convert]::ToBase64String($buf)
  }
  $port = if ($env:MONGO_PORT) { $env:MONGO_PORT } else { '27017' }
  $image = if ($env:MONGO_IMAGE) { $env:MONGO_IMAGE } else { 'mongo:9.0' }
  $work = if ($env:MONGO_DOCKER_DIR) { $env:MONGO_DOCKER_DIR } else { Join-Path $HOME 'mongodb-docker' }
  $password = if ($env:MONGO_ROOT_PASSWORD) { $env:MONGO_ROOT_PASSWORD } else { New-Password }
  if ($port -notmatch '^[1-9][0-9]{0,4}\z' -or [int]$port -gt 65535) { throw '端口应为 1 到 65535' }
  if ($image -notmatch '^[a-z0-9._/:@-]+\z') { throw '镜像名无效' }
  if ($password -notmatch '^[a-z0-9_@%+=!.,:/-]+\z') { throw '自定义密码请使用字母、数字或 _@%+=!.,:/-' }
  $extra = if ($env:MONGO_ROOT_USERNAME) { $env:MONGO_ROOT_USERNAME } else { 'admin' }
  if ($extra -notmatch '^[a-z0-9_-]+\z') { throw 'MONGO_ROOT_USERNAME 只能包含字母、数字、下划线和短横线' }

  if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { throw '请先安装 Docker Desktop：https://github.com/AM-QAQ/docker-install' }
  docker compose version *> $null
  if ($LASTEXITCODE) { throw '请先安装 Docker Compose' }
  docker info *> $null
  if ($LASTEXITCODE) { throw '请启动 Docker Desktop，等待启动完成后再试' }
  if (Test-Path -LiteralPath $work) { throw "已有目录 $work，已停止以保留原有配置。" }
  $names = docker ps -a --format '{{.Names}}'
  if ($LASTEXITCODE) { throw '无法检查容器' }
  $volumes = docker volume ls -q
  if ($LASTEXITCODE) { throw '无法检查数据卷' }
  if ($names -contains 'mongodb' -or $volumes -contains 'am-mongodb_data') { throw '已有 MongoDB 容器或数据卷，已停止，未覆盖。' }
  if ([Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners().Port -contains [int]$port) {
    throw "端口 $port 已被占用，请先检查原来的安装。"
  }
  Write-Host "正在下载 $image，首次下载可能需要几分钟..."
  if (-not (docker image ls -q $image)) {
    docker pull $image
    if ($LASTEXITCODE) { throw '镜像下载失败，请检查网络后重试' }
  }

  New-Item -ItemType Directory -Path $work | Out-Null
  Push-Location -LiteralPath $work
  try {
    @("MONGO_PORT=$port", "MONGO_IMAGE=$image", "MONGO_ROOT_PASSWORD=$password", "MONGO_ROOT_USERNAME=$extra") | Set-Content -LiteralPath .env -Encoding ASCII
    @'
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
'@ | Set-Content -LiteralPath docker-compose.yml -Encoding ASCII
    docker compose -p am-mongodb --env-file .env -f docker-compose.yml up -d --no-recreate
    if ($LASTEXITCODE) { throw "启动失败，请检查 $port 端口是否被占用。配置保存在 $work" }
  } finally { Pop-Location }

  Write-Host '正在验证连接...'
  for ($i = 0; $i -lt 60; $i++) {
    $ErrorActionPreference = 'Continue'
    $result = docker exec mongodb sh -c 'mongosh --host 127.0.0.1 --quiet -u $MONGO_INITDB_ROOT_USERNAME -p $MONGO_INITDB_ROOT_PASSWORD --authenticationDatabase admin --eval db.runCommand\(\{ping:1\}\).ok' 2>$null
    $ErrorActionPreference = 'Stop'
    if ($LASTEXITCODE -eq 0 -and "$result".Trim() -eq '1') {
      Write-Host "MongoDB 安装成功！地址 127.0.0.1:$port，用户 $extra"
      Write-Host "密码：$password（请保存，仅供自己使用）"
      Write-Host "配置与密码保存在 $work\.env"
      return
    }
    Start-Sleep -Seconds 2
  }
  throw "连接验证未通过。请运行 docker logs mongodb 查看原因。配置保存在 $work"
}
