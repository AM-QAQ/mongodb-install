# MongoDB 原生一键安装（Windows）
# 远程执行（以管理员身份打开 PowerShell）: irm https://raw.githubusercontent.com/<owner>/mongodb-install/main/scripts/install.ps1 | iex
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

  # 1. 确定 MongoDB 版本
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

  # 2. 下载并静默安装 MongoDB（安装为 Windows 服务，不安装 Compass）
  $msi = Join-Path $env:TEMP "mongodb-windows-x86_64-$version-signed.msi"
  if ($env:MONGO_DOWNLOAD_URL) { $urls = @($env:MONGO_DOWNLOAD_URL) } else {
    $urls = @(
      "https://fastdl.mongodb.org/windows/mongodb-windows-x86_64-$version-signed.msi",
      "https://fastdl.mongodb.org/windows/mongodb-windows-x86_64-9.0.9-signed.msi"
    )
  }
  Get-File $urls $msi
  Info '静默安装 MongoDB（需要几分钟）'
  $log = Join-Path $env:TEMP 'mongodb-install.log'
  $p = Start-Process msiexec.exe -ArgumentList @('/i', ('"' + $msi + '"'), '/qn', '/norestart', '/l*v', ('"' + $log + '"'), 'ADDLOCAL=ServerService', 'SHOULD_INSTALL_COMPASS=0') -Wait -PassThru
  if ($p.ExitCode -ne 0 -and $p.ExitCode -ne 3010) { Die "MongoDB 安装失败，退出码 $($p.ExitCode)，日志: $log" }

  # 3. 下载并静默安装 mongosh
  $shellVer = $null
  try {
    $rel = Invoke-RestMethod -Uri 'https://api.github.com/repos/mongodb-js/mongosh/releases/latest' -UseBasicParsing
    $shellVer = $rel.tag_name -replace '^v', ''
  } catch { $shellVer = '2.14.4' }
  $shellMsi = Join-Path $env:TEMP "mongosh-$shellVer-x64.msi"
  if ($env:MONGOSH_DOWNLOAD_URL) { $surls = @($env:MONGOSH_DOWNLOAD_URL) } else {
    $surls = @(
      "https://github.com/mongodb-js/mongosh/releases/download/v$shellVer/mongosh-$shellVer-x64.msi",
      "https://github.com/mongodb-js/mongosh/releases/download/v2.14.4/mongosh-2.14.4-x64.msi"
    )
  }
  Get-File $surls $shellMsi
  Info '静默安装 mongosh'
  $p2 = Start-Process msiexec.exe -ArgumentList @('/i', ('"' + $shellMsi + '"'), '/qn', '/norestart') -Wait -PassThru
  if ($p2.ExitCode -ne 0 -and $p2.ExitCode -ne 3010) { Die "mongosh 安装失败，退出码 $($p2.ExitCode)" }

  # 4. 确保服务启动并设为自动
  $svc = Get-Service -Name 'MongoDB' -ErrorAction SilentlyContinue
  if (-not $svc) { Die '未找到 MongoDB 服务，请查看安装日志' }
  Set-Service -Name 'MongoDB' -StartupType Automatic
  if ($svc.Status -ne 'Running') { Start-Service -Name 'MongoDB' }

  # 5. 加入 PATH（mongosh 默认安装目录）
  $mongoshDir = Join-Path $env:ProgramFiles 'mongosh'
  $mongoshExe = Get-ChildItem -Path $mongoshDir -Filter 'mongosh.exe' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($mongoshExe) {
    $dir = $mongoshExe.DirectoryName
    $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    if (($machinePath -split ';') -notcontains $dir) {
      [Environment]::SetEnvironmentVariable('Path', ($machinePath.TrimEnd(';') + ';' + $dir), 'Machine')
    }
    $env:Path = $env:Path + ';' + $dir
  }

  $ok = $false
  if ($mongoshExe) {
    for ($i = 0; $i -lt 30; $i++) {
      $pong = & $mongoshExe.FullName --quiet --eval 'db.runCommand({ ping: 1 }).ok' 2>$null
      if ("$pong".Trim() -eq '1') { $ok = $true; break }
      Start-Sleep -Seconds 2
    }
  }
  if (-not $ok) { Info '服务已安装，但暂未连通，请稍后运行 mongosh 检查' }

  Write-Host ''
  Write-Host '==================== MongoDB 安装完成 ===================='
  Write-Host "  版本     : $version"
  Write-Host '  地址     : mongodb://127.0.0.1:27017'
  Write-Host '  服务     : MongoDB（开机自动启动）'
  Write-Host ''
  Write-Host '  进入     : mongosh   （请新开一个终端）'
  Write-Host '=========================================================='
}
