# mongodb-install

<p align="center"><a href="#一一键安装脚本"><b>一键安装脚本</b></a> &nbsp;|&nbsp; <a href="#二手动安装"><b>手动安装</b></a>（<a href="#windows-安装">Windows</a> &nbsp;|&nbsp; <a href="#macos-安装">macOS</a> &nbsp;|&nbsp; <a href="#linux-安装">Linux</a>）</p>

## 一、一键安装脚本

### 方式 A：Docker 一键安装

Linux / macOS：

```bash
curl -fsSL https://raw.githubusercontent.com/<owner>/mongodb-install/main/scripts/install-docker.sh | bash
```

Windows（PowerShell）：

```powershell
irm https://raw.githubusercontent.com/<owner>/mongodb-install/main/scripts/install-docker.ps1 | iex
```

### 方式 B：原生一键安装

Windows（以**管理员身份**打开 PowerShell）：

```powershell
irm https://raw.githubusercontent.com/<owner>/mongodb-install/main/scripts/install.ps1 | iex
```

macOS：

```bash
curl -fsSL https://raw.githubusercontent.com/<owner>/mongodb-install/main/scripts/install.sh | bash
```

Linux：

```bash
curl -fsSL https://raw.githubusercontent.com/<owner>/mongodb-install/main/scripts/install.sh | sudo bash
```

> 将 `<owner>` 替换为发布后的 GitHub 用户名。

---

## 二、手动安装

### 下载安装包

| 系统 | 安装包 | 下载 |
| --- | --- | --- |
| Windows | MSI 安装程序 x86_64 | [mongodb-windows-x86_64.msi](../../releases/latest/download/mongodb-windows-x86_64.msi) |
| Windows | mongosh 命令行客户端 x64 | [mongosh-windows-x64.msi](../../releases/latest/download/mongosh-windows-x64.msi) |
| macOS | Apple Silicon（M 系列） | [mongodb-macos-apple-silicon.tgz](../../releases/latest/download/mongodb-macos-apple-silicon.tgz) |
| macOS | Intel | [mongodb-macos-intel.tgz](../../releases/latest/download/mongodb-macos-intel.tgz) |
| Linux | Ubuntu 24.04 x86_64 / ARM64 | [前往 Releases](../../releases/latest) |

> 安装包由 GitHub Actions 每周一北京时间 10:00 自动从 MongoDB 官方同步到 [Releases](../../releases/latest)。

---

## Windows 安装

### 第 1 步：运行 MSI 安装程序

双击 `mongodb-windows-x86_64.msi`，点击 **Next**，勾选接受许可协议后再点击 **Next**，在 **Choose Setup Type** 页面点击 **Complete**。

![Windows：MongoDB 安装向导选择 Complete](assets/win-step1-msi.png)

### 第 2 步：安装为 Windows 服务

在 **Service Configuration** 页面保持勾选 **Install MongoD as a Service**，点击 **Next**，之后点击 **Install** 完成安装。

![Windows：将 MongoDB 安装为 Windows 服务](assets/win-step2-service.png)

### 第 3 步：安装 mongosh 并验证

MongoDB 6.0 起不再自带命令行客户端。双击 `mongosh-windows-x64.msi` 完成安装，新开命令提示符运行：

```bat
sc query MongoDB
mongosh
```

进入后执行 `db.version()`，能显示版本号即安装成功。

![Windows：mongosh 连接并验证 MongoDB](assets/win-step3-mongosh.png)

---

## macOS 安装

### 第 1 步：安装 Homebrew 和 MongoDB

若尚未安装 Homebrew，先运行：

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

然后安装 MongoDB：

```bash
brew tap mongodb/brew
brew install mongodb-community
```

![macOS：使用 Homebrew 安装 MongoDB](assets/mac-step1-brew.png)

### 第 2 步：启动并验证

```bash
brew services start mongodb-community
mongosh
```

进入后执行 `db.runCommand({ ping: 1 })`，返回 `{ ok: 1 }` 即安装成功。

![macOS：启动 MongoDB 并用 mongosh 验证](assets/mac-step2-mongosh.png)

---

## Linux 安装

### 第 1 步：添加官方软件源并安装

以 Ubuntu 24.04 为例（22.04 把 `noble` 换成 `jammy`，26.04 换成 `resolute`）：

```bash
sudo apt-get install -y gnupg curl
curl -fsSL https://pgp.mongodb.com/server-9.asc | sudo gpg -o /usr/share/keyrings/mongodb-server-9.gpg --dearmor
echo "deb [ arch=amd64,arm64 signed-by=/usr/share/keyrings/mongodb-server-9.gpg ] https://repo.mongodb.org/apt/ubuntu noble/mongodb-org/9.0 multiverse" | sudo tee /etc/apt/sources.list.d/mongodb-org-9.0.list
sudo apt-get update
sudo apt-get install -y mongodb-org mongodb-mongosh
sudo systemctl enable --now mongod
```

![Linux：添加 MongoDB 官方软件源并安装](assets/linux-step1-install.png)

### 第 2 步：验证安装

```bash
mongosh
```

进入后执行 `db.runCommand({ ping: 1 })`，返回 `{ ok: 1 }` 即安装成功。

![Linux：mongosh 连接并验证 MongoDB](assets/linux-step2-mongosh.png)
