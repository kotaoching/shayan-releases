# 纸鸢 releases

[English](README.md) | 简体中文

**编程 Agent 在你的电脑上运行。你可以随时跟进，需要时接手。**

纸鸢的英文名是 Shayan（/ˈʃɑːjɛn/，读作 SHAH-yen），取自北京的沙燕风筝。

*Agent 在跑，线在你手里。*

这个仓库存放纸鸢的发布安装包、安装脚本和说明，不包含源代码。

纸鸢让你在自己的电脑上运行编程 Agent（Claude Code、Codex、pi），并在手机或浏览器上使用它们：启动 Agent、查看它在做什么、处理它的授权请求、接管它的终端。

## 组件

纸鸢由三个组件组成，各组件独立打包，版本号也各自独立。

| 组件 | 作用 | 安装包 |
| --- | --- | --- |
| Host | 安装在运行编程 Agent 的电脑上，以运行 Agent 的用户身份安装 | `shayan-host-<版本>-linux-x64.tar.gz` |
| Relay | 运行在有公网地址的服务器上，在手机和电脑之间转发连接 | `shayan-relay-<版本>-linux-x64.tar.gz`，或者镜像 `ghcr.io/kotaoching/shayan-relay` |
| Web | 运行在有公网地址的服务器上，提供在手机或浏览器中打开的界面 | `shayan-web-<版本>-any.tar.gz` |

Relay 和 Web 可以部署在同一台服务器上，也可以分开部署。各组件的说明包括系统要求、配置、升级、回滚、卸载和故障排查：

- [Host 说明](host/README.zh-CN.md)
- [Relay 说明](relay/README.zh-CN.md)：系统服务、`docker run` 或 Docker Compose
- [Web 说明](web/README.zh-CN.md)

## 安装

需要准备：

- 一台（或两台）服务器，运行 Debian 12 或 13，或 Ubuntu 24.04 或 26.04，x86_64，开放 TCP 80 和 443 端口；Relay 和 Web 的域名分别指向各自所在的服务器。
- 一台运行上述系统之一的电脑，以运行 Agent 的用户身份操作，已安装并登录 Claude Code、Codex 或 pi，并且它们在这个 shell 的 `PATH` 中。首次安装会为 Agent 保存这个 `PATH`。

下面的命令使用示例域名。请在运行命令的 shell 中，把 `RELAY_DOMAIN` 和 `WEB_DOMAIN` 设为你自己的域名。

**1. 每台服务器。** 在运行 Relay 或 Web 的每台服务器上安装 Caddy：

```sh
sudo apt install caddy curl
sudo mkdir -p /etc/caddy/sites
```

然后确认 `/etc/caddy/Caddyfile` 的顶层（不在任何站点块内）有且只有一行下面的内容，让 Caddy 加载 `/etc/caddy/sites/` 中的站点：

```
import sites/*.caddy
```

没有这一行时请加上，缺少它两个站点都不会生效。已经有了就不要再加：同一个站点被导入两次，Caddy 会拒绝加载配置。

**2. Relay**，在它的服务器上。先为 Relay 配置 Caddy，再安装：

```sh
RELAY_DOMAIN=relay.example.com
printf '%s {\n\treverse_proxy 127.0.0.1:8787\n}\n' "$RELAY_DOMAIN" | sudo tee /etc/caddy/sites/shayan-relay.caddy
sudo systemctl reload caddy
curl -fsSL https://github.com/kotaoching/shayan-releases/raw/HEAD/relay/install.sh | sudo sh -s -- --domain "$RELAY_DOMAIN"
```

这样装成系统服务。[Relay 说明](relay/README.zh-CN.md)里还有 `docker run` 和 Docker Compose 的命令。

**3. Web**，在它的服务器上，找一个你能写入的目录运行。它是一组静态文件，手动放好：

```sh
WEB_DOMAIN=app.example.com
VERSION=$(curl -fsSL https://github.com/kotaoching/shayan-releases/raw/HEAD/web/latest)
curl -fsSLO https://github.com/kotaoching/shayan-releases/releases/download/web-v$VERSION/shayan-web-$VERSION-any.tar.gz
sudo mkdir -p /srv/shayan-web /etc/caddy/sites
sudo tar -xzf shayan-web-$VERSION-any.tar.gz -C /srv/shayan-web && sudo ln -sfn shayan-web-$VERSION-any /srv/shayan-web/current
sed "s/app\.example\.com/$WEB_DOMAIN/" /srv/shayan-web/current/site.caddy | sudo tee /etc/caddy/sites/shayan-web.caddy
sudo systemctl reload caddy
```

**4. Host**，在电脑上，以那个用户身份操作（只有 `apt` 需要 sudo）：

```sh
sudo apt install curl
curl -fsSL https://github.com/kotaoching/shayan-releases/raw/HEAD/host/install.sh | sh -s --
loginctl enable-linger                         # 通过 ssh 使用，或希望退出登录后 Agent 继续运行时需要
```

如果安装程序提示 `~/.local/bin` 不在 `PATH` 中，请先运行它给出的 `export PATH=...` 命令再继续。然后添加允许 Agent 工作的工作区根目录。这个目录必须已经存在；换成你自己的目录，可以添加多个：

```sh
shayan roots add "$HOME/projects"
```

如果不允许运行 `loginctl enable-linger`，可以请管理员运行 `sudo loginctl enable-linger <用户>`。`shayan doctor` 会逐项检查这台电脑，并说明需要修复什么。

**5. 加入 Relay。** Host 安装好之后，在 Relay 的服务器上生成邀请：

```sh
sudo shayan-relay invite                            # 系统服务
sudo docker exec shayan-relay shayan-relay invite   # 容器
```

它会输出一行带邀请码的命令：`shayan relay join --url https://… --code …`。请在 5 分钟内到电脑上运行这一行，它只能使用一次。

**6. 配对手机。** 电脑上的 `shayan relay` 显示 `connected` 后，在电脑上运行 `shayan devices pair`，它会以二维码显示配对码。在手机上打开 Web 的地址（例如 `https://app.example.com`），添加到主屏幕，然后在其中扫描这个配对码。手机随后会显示一个确认码：在电脑的终端里，`shayan devices pair` 提示的位置输入它。

## 升级

**从 0.7.x 到 0.8.0，要手动升级一次。** 0.8.0 用新的数据库，0.7.x 的升级命令也找不到它。先升级 Relay，再升级 Web，最后是每台电脑，步骤写在各自发行说明的开头：[Relay](https://github.com/kotaoching/shayan-releases/releases/tag/relay-v0.8.0)、[Web](https://github.com/kotaoching/shayan-releases/releases/tag/web-v0.8.0)、[Host](https://github.com/kotaoching/shayan-releases/releases/tag/host-v0.8.0)。

之后在各自的机器上运行：有比已安装版本更新的最新版本时安装它；加上 `--version <版本>` 时安装指定版本，也可以是更旧的版本。

```sh
shayan update                                # 电脑
sudo shayan-relay update                     # Relay（系统服务）
```

Docker 里的 Relay 和 Web 照各自说明里"升级"一节的命令：[Relay](relay/README.zh-CN.md#升级)、[Web](web/README.zh-CN.md#升级)。

## 发行版

- **每个版本一个发行版**，Git 标记为 `<组件>-v<版本>`（例如 `host-v0.8.0`）。其中包括安装包、这个版本的说明，Host 和 Relay 还有 `install.sh`。它的发行说明介绍这个版本的改动，包括需要手动操作的升级步骤。发布以后，文件和标记都不能再改。
- **每个组件的最新版本**写在这个仓库的文件里：`<组件>/latest` 只有一行，内容是版本号；旁边是那个版本的说明和 `install.sh`。

按版本号安装，把 `<组件>`（`host` 或 `relay`）和 `<版本>` 换成实际的值：

```
curl -fsSL https://github.com/kotaoching/shayan-releases/releases/download/<组件>-v<版本>/install.sh | sh -s -- --version <版本>
```

Relay 需要用 `sudo sh`，并加上 `--domain`。每个 `install.sh` 都会经 HTTPS 下载该版本的安装包，然后用你提供的选项运行安装包里的安装程序。Web 则在上面的命令里把 `VERSION` 设成那个版本号。

## 核对安装包

可以不做：下载都有 HTTPS 保护。想另外核对下载到的安装包，运行下面这条，把结果和[发行版](https://github.com/kotaoching/shayan-releases/releases)页面上那个文件旁边的 `sha256` 比较：

```sh
sha256sum shayan-host-0.8.0-linux-x64.tar.gz
```

装有 GitHub 命令行工具的，也可以让它来比较：

```sh
gh release verify-asset host-v0.8.0 shayan-host-0.8.0-linux-x64.tar.gz -R kotaoching/shayan-releases
```
