# MongoDB 安装教程

**只选一种方式。** 第一次安装，选下方的系统，复制命令一键安装。想手动操作就展开图文步骤。已经装好 Docker 的用户也可以选 [Docker 安装](#docker-安装)。

[Windows](#windows) · [macOS](#macos) · [Linux](#linux) · [安装遇到问题](#安装遇到问题)

适合个人电脑首次安装。已装过的用户请先按图文步骤末尾的方法验证。配图仅供参考。

## Windows

适用于 Intel / AMD 64 位电脑。

按 `Win + S`，搜索 `PowerShell`，选择 **以管理员身份运行 → 是**。复制下面的命令，粘贴到窗口并按回车。

```powershell
irm https://raw.githubusercontent.com/AM-QAQ/mongodb-install/main/scripts/install.ps1 | iex
```

看到 **「MongoDB 安装成功」** 就完成了。

<details>
<summary>想手动安装？展开 Windows 图文步骤</summary>

### 1. 安装数据库

两个安装包都需要，按顺序安装（Intel / AMD 64 位）。

先下载 [① MongoDB 数据库](../../releases/latest/download/mongodb-windows-x86_64.msi)。双击运行，点击 **Next**，勾选接受许可后点 **Next → Complete**。

![Windows：MongoDB 安装向导选择 Complete](assets/win-step1-msi.png)

保持勾选 **Install MongoD as a Service**，点击 **Next**。可取消勾选 **Install MongoDB Compass**，点击 **Install → Finish**。

![Windows：将 MongoDB 安装为 Windows 服务](assets/win-step2-service.png)

### 2. 安装命令行工具并验证

再下载 [② mongosh 命令行工具](../../releases/latest/download/mongosh-windows-x64.msi)。双击，依次点 **Next → Install → Finish**。

按 `Win + R`，输入 `cmd` 并回车。输入 `mongosh` 并回车，出现 `test>` 后运行下面这行。

```javascript
db.version()
```

能显示 **MongoDB 版本号** 就成功了。

![Windows：mongosh 连接并验证 MongoDB](assets/win-step3-mongosh.png)

</details>

## macOS

按 `Command + 空格`，输入「终端」并回车。首次运行会按需安装 Homebrew。如需密码，输入电脑登录密码并回车，输入时屏幕不会显示字符。

```bash
curl -fsSL https://raw.githubusercontent.com/AM-QAQ/mongodb-install/main/scripts/install.sh | bash
```

看到 **「MongoDB 安装成功」** 就完成了。

<details>
<summary>想手动安装？展开 macOS 图文步骤</summary>

先在终端运行 `brew --version`。如果显示版本号，直接继续。如果提示 `command not found`，展开下面的步骤。

<details>
<summary>安装 Homebrew</summary>

复制到终端，按提示输入 Mac 登录密码并按回车。输入密码时屏幕不会显示字符。

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

安装结束后，按终端中 **Next steps** 的提示复制并执行包含 `brew shellenv` 的命令，再运行 `brew --version`。

</details>

在终端逐行运行。

```bash
brew tap mongodb/brew
brew install mongodb-community
```

![macOS：使用 Homebrew 安装 MongoDB](assets/mac-step1-brew.png)

启动并打开命令行。

```bash
brew services start mongodb-community
mongosh
```

看到 `test>` 后输入下面这行并回车。

```javascript
db.runCommand({ ping: 1 })
```

看到 **`{ ok: 1 }`** 就成功了。

![macOS：启动 MongoDB 并用 mongosh 验证](assets/mac-step2-mongosh.png)

</details>

## Linux

适用于使用 systemd 的 Ubuntu 22.04 / 24.04 / 26.04 或 Debian 12 / 13。打开终端（Ubuntu 可按 `Ctrl + Alt + T`）。如需密码，输入电脑登录密码并回车，输入时屏幕不会显示字符。

```bash
curl -fsSL https://raw.githubusercontent.com/AM-QAQ/mongodb-install/main/scripts/install.sh | sudo bash
```

看到 **「MongoDB 安装成功」** 就完成了。

<details>
<summary>想手动安装？展开 Linux 图文步骤</summary>

以下命令仅适用于 **Ubuntu 24.04**。其他支持的版本请使用上方脚本，它会自动选择对应的软件源。

```bash
sudo apt-get update
sudo apt-get install -y gnupg curl
curl -fsSL https://pgp.mongodb.com/server-9.asc | sudo gpg -o /usr/share/keyrings/mongodb-server-9.gpg --dearmor
echo "deb [arch=amd64,arm64 signed-by=/usr/share/keyrings/mongodb-server-9.gpg] https://repo.mongodb.org/apt/ubuntu noble/mongodb-org/9.0 multiverse" | sudo tee /etc/apt/sources.list.d/mongodb-org-9.0.list
sudo apt-get update
sudo apt-get install -y mongodb-org mongodb-mongosh
sudo systemctl enable --now mongod
```

![Linux：添加 MongoDB 官方软件源并安装](assets/linux-step1-install.png)

在终端运行 `mongosh`。

看到 `test>` 后输入下面这行并回车。

```javascript
db.runCommand({ ping: 1 })
```

看到 **`{ ok: 1 }`** 就成功了。

![Linux：mongosh 连接并验证 MongoDB](assets/linux-step2-mongosh.png)

</details>

## Docker 安装

只适用于已安装并启动 [Docker](https://github.com/AM-QAQ/docker-install) 的电脑。**如果前面已安装成功，请跳过。**

**Windows**　按 `Win + S` 搜索并打开 PowerShell。

```powershell
irm https://raw.githubusercontent.com/AM-QAQ/mongodb-install/main/scripts/install-docker.ps1 | iex
```

**macOS / Linux**　打开终端。

```bash
curl -fsSL https://raw.githubusercontent.com/AM-QAQ/mongodb-install/main/scripts/install-docker.sh | bash
```

看到 **「MongoDB 安装成功」** 后请保存密码。端口默认只对本机开放。

## 安装遇到问题

<details>
<summary>点击查看解决方法</summary>

**找不到 mongosh**　Windows 请确认第二个安装包也装好了，关闭所有终端再打开。

**提示 ECONNREFUSED**　Windows 按 `Win + R`，输入 `services.msc`，找到 **MongoDB** 并点击 **启动**，再验证。

**提示目录已存在或端口被占用**　先检查是否已经安装。不要删除已有文件夹，也不要同时使用两种安装方式。

**脚本下载失败**　可展开对应系统的手动步骤。Linux 提示没有 `curl` 时，Ubuntu / Debian 可先运行 `sudo apt update && sudo apt install -y curl`。

</details>
