# MongoDB 原生一键安装（Windows）
# 远程执行（以管理员身份打开 PowerShell）: irm https://raw.githubusercontent.com/AM-QAQ/mongodb-install/main/scripts/install.ps1 | iex
# 可选环境变量: $env:MONGO_VERSION（默认自动获取 9.0 最新版）  $env:MONGO_DOWNLOAD_URL  $env:MONGOSH_DOWNLOAD_URL
& {
  $ErrorActionPreference = 'Stop'
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

  function Info($m) { Write-Host "[MongoDB] $m" -ForegroundColor Green }
  function Die($m)  { Write-Host "[MongoDB] 错误: $m" -ForegroundColor Red; throw $m }

  $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
  if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Die '请以管理员身份打开 PowerShell 后再运行本脚本'
  }
  if ((Get-Service -Name 'MongoDB*' -ErrorAction SilentlyContinue) -or
      (Get-Command mongod.exe -ErrorAction SilentlyContinue) -or
      (Test-Path "$env:ProgramFiles\MongoDB\Server") -or (Test-Path 'C:\data\db')) {
    Die '检测到 MongoDB 服务或目录，已停止。请先检查原来的安装。'
  }
  if ([Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners().Port -contains 27017) {
    Die '端口 27017 已被占用，请确认是否装过 MongoDB。'
  }
  $ProgressPreference = 'SilentlyContinue'
  $tempDir = Join-Path $env:TEMP ([guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tempDir | Out-Null

  function Get-File($urls, $out) {
    if ((Test-Path $out) -and ((Get-Item $out).Length -gt 1MB)) { return }
    foreach ($u in $urls) {
      try {
        Info "下载 $u"
        Invoke-WebRequest -Uri $u -OutFile $out -UseBasicParsing
        if ((Get-Item $out).Length -gt 1MB) { return }
      } catch { Write-Host '[MongoDB] 下载失败，尝试下一个地址' -ForegroundColor Yellow }
    }
    Die "下载失败: $out"
  }

  # 确定 MongoDB 版本
  $version = $env:MONGO_VERSION
  if (-not $version) {
    try {
      $page = Invoke-WebRequest -Uri 'https://www.mongodb.com/try/download/community' -UseBasicParsing
      $found = [regex]::Matches($page.Content, 'mongodb-windows-x86_64-(9\.0\.\d+)-signed\.msi') | ForEach-Object { $_.Groups[1].Value } | Sort-Object { [version]$_ } | Select-Object -Last 1
      if ($found) { $version = $found }
    } catch { $version = $null }
    if (-not $version) { $version = '9.0.9' }
  }
  Info "MongoDB 版本: $version"

  # 下载并静默安装 MongoDB（安装为 Windows 服务，不安装 Compass）
  $msi = Join-Path $tempDir "mongodb-windows-x86_64-$version-signed.msi"
  if ($env:MONGO_DOWNLOAD_URL) { $urls = @($env:MONGO_DOWNLOAD_URL) } else {
    $urls = @(
      "https://fastdl.mongodb.org/windows/mongodb-windows-x86_64-$version-signed.msi",
      "https://fastdl.mongodb.org/windows/mongodb-windows-x86_64-9.0.9-signed.msi"
    )
  }
  Get-File $urls $msi
  # 下载并静默安装 mongosh
  $shellVer = $null
  try {
    $rel = Invoke-RestMethod -Uri 'https://api.github.com/repos/mongodb-js/mongosh/releases/latest' -UseBasicParsing
    $shellVer = $rel.tag_name -replace '^v', ''
  } catch { $shellVer = '2.14.4' }
  $shellMsi = Join-Path $tempDir "mongosh-$shellVer-x64.msi"
  if ($env:MONGOSH_DOWNLOAD_URL) { $surls = @($env:MONGOSH_DOWNLOAD_URL) } else {
    $surls = @(
      "https://github.com/mongodb-js/mongosh/releases/download/v$shellVer/mongosh-$shellVer-x64.msi",
      "https://github.com/mongodb-js/mongosh/releases/download/v2.14.4/mongosh-2.14.4-x64.msi"
    )
  }
  Get-File $surls $shellMsi
  Info '静默安装 MongoDB（需要几分钟）'
  $log = Join-Path $tempDir 'mongodb-install.log'
  $p = Start-Process msiexec.exe -ArgumentList @('/i', ('"' + $msi + '"'), '/qn', '/norestart', '/l*v', ('"' + $log + '"'), 'ADDLOCAL=ServerService', 'SHOULD_INSTALL_COMPASS=0') -Wait -PassThru
  if ($p.ExitCode -ne 0 -and $p.ExitCode -ne 3010) { Die "MongoDB 安装失败，退出码 $($p.ExitCode)，日志: $log" }

  Info '静默安装 mongosh'
  $p2 = Start-Process msiexec.exe -ArgumentList @('/i', ('"' + $shellMsi + '"'), '/qn', '/norestart') -Wait -PassThru
  if ($p2.ExitCode -ne 0 -and $p2.ExitCode -ne 3010) { Die "mongosh 安装失败，退出码 $($p2.ExitCode)" }

  # 确保服务启动并设为自动
  $svc = Get-Service -Name 'MongoDB' -ErrorAction SilentlyContinue
  if (-not $svc) { Die '未找到 MongoDB 服务，请查看安装日志' }
  Set-Service -Name 'MongoDB' -StartupType Automatic
  if ($svc.Status -ne 'Running') { Start-Service -Name 'MongoDB' }

  $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User') + ';' + $env:Path
  $shell = (Get-Command mongosh.exe -ErrorAction SilentlyContinue).Source
  foreach ($base in @("$env:ProgramFiles\mongosh", "$env:LOCALAPPDATA\Programs\mongosh", "$env:LOCALAPPDATA\Programs\mongodb-mongosh", "$env:ProgramFiles\MongoDB\mongosh")) {
    if ($shell) { break }
    $shell = (Get-ChildItem $base -Filter mongosh.exe -File -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
  }
  if (-not $shell) { Die '未找到 mongosh。请重新打开终端，按手动安装最后一步验证。' }
  $ok = $false
  for ($i = 0; $i -lt 30; $i++) {
    $ErrorActionPreference = 'Continue'
    $pong = & $shell --quiet --eval 'db.runCommand({ping:1}).ok' 2>$null
    $ErrorActionPreference = 'Stop'
    if ($LASTEXITCODE -eq 0 -and "$pong".Trim() -eq '1') {
      Write-Host 'MongoDB 安装成功！已收到 { ok: 1 }。'
      $ok = $true
      break
    }
    Start-Sleep -Seconds 2
  }
  if (-not $ok) { Die '未能连接 MongoDB，请运行 Get-Service MongoDB 检查服务' }
  if ((Split-Path -Parent $tempDir) -eq $env:TEMP.TrimEnd('\') -and (Split-Path -Leaf $tempDir) -match '^[a-f0-9]{32}$') {
    Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
  }
}
