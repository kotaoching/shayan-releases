# 纸鸢 Relay

[English](README.md) | 简体中文

**编程 Agent 在你的电脑上运行。你可以随时跟进，需要时接手。**

纸鸢的英文名是 Shayan（/ˈʃɑːjɛn/，读作 SHAH-yen），取自北京的沙燕风筝。

Relay 装在一台有公网地址的服务器上，手机通过它连接电脑上的 `shayand`。`shayand` 主动连接 Relay，所以电脑不需要开放任何入站端口。

Relay 只转发经 Noise 加密的流量，不提供网页：手机打开的 Web 有自己的域名和安装方式（[Web 说明](../web/README.zh-CN.md)）。Relay 能看到的是元数据，看不到内容：哪台电脑在线、电脑和手机的地址、什么时候连接、连接多久、每条通道传输了多少字节。它没有数据库，只在状态目录中保存一个小文件 `hosts.json`：允许接入的电脑列表，每台电脑记录 `hostId`、公钥和加入时间。这个文件只由 Relay 自己写入。

Relay 有三种运行方式，选一种即可。三种方式运行的是同一个程序，它自带 Node，服务器上不需要另装 Node：

- **系统服务**：由脚本用安装包安装为 `shayan-relay.service`。systemd 以动态用户运行它，开机自动启动。安装包 `shayan-relay-<版本>-<平台>.tar.gz` 发布在 [`kotaoching/shayan-releases`](https://github.com/kotaoching/shayan-releases) 的发行版中。
- **Docker**：用一条 `docker run` 运行公开镜像 `ghcr.io/kotaoching/shayan-relay`。
- **Docker Compose**：使用同一个镜像，由 `compose.yaml` 描述。

## 系统要求

- 一个公网地址，开放入站 TCP 80 和 443 端口；一个域名，A 记录（有 IPv6 时再加 AAAA 记录）指向这个地址。
- Debian 12 或 13，或 Ubuntu 24.04 LTS 或 26.04 LTS，x86_64；root 或可以使用 `sudo` 的用户。
- `sudo apt install caddy curl`。Caddy 作为系统服务监听 80 和 443 端口，`/etc/caddy/Caddyfile` 中要有一行 `import sites/*.caddy`（Web 也需要这一行，只加一次）。Relay 的站点是另外一个文件。这里和下面所有命令中的 `relay.example.com` 都要换成你自己的域名：

  ```sh
  sudo mkdir -p /etc/caddy/sites
  printf 'relay.example.com {\n\treverse_proxy 127.0.0.1:8787\n}\n' | sudo tee /etc/caddy/sites/shayan-relay.caddy
  sudo systemctl reload caddy
  ```

  Caddy 会自动申请证书、转发 WebSocket、保留 `Host` 请求头，并把手机的地址追加到 `X-Forwarded-For` 末尾，Relay 会读取它。
- 系统服务方式需要 systemd。
- Docker 方式需要 Docker Engine：Ubuntu 和 Debian 12 用 `sudo apt install docker.io`，Debian 13 用 `sudo apt install docker.io docker-cli`。Docker Compose 方式还需要 Compose 插件：Ubuntu 用 `sudo apt install docker-compose-v2`，Debian 13 用 `sudo apt install docker-compose`。Debian 12 的官方源中没有 Compose 插件，请使用 Docker 官方源（见 docs.docker.com 上的 "Install Docker Engine on Debian"）。

## 安装

选择一种方式。它们都使用 `127.0.0.1` 上的 8787 端口，所以同一时间只能运行一种。

### 系统服务

```sh
curl -fsSL https://github.com/kotaoching/shayan-releases/raw/HEAD/relay/install.sh | sudo sh -s -- --domain relay.example.com
```

它会把最新版本安装到 `/opt/shayan-relay`。端口不用 8787 时加上 `--port <端口>`；安装指定版本时加上 `--version <版本>`。

这个脚本会通过 HTTPS 下载该版本的安装包，解压后用 `bash` 运行安装包里的 `install.sh`。安装程序会依次：

1. 确保同一时间只有一个安装在进行。
2. 确认这台服务器由 systemd 启动，并且 Relay 的容器没有在运行。无法确认时停止，不做任何改动。
3. 把这个版本放到 `/opt/shayan-relay/versions/<版本>/`，设为只读。
4. 首次安装时，根据选项写入 `/etc/shayan-relay/relay.env`。
5. 把 `current` 指向新版本，写入 unit，然后执行 `daemon-reload`、`restart` 和 `enable`。
6. 以 `Host: <域名>` 请求 `127.0.0.1:<端口>/relay/info`，30 秒内有响应才算安装成功。

安装完成后会输出：安装的版本、配置文件、Relay 已响应、查看日志的命令和回滚的命令，以及从这台服务器能否访问 `https://<域名>/relay/info`（无法访问不算安装失败，因为安装程序不会改动 Caddy）。

### Docker

```sh
sudo docker run -d --name shayan-relay --restart unless-stopped \
  -e DOMAIN=relay.example.com \
  -p 127.0.0.1:8787:8787 \
  -v shayan-relay:/var/lib/shayan-relay \
  --read-only --log-opt max-size=10m \
  ghcr.io/kotaoching/shayan-relay:latest
```

安装指定版本时，把 `latest` 换成版本号。

### Docker Compose

在单独的目录中写一份 `compose.yaml`，然后启动：

```sh
sudo mkdir -p /srv/shayan-relay
sudo tee /srv/shayan-relay/compose.yaml >/dev/null <<'EOF'
services:
  relay:
    image: ghcr.io/kotaoching/shayan-relay:latest
    container_name: shayan-relay
    restart: unless-stopped
    environment:
      DOMAIN: relay.example.com
    ports:
      - "127.0.0.1:8787:8787"
    volumes:
      - shayan-relay:/var/lib/shayan-relay
    read_only: true
    logging:
      options:
        max-size: 10m
volumes:
  shayan-relay:
    name: shayan-relay
EOF
cd /srv/shayan-relay && sudo docker compose up -d
```

安装指定版本时，把 `latest` 换成版本号。

### 确认它能响应

```sh
curl -fsS https://relay.example.com/relay/info
```

它会输出 Relay 的地址和版本。没有输出时见"故障排查"。接下来让电脑接入，见"允许哪些电脑接入"。

## 升级

Relay 重启后（升级、服务器重启），电脑和手机会自动重新连接。尚未使用的邀请会失效，需要重新生成。

### 系统服务

```sh
sudo shayan-relay update
```

最新版本比已安装的新时才会安装。`sudo shayan-relay update --version <版本>` 安装指定版本，也可以是更旧的版本。这个命令会把 `update` 交给已安装版本中的 `fetch.sh` 执行；如果命令本身坏了，可以运行 `sudo /opt/shayan-relay/current/fetch.sh`。

### Docker

获取最新的镜像，并删除容器：

```sh
sudo docker pull ghcr.io/kotaoching/shayan-relay:latest
sudo docker stop shayan-relay && sudo docker rm shayan-relay
```

然后再运行一次"安装"中的 `docker run` 命令。允许列表在 `shayan-relay` 这个卷中，不会丢失。

### Docker Compose

```sh
cd /srv/shayan-relay && sudo docker compose pull && sudo docker compose up -d
```

这两种方式都可以用 `sudo docker image prune` 删除被替换的镜像。

## 配置

### 系统服务

配置文件是 `/etc/shayan-relay/relay.env`，每行一个 `KEY=值`。首次安装根据选项生成，之后由你自己修改。修改后再运行一次 `sudo <DIR>/current/install.sh`：它会重启 Relay，并确认它能响应。配置文件存在后，与它不一致的命令行选项不会生效，安装程序会给出提示。缺少某个键时，安装程序会停止，并说明需要添加哪一行。

| 键 | 含义 |
| --- | --- |
| `DIR` | 安装目录，绝对路径：默认为 `/opt/shayan-relay`。不要放在 `/home` 下，unit 读不到那里 |
| `DOMAIN` | Relay 的域名。`https://<DOMAIN>` 是它的源，每台电脑的签名都与它绑定 |
| `PORT` | 它在 `127.0.0.1` 上监听的端口，Caddy 站点反向代理到这里；默认为 8787 |
| `UPDATE_SOURCE` | 升级时获取版本的位置：`https://github.com/kotaoching/shayan-releases/releases/download/relay`，或本机上布局相同的目录 |

### Docker 和 Docker Compose

只有两项设置：`DOMAIN` 是 Relay 的域名；服务器上的端口是 `127.0.0.1:8787:8787` 中的第一个 8787。使用 `docker run` 时，删除容器（`sudo docker rm -f shayan-relay`），再用新的值运行一次那条命令。使用 Compose 时，修改 `compose.yaml`，再在它所在的目录中运行 `sudo docker compose up -d`。

### 更换端口或域名

- 更换端口：按上面的方法修改，再把 Caddy 站点中的那一行改为 `reverse_proxy 127.0.0.1:<新端口>`，执行 `sudo systemctl reload caddy`。
- 更换域名：按上面的方法修改，再把 Caddy 站点中的域名换成新的。允许列表保持不变，因为它按电脑的密钥识别，而不是按域名。在每台电脑上运行 `shayan relay set https://<新域名>`，不需要新的邀请。每部手机都要重新配对，因为配对邀请中写明了 Relay 的地址。

## 回滚

允许列表不随版本变化，也没有数据库需要恢复。

- 系统服务：服务器上会保留被替换的上一个版本，回到它不需要重新下载：`sudo /opt/shayan-relay/versions/<上一个版本>/install.sh`。更早的版本用 `sudo shayan-relay update --version <版本>`。安装失败（30 秒内没有响应）时，安装程序以状态 1 退出，并输出查看日志的命令和回滚的命令。它不会改动当前的服务，也不会自动切回旧版本。
- Docker：步骤与"升级"相同，只是把 `docker run` 命令中的 `latest` 换成那个版本号。
- Docker Compose：把 `compose.yaml` 中的 `latest` 换成那个版本号，再在它所在的目录中运行 `sudo docker compose up -d`。

## 允许哪些电脑接入

允许列表只能由正在运行的 Relay 修改，加入和移除都会立即生效，不需要重启。这些命令都是向正在运行的 Relay 发出请求：

| 操作 | 系统服务 | Docker 和 Docker Compose |
| --- | --- | --- |
| 生成邀请 | `sudo shayan-relay invite` | `sudo docker exec shayan-relay shayan-relay invite` |
| 列出电脑 | `sudo shayan-relay hosts` | `sudo docker exec shayan-relay shayan-relay hosts` |
| 移除电脑 | `sudo shayan-relay revoke <hostId>` | `sudo docker exec shayan-relay shayan-relay revoke <hostId>` |

每台电脑都是独立的，可以属于不同的人：它们互相看不到，也不能添加或移除彼此。允许列表中已有的 `hostId` 不会被另一把密钥顶替。只有管理 Relay 的人可以添加或移除电脑。

- **添加电脑**：生成一个邀请，它会输出一行 `shayan relay join --url https://<域名> --code <邀请码>`。一个邀请只用于一台电脑，只能使用一次，5 分钟内有效，只保存在 Relay 的内存中。在那台电脑上运行这一行：它会把这台电脑的 `hostId` 和公钥发送给 Relay，然后把这台电脑的 Relay 设为 `https://<域名>`。如果没有收到响应，在同一台电脑上再运行一次即可。这一行在 5 分钟内是一次性凭据，只在要加入的那台电脑上使用。`shayan relay` 显示 `connected` 后，运行 `shayan devices pair`。
- **列出电脑**：每台一行，格式为 `<hostId> <指纹> <加入时间|-> <on|off>`。在电脑上运行 `shayan relay key` 可以查看它的 `hostId` 和指纹，用来对照。
- **移除电脑**：它会立即从允许列表中删除并断开连接，它的手机经这台 Relay 的连接也会断开，之后它会收到 `not_allowed`。
- **电脑的密钥变了**（数据目录重建过）：先 `revoke` 列表中它原来的记录，再重新邀请。

## 状态目录与备份

需要保留的只有状态目录中的 `hosts.json`（权限 0600，只由 Relay 写入，第一台电脑加入后才有）。其他内容都可以重新安装；允许列表丢失后，每台电脑都要重新邀请。

### 系统服务

状态目录是 `/var/lib/shayan-relay/`（使用 `DynamicUser` 时实际位置为 `/var/lib/private/shayan-relay/`），属于 systemd 为这个服务创建的动态用户。

```sh
# 备份到当前目录
sudo cat /var/lib/shayan-relay/hosts.json >hosts.json

# 从当前目录恢复
sudo install -m 600 -o "$(sudo stat -L -c %u /var/lib/shayan-relay)" -g "$(sudo stat -L -c %g /var/lib/shayan-relay)" hosts.json /var/lib/shayan-relay/
sudo systemctl restart shayan-relay
```

### Docker 和 Docker Compose

状态目录是 `shayan-relay` 这个卷，属于 uid 1000，也就是镜像中的用户。

```sh
# 备份到当前目录
sudo docker exec shayan-relay cat /var/lib/shayan-relay/hosts.json >hosts.json

# 从当前目录恢复
sudo docker exec -i shayan-relay sh -c 'umask 077; cat >/var/lib/shayan-relay/hosts.json' <hosts.json
sudo docker restart shayan-relay
```

## 每种方式怎样运行

- 系统服务：unit 写入 `/etc/systemd/system/shayan-relay.service`，其中包括 `DynamicUser=yes`、`StateDirectory=shayan-relay`（它唯一可写的位置）、`ProtectSystem=strict`、`ProtectHome` 等加固选项，以及 `Restart=always`。日志：`journalctl -u shayan-relay`。
- Docker 和 Docker Compose：镜像在 Debian 之上只有 Relay 的安装包。Relay 在其中以 uid 1000 运行，容器只能写入它的卷。健康检查会询问 Relay 是否响应，正常时 `sudo docker ps` 显示 `healthy`。日志：`sudo docker logs shayan-relay`。镜像经 HTTPS 下载。

日志中不包含帧的内容和来源地址，也不包含签名和邀请码。

## 切换运行方式

`docker run` 和 Compose 使用同一个卷：删除容器（`sudo docker rm -f shayan-relay`），再用另一种方式安装即可。在系统服务和容器之间切换时，要带上允许列表，这样电脑不需要重新加入：

1. 按上面的方法备份 `hosts.json`。
2. 按下面的方法卸载当前的方式。
3. 用另一种方式安装。
4. 按上面的方法恢复 `hosts.json`。

## 卸载

### 系统服务

```sh
sudo systemctl disable --now shayan-relay.service
sudo rm -f /etc/systemd/system/shayan-relay.service /usr/local/bin/shayan-relay && sudo systemctl daemon-reload
sudo rm -r /opt/shayan-relay
```

`relay.env` 和允许列表会保留。如果不再需要，也可以删除 `/etc/shayan-relay/`、`/var/lib/shayan-relay` 和 `/var/lib/private/shayan-relay/`。

### Docker

```sh
sudo docker rm -f shayan-relay
sudo docker image rm ghcr.io/kotaoching/shayan-relay:latest
```

### Docker Compose

```sh
cd /srv/shayan-relay && sudo docker compose down --rmi all
cd / && sudo rm -r /srv/shayan-relay
```

这两种方式都会把允许列表保留在卷中。如果不再需要，运行 `sudo docker volume rm shayan-relay`。

### Caddy 和电脑

如果不再安装 Relay，删除 `/etc/caddy/sites/shayan-relay.caddy`，再执行 `sudo systemctl reload caddy`。在每台电脑上运行 `shayan relay clear`。

## 故障排查

- 日志：系统服务用 `journalctl -u shayan-relay`，容器用 `sudo docker logs shayan-relay`。
- 绕过 Caddy 直接访问 Relay：`curl -H 'Host: <域名>' http://127.0.0.1:<端口>/relay/info`。Relay 只响应 `Host` 为自己域名的请求。
- HTTPS 无法访问：检查 `/etc/caddy/sites/shayan-relay.caddy`、Caddyfile 中的 import 行、域名的 A 记录、80 和 443 端口，以及 Caddy 的证书（`journalctl -u caddy`）。
- 在电脑上运行 `shayan relay`：`lastError` 显示最近一次失败的原因。`not_allowed`：这台电脑不在允许列表中，或者列表中的公钥不是它当前的公钥；列出电脑检查（见"允许哪些电脑接入"），然后重新邀请。`protocol`：Relay 和这台电脑的版本无法互通，先升级版本较旧的一方。

## 不使用安装程序

解压后的安装包可以直接运行，前面放一个处理 TLS 的反向代理：

```
shayan-relay serve --origin https://<域名> --state-dir <目录> --listen 127.0.0.1:<端口> --trust-proxy
```

`--state-dir` 是它保存允许列表和 `admin.sock` 的目录（权限 0700，属于运行它的用户）。新的目录中允许列表为空，在有电脑凭邀请加入之前，任何电脑都无法接入。此时的命令是 `shayan-relay invite --state-dir <目录>` 等，以运行它的用户执行。
