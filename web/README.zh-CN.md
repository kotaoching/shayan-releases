# 纸鸢 Web

[English](README.md) | 简体中文

**编程 Agent 在你的电脑上运行。你可以随时跟进，需要时接手。**

纸鸢的英文名是 Shayan（/ˈʃɑːjɛn/，读作 SHAH-yen），取自北京的沙燕风筝。

Web 提供纸鸢的浏览器界面：一组静态文件，由服务器上的 Caddy 在 Web 自己的域名下提供；网页通过 Relay 连接电脑上的 `shayand`。Web 和 Relay 分开安装（[Relay 说明](../relay/README.zh-CN.md)），可以在同一台服务器上，也可以在不同的服务器上。Web 使用自己的安装包运行：`shayan-web-<版本>-any.tar.gz`，发布在 [`kotaoching/shayan-releases`](https://github.com/kotaoching/shayan-releases) 的发行版中。

## 系统要求

- 一个域名，A 记录（有 IPv6 时再加 AAAA 记录）指向这台服务器；开放入站 TCP 80 和 443 端口。
- Debian 12 或 13，或 Ubuntu 24.04 LTS 或 26.04 LTS；root 或可以使用 `sudo` 的用户。
- `sudo apt install caddy curl`。Caddy 作为系统服务运行，配置文件是 `/etc/caddy/Caddyfile`。
- `/etc/caddy/Caddyfile` 的最外层有下面这一行，只写一次（即使还没有任何站点文件也不会出错）：

  ```
  import sites/*.caddy
  ```

## 安装

把 `WEB_DOMAIN` 换成你自己的域名，在一个可以写入的目录（比如主目录）里运行：

```sh
WEB_DOMAIN=app.example.com
VERSION=$(curl -fsSL https://github.com/kotaoching/shayan-releases/raw/HEAD/web/latest)
curl -fsSLO https://github.com/kotaoching/shayan-releases/releases/download/web-v$VERSION/shayan-web-$VERSION-any.tar.gz
sudo mkdir -p /srv/shayan-web /etc/caddy/sites
sudo tar -xzf shayan-web-$VERSION-any.tar.gz -C /srv/shayan-web && sudo ln -sfn shayan-web-$VERSION-any /srv/shayan-web/current
sed "s/app\.example\.com/$WEB_DOMAIN/" /srv/shayan-web/current/site.caddy | sudo tee /etc/caddy/sites/shayan-web.caddy
sudo systemctl reload caddy
```

文件现在在 `/srv/shayan-web/shayan-web-<版本>-any` 里，`current` 指向它，Caddy 在 `https://<你的域名>` 提供页面，证书由它自动申请。下载的安装包可以删掉。

要安装指定的版本，把 `VERSION` 直接写成版本号，比如 `VERSION=0.8.0`。

### 验证安装包

可选。下载由 HTTPS 保护，已发布版本的文件也不能再更换。如果还想核对下载到的文件，在下载之后、解压之前运行：

```sh
sha256sum shayan-web-$VERSION-any.tar.gz
```

结果应该和[发行版](https://github.com/kotaoching/shayan-releases/releases)中这个版本的页面上、文件旁边显示的 `sha256` 一致。不一致就不要解压。使用 GitHub 命令行工具时，`gh release verify-asset web-v$VERSION shayan-web-$VERSION-any.tar.gz -R kotaoching/shayan-releases` 会替你比较。

## 升级

```sh
VERSION=$(curl -fsSL https://github.com/kotaoching/shayan-releases/raw/HEAD/web/latest)
curl -fsSLO https://github.com/kotaoching/shayan-releases/releases/download/web-v$VERSION/shayan-web-$VERSION-any.tar.gz
sudo tar -xzf shayan-web-$VERSION-any.tar.gz -C /srv/shayan-web && sudo ln -sfn shayan-web-$VERSION-any /srv/shayan-web/current
```

下一个请求拿到的就是新版本。不需要重新加载 Caddy，所以同一台 Caddy 后面的 Relay 不会断开连接。已经打开的页面继续使用已加载的内容，页面上会显示"纸鸢新版本已就绪。"，点击"重新加载"即可切换。

站点文件保持不变。如果某个版本改了它，更新说明里会写明：这时再运行一次"安装"里的最后两条命令。

## 配置

全部配置就是 `/etc/caddy/sites/shayan-web.caddy` 这一个文件。修改后运行 `sudo systemctl reload caddy`。重新加载会断开同一台 Caddy 后面 Relay 的连接，它们会自动恢复。

- 更换域名：修改站点第一行的域名。手机上保存的数据都属于原来的地址，所以每部手机都要打开新地址、重新添加到主屏幕并重新配对。
- 更换目录：移动 `/srv/shayan-web`，再修改 `root` 那一行的路径。

## 回滚

装过的版本都留在 `/srv/shayan-web` 里，直到你删掉它们。回到其中一个版本：

```sh
ls /srv/shayan-web
sudo ln -sfn shayan-web-<版本>-any /srv/shayan-web/current
```

删除 `current` 没有指向的版本：`sudo rm -r /srv/shayan-web/shayan-web-<版本>-any`。每个版本都会一直保留在发行版中。

## 卸载

```sh
sudo rm /etc/caddy/sites/shayan-web.caddy && sudo systemctl reload caddy
sudo rm -r /srv/shayan-web
```

## 故障排查

- 日志：`journalctl -u caddy`。查看 Caddy 是否在运行：`systemctl status caddy`。
- `systemctl reload caddy` 失败：日志会写明 Caddy 不接受哪一行。它会继续使用原来的配置。
- HTTPS 无法访问：先检查 `/etc/caddy/Caddyfile` 里有没有 `import sites/*.caddy` 这一行，再检查域名的 A 记录、80 和 443 端口，以及 Caddy 的证书（见日志）。
- 手机提示 `protocol`：Web 和 Relay 使用的 Relay 协议版本不同，把两者都升级到最新版本。

## 在手机上

打开 `https://<Web 域名>`，添加到主屏幕，然后在其中扫描电脑上 `shayan devices pair` 显示的配对码。
