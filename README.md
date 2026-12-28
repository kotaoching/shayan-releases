# shayan releases

English | [简体中文](README.zh-CN.md)

**Run coding agents on your computer. Stay in control wherever you work.**

Shayan (/ˈʃɑːjɛn/ SHAH-yen; 沙燕, *shāyàn*) is named after the Beijing swallow kite. Its Chinese name is 纸鸢.

*The agents run. You hold the line.*

This repository holds the release packages of Shayan, their installers and their guides. The source code is not here.

Shayan lets you run coding agents (Claude Code, Codex, pi) on your own computer and work with them from your phone or a browser: start them, follow what they do, answer their approval requests and take over their terminal.

## Components

Shayan has three components. Each has its own package and its own version numbers.

| Component | What it does | Package |
| --- | --- | --- |
| Host | Runs on the Computer where your coding agents run, as the user who runs them | `shayan-host-<version>-linux-x64.tar.gz` |
| Relay | Runs on a server with a public address and relays the connection between your phone and the Computer | `shayan-relay-<version>-linux-x64.tar.gz`, or the image `ghcr.io/kotaoching/shayan-relay` |
| Web | Runs on a server with a public address and serves the interface you open on your phone or in a browser | `shayan-web-<version>-any.tar.gz` |

The Relay and the Web can run on the same server or on two. Each component's guide covers its requirements, configuration, upgrades, rollback, uninstalling and troubleshooting:

- [Host guide](host/README.md)
- [Relay guide](relay/README.md): as a system service, with `docker run` or with Docker Compose
- [Web guide](web/README.md)

## Install

You need:

- A server (or two) running Debian 12 or 13, or Ubuntu 24.04 or 26.04, on x86_64, with TCP ports 80 and 443 open, and a domain for the Relay and one for the Web, each pointing to the server it runs on.
- A Computer running one of the same systems, used as the user who runs the agents, with Claude Code, Codex or pi installed, logged in and on that shell's `PATH`. The first install saves that `PATH` for the agents.

The commands below use example domains. Set `RELAY_DOMAIN` and `WEB_DOMAIN` to your own in the shell where you run them.

**1. Each server.** On every server that runs the Relay or the Web, install Caddy:

```sh
sudo apt install caddy curl
sudo mkdir -p /etc/caddy/sites
```

Then make sure `/etc/caddy/Caddyfile` contains this line once, at the top level (not inside a site block), so that Caddy loads the sites in `/etc/caddy/sites/`:

```
import sites/*.caddy
```

Add it if it is missing: without it neither site is served. Do not add it a second time: a site imported twice makes Caddy refuse the configuration.

**2. The Relay**, on its server. Configure Caddy for the Relay, then install it:

```sh
RELAY_DOMAIN=relay.example.com
printf '%s {\n\treverse_proxy 127.0.0.1:8787\n}\n' "$RELAY_DOMAIN" | sudo tee /etc/caddy/sites/shayan-relay.caddy
sudo systemctl reload caddy
curl -fsSL https://github.com/kotaoching/shayan-releases/raw/HEAD/relay/install.sh | sudo sh -s -- --domain "$RELAY_DOMAIN"
```

This installs it as a system service. The [Relay guide](relay/README.md) also has the commands for `docker run` and Docker Compose.

**3. The Web**, on its server, in a directory you can write to. It is static files, put in place by hand:

```sh
WEB_DOMAIN=app.example.com
VERSION=$(curl -fsSL https://github.com/kotaoching/shayan-releases/raw/HEAD/web/latest)
curl -fsSLO https://github.com/kotaoching/shayan-releases/releases/download/web-v$VERSION/shayan-web-$VERSION-any.tar.gz
sudo mkdir -p /srv/shayan-web /etc/caddy/sites
sudo tar -xzf shayan-web-$VERSION-any.tar.gz -C /srv/shayan-web && sudo ln -sfn shayan-web-$VERSION-any /srv/shayan-web/current
sed "s/app\.example\.com/$WEB_DOMAIN/" /srv/shayan-web/current/site.caddy | sudo tee /etc/caddy/sites/shayan-web.caddy
sudo systemctl reload caddy
```

**4. The Host**, on the Computer, as that user (only `apt` needs sudo):

```sh
sudo apt install curl
curl -fsSL https://github.com/kotaoching/shayan-releases/raw/HEAD/host/install.sh | sh -s --
loginctl enable-linger                         # needed over ssh, and for agents to keep running after you log out
```

If the installer says that `~/.local/bin` is not on your `PATH`, run the `export PATH=...` line it prints before going on. Then add a root folder the agents may work in. It must be a folder that already exists; use your own, and add more if you like:

```sh
shayan roots add "$HOME/projects"
```

If `loginctl enable-linger` is not allowed, an administrator can run `sudo loginctl enable-linger <user>`. `shayan doctor` checks the Computer item by item and says what to fix.

**5. Join the Relay.** When the Host is installed, create an invitation on the Relay's server:

```sh
sudo shayan-relay invite                            # the system service
sudo docker exec shayan-relay shayan-relay invite   # a container
```

It prints a line `shayan relay join --url https://… --code …` with an invitation code. Run that line on the Computer within 5 minutes; it works once.

**6. Pair the phone.** When `shayan relay` on the Computer shows `connected`, run `shayan devices pair` there. It shows a pairing code as a QR code. On the phone, open the Web's address (for example `https://app.example.com`), add it to the Home Screen, and in it scan the pairing code. The phone then shows a confirmation code: type it into the Computer's terminal, where `shayan devices pair` asks for it.

## Update

**From 0.7.x to 0.8.0, once, by hand.** 0.8.0 starts with a new database, and the update commands of 0.7.x do not find it. Upgrade the Relay first, then the Web, then each Computer, by the upgrade note at the top of each version's release notes: [Relay](https://github.com/kotaoching/shayan-releases/releases/tag/relay-v0.8.0), [Web](https://github.com/kotaoching/shayan-releases/releases/tag/web-v0.8.0), [Host](https://github.com/kotaoching/shayan-releases/releases/tag/host-v0.8.0).

After that, on each machine, this installs the latest version if it is newer than the installed one. With `--version <version>`, it installs that version, older ones too.

```sh
shayan update                                # the Computer
sudo shayan-relay update                     # the Relay, as a system service
```

The Relay in Docker and the Web are updated by the commands under "Upgrade" in their guides: [Relay](relay/README.md#upgrade), [Web](web/README.md#upgrade).

## Releases

- **One release per version**, tagged `<component>-v<version>` (for example `host-v0.8.0`). It contains the package, the version's guides and, for the Host and the Relay, its `install.sh`. Its release notes describe the changes, including any manual upgrade steps. Once it is out, its files and its tag cannot be changed.
- **The latest version of each component** is in this repository's files: `<component>/latest` is a single line with its version number, and beside it are that version's guides and `install.sh`.

To install a version by its number, replace `<component>` (`host` or `relay`) and `<version>`:

```
curl -fsSL https://github.com/kotaoching/shayan-releases/releases/download/<component>-v<version>/install.sh | sh -s -- --version <version>
```

For the Relay, use `sudo sh` and add `--domain`. Each `install.sh` downloads the version's package over HTTPS and runs the installer inside it with the options you gave. For the Web, set `VERSION` to the number in the commands above.

## Check a package

Optional. Every download is protected by HTTPS. To check a package you downloaded as well, compare what this prints with the `sha256` beside the file on the version's page in the [releases](https://github.com/kotaoching/shayan-releases/releases):

```sh
sha256sum shayan-host-0.8.0-linux-x64.tar.gz
```

With GitHub's command line, this compares them for you:

```sh
gh release verify-asset host-v0.8.0 shayan-host-0.8.0-linux-x64.tar.gz -R kotaoching/shayan-releases
```
