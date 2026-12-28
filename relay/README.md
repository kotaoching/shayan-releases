# Shayan Relay

English | [简体中文](README.zh-CN.md)

**Run coding agents on your computer. Stay in control wherever you work.**

Shayan (/ˈʃɑːjɛn/ SHAH-yen; 沙燕, *shāyàn*) is named after the Beijing swallow kite. Its Chinese name is 纸鸢.

The Relay runs on a server with a public address. Phones reach `shayand` on a Computer through it. `shayand` connects out to the Relay, so the Computer does not open any inbound port.

The Relay only forwards Noise-encrypted traffic and does not serve the page: the Web that phones open has its own domain and its own install ([Web guide](../web/README.md)). The Relay sees metadata, not content: which Computer is online, the addresses of Computers and phones, when and for how long they connect, and how many bytes each channel carries. It has no database. It keeps one small file in its state directory, `hosts.json`: the allowlist of Computers that may connect, each with its `hostId`, public key and the time it joined. Only the Relay writes this file.

It runs in one of three ways. All three run the same program, which carries its own Node, so the server does not need Node:

- **System service**: installed from its package by a script, as `shayan-relay.service`. systemd runs it as a dynamic user and starts it at boot. The package, `shayan-relay-<version>-<platform>.tar.gz`, is published in the releases of [`kotaoching/shayan-releases`](https://github.com/kotaoching/shayan-releases).
- **Docker**: one `docker run` of the public image `ghcr.io/kotaoching/shayan-relay`.
- **Docker Compose**: the same image, from a `compose.yaml`.

## Requirements

- A public address with inbound TCP 80 and 443 open, and a domain whose A record (and AAAA record, if you have IPv6) points to it.
- Debian 12 or 13, or Ubuntu 24.04 LTS or 26.04 LTS, on x86_64, and root or a user who can `sudo`.
- `sudo apt install caddy curl`. Caddy runs as a system service on ports 80 and 443, and `/etc/caddy/Caddyfile` contains the line `import sites/*.caddy` (the same line the Web needs; add it once). The Relay's site is a file of its own beside it. Replace `relay.example.com` with your own domain, here and in every command below:

  ```sh
  sudo mkdir -p /etc/caddy/sites
  printf 'relay.example.com {\n\treverse_proxy 127.0.0.1:8787\n}\n' | sudo tee /etc/caddy/sites/shayan-relay.caddy
  sudo systemctl reload caddy
  ```

  Caddy obtains the certificate itself, forwards WebSockets, keeps the `Host` header and appends the phone's address to `X-Forwarded-For`, which the Relay reads.
- For the system service: systemd.
- For Docker: Docker Engine, on Ubuntu and Debian 12 `sudo apt install docker.io`, on Debian 13 `sudo apt install docker.io docker-cli`. For Docker Compose, also its Compose plugin: on Ubuntu `sudo apt install docker-compose-v2`, on Debian 13 `sudo apt install docker-compose`. Debian 12's own repository has no Compose plugin; use Docker's repository ("Install Docker Engine on Debian" at docs.docker.com).

## Install

Choose one way. They all use port 8787 on `127.0.0.1`, so only one can run at a time.

### System service

```sh
curl -fsSL https://github.com/kotaoching/shayan-releases/raw/HEAD/relay/install.sh | sudo sh -s -- --domain relay.example.com
```

It installs the latest version in `/opt/shayan-relay`. Add `--port <port>` for a port other than 8787, and `--version <version>` for a specific version.

The script downloads that version's package over HTTPS, unpacks it and runs the package's own `install.sh` with `bash`. That installer:

1. Runs one install at a time.
2. Checks that systemd is running this server and that the Relay's container is not running. If it cannot tell, it stops and changes nothing.
3. Puts the version in `/opt/shayan-relay/versions/<version>/`, read-only.
4. On the first install, writes `/etc/shayan-relay/relay.env` from the options.
5. Points `current` at the new version, writes the unit, then runs `daemon-reload`, `restart` and `enable`.
6. Counts the install as done only if `127.0.0.1:<port>/relay/info`, asked with `Host: <domain>`, answers within 30 seconds.

When it finishes, it prints the installed version, the configuration file, that the Relay answered, the command to read the logs, the command to roll back, and whether `https://<domain>/relay/info` can be reached from this server (if not, the install has still succeeded: the installer does not touch Caddy).

### Docker

```sh
sudo docker run -d --name shayan-relay --restart unless-stopped \
  -e DOMAIN=relay.example.com \
  -p 127.0.0.1:8787:8787 \
  -v shayan-relay:/var/lib/shayan-relay \
  --read-only --log-opt max-size=10m \
  ghcr.io/kotaoching/shayan-relay:latest
```

For a specific version, write its number in place of `latest`.

### Docker Compose

Write a `compose.yaml` in a directory of its own, then start it:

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

For a specific version, write its number in place of `latest`.

### Check that it answers

```sh
curl -fsS https://relay.example.com/relay/info
```

It prints the Relay's address and version. If it does not, see "Troubleshooting". Then let a Computer connect: see "Which Computers may connect".

## Upgrade

After the Relay restarts (an upgrade, a server reboot), Computers and phones connect again by themselves. Invitations that were not used yet no longer work: create a new one.

### System service

```sh
sudo shayan-relay update
```

It installs the latest version if it is newer than the installed one. `sudo shayan-relay update --version <version>` installs that version, older ones too. The command hands `update` to the `fetch.sh` of the installed version; if the command itself is broken, run `sudo /opt/shayan-relay/current/fetch.sh`.

### Docker

Get the latest image and remove the container:

```sh
sudo docker pull ghcr.io/kotaoching/shayan-relay:latest
sudo docker stop shayan-relay && sudo docker rm shayan-relay
```

Then run the `docker run` command from "Install" again. The allowlist is in the volume `shayan-relay`, which stays.

### Docker Compose

```sh
cd /srv/shayan-relay && sudo docker compose pull && sudo docker compose up -d
```

With either, `sudo docker image prune` removes the images that were replaced.

## Configuration

### System service

`/etc/shayan-relay/relay.env` holds one `KEY=value` per line. The first install writes it from its options; after that you edit it yourself. After editing, run `sudo <DIR>/current/install.sh` again: it restarts the Relay and checks that it answers. Once the file exists, an option that differs from it has no effect, and the installer says so. If a key is missing, the installer stops and tells you which line to add.

| Key | Meaning |
| --- | --- |
| `DIR` | The install directory, an absolute path: `/opt/shayan-relay` by default. Not under `/home`, which the unit cannot read |
| `DOMAIN` | The Relay's domain. `https://<DOMAIN>` is its origin, and each Computer's signature is bound to it |
| `PORT` | The port it listens on at `127.0.0.1`, which the Caddy site forwards to; 8787 by default |
| `UPDATE_SOURCE` | Where upgrades come from: `https://github.com/kotaoching/shayan-releases/releases/download/relay`, or a local directory with the same layout |

### Docker and Docker Compose

There are two settings: `DOMAIN`, the Relay's domain, and the port on this server, the first 8787 in `127.0.0.1:8787:8787`. With `docker run`, remove the container (`sudo docker rm -f shayan-relay`) and run the command again with the new values. With Compose, edit `compose.yaml` and run `sudo docker compose up -d` in its directory.

### A new port or a new domain

- A new port: change it as above, then change the line in the Caddy site to `reverse_proxy 127.0.0.1:<new port>` and run `sudo systemctl reload caddy`.
- A new domain: change it as above, then change the domain in the Caddy site. The allowlist stays as it is, since it knows Computers by their keys, not by the domain. On each Computer run `shayan relay set https://<new domain>`; no new invitation is needed. Each phone has to pair again, because the pairing invitation names the Relay.

## Roll back

The allowlist does not change between versions, and there is no database to restore.

- System service: the server keeps the version that was replaced, so going back to it needs no download: `sudo /opt/shayan-relay/versions/<previous version>/install.sh`. For an older one, `sudo shayan-relay update --version <version>`. If an install fails (no answer within 30 seconds), the installer exits with status 1 and prints the log command and the rollback command. It leaves the service as it is and does not switch back on its own.
- Docker: as under "Upgrade", with the version's number in place of `latest` in the `docker run` command.
- Docker Compose: write the version's number in place of `latest` in `compose.yaml`, then run `sudo docker compose up -d` in its directory.

## Which Computers may connect

Only the running Relay changes its allowlist. Joining and revoking take effect at once, without a restart. The commands ask the running Relay:

| Task | System service | Docker and Docker Compose |
| --- | --- | --- |
| Create an invitation | `sudo shayan-relay invite` | `sudo docker exec shayan-relay shayan-relay invite` |
| List the Computers | `sudo shayan-relay hosts` | `sudo docker exec shayan-relay shayan-relay hosts` |
| Remove a Computer | `sudo shayan-relay revoke <hostId>` | `sudo docker exec shayan-relay shayan-relay revoke <hostId>` |

Each Computer is independent and may belong to a different person. Computers cannot see each other, and cannot add or remove one another. A `hostId` on the allowlist cannot be taken over by another key. Only the person who runs the Relay can add or remove Computers.

- **Adding a Computer**: create an invitation. It prints the line `shayan relay join --url https://<domain> --code <code>`. An invitation is for one Computer, can be used once, is valid for 5 minutes and is kept only in the Relay's memory. Run the line on that Computer: it sends the Computer's `hostId` and public key to the Relay, then sets the Computer's Relay to `https://<domain>`. If the answer was lost, run it again on the same Computer. For those 5 minutes the line is a single-use secret, so use it only on the Computer that is joining. When `shayan relay` shows `connected`, run `shayan devices pair`.
- **Listing**: one line per Computer, `<hostId> <fingerprint> <joined at|-> <on|off>`. On a Computer, `shayan relay key` prints its `hostId` and fingerprint so you can compare them.
- **Removing a Computer**: it leaves the allowlist and is disconnected at once, and so are its phones' connections through this Relay. From then on it gets `not_allowed`.
- **A Computer whose key changed** (its data directory was recreated): first `revoke` its old entry, then invite it again.

## State directory and backup

The only thing to keep is `hosts.json` in the state directory (mode 0600, written only by the Relay, once the first Computer has joined). Everything else can be installed again; if the allowlist is lost, every Computer has to be invited again.

### System service

The state directory is `/var/lib/shayan-relay/` (with `DynamicUser`, actually `/var/lib/private/shayan-relay/`), which belongs to the dynamic user systemd creates for the service.

```sh
# Back up, into this directory
sudo cat /var/lib/shayan-relay/hosts.json >hosts.json

# Restore, from this directory
sudo install -m 600 -o "$(sudo stat -L -c %u /var/lib/shayan-relay)" -g "$(sudo stat -L -c %g /var/lib/shayan-relay)" hosts.json /var/lib/shayan-relay/
sudo systemctl restart shayan-relay
```

### Docker and Docker Compose

The state directory is the volume `shayan-relay`. It belongs to uid 1000, the image's user.

```sh
# Back up, into this directory
sudo docker exec shayan-relay cat /var/lib/shayan-relay/hosts.json >hosts.json

# Restore, from this directory
sudo docker exec -i shayan-relay sh -c 'umask 077; cat >/var/lib/shayan-relay/hosts.json' <hosts.json
sudo docker restart shayan-relay
```

## How each way runs

- System service: the unit is written to `/etc/systemd/system/shayan-relay.service`. It has `DynamicUser=yes`, `StateDirectory=shayan-relay` (the only place it can write), `ProtectSystem=strict`, `ProtectHome` and other hardening options, and `Restart=always`. Logs: `journalctl -u shayan-relay`.
- Docker and Docker Compose: the image holds the Relay's package and nothing else on top of Debian. The Relay runs in it as uid 1000, and the container can write only to its volume. Its health check asks the Relay whether it answers: `sudo docker ps` shows `healthy`. Logs: `sudo docker logs shayan-relay`. The image is fetched over HTTPS.

The logs contain no frame content, no source addresses, no signatures and no invitation codes.

## Switching between the ways

`docker run` and Compose use the same volume: remove the container (`sudo docker rm -f shayan-relay`) and install the other way. Between the system service and a container, take the allowlist along, so that Computers do not have to join again:

1. Back up `hosts.json`, as above.
2. Uninstall the current way, as below.
3. Install the other way.
4. Restore `hosts.json`, as above.

## Uninstall

### System service

```sh
sudo systemctl disable --now shayan-relay.service
sudo rm -f /etc/systemd/system/shayan-relay.service /usr/local/bin/shayan-relay && sudo systemctl daemon-reload
sudo rm -r /opt/shayan-relay
```

`relay.env` and the allowlist are kept. If you do not need them, delete `/etc/shayan-relay/`, `/var/lib/shayan-relay` and `/var/lib/private/shayan-relay/` too.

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

With either, the allowlist is kept in the volume. If you do not need it, run `sudo docker volume rm shayan-relay`.

### Caddy and the Computers

If you do not install the Relay again, remove `/etc/caddy/sites/shayan-relay.caddy` and run `sudo systemctl reload caddy`. On each Computer, run `shayan relay clear`.

## Troubleshooting

- Logs: `journalctl -u shayan-relay` for the system service, `sudo docker logs shayan-relay` for a container.
- Ask the Relay without Caddy: `curl -H 'Host: <domain>' http://127.0.0.1:<port>/relay/info`. The Relay only answers requests whose `Host` is its own domain.
- HTTPS does not answer: check `/etc/caddy/sites/shayan-relay.caddy`, the import line in the Caddyfile, the domain's A record, ports 80 and 443, and Caddy's certificate (`journalctl -u caddy`).
- On the Computer, run `shayan relay`: `lastError` shows why the last attempt failed. `not_allowed`: the Computer is not on the allowlist, or the key on the allowlist is not its current one; list the Computers ("Which Computers may connect") and invite it again. `protocol`: the Relay and the Computer run versions that cannot talk to each other; upgrade the one that is behind.

## Without the installer

The unpacked package runs as it is, behind a reverse proxy that handles TLS:

```
shayan-relay serve --origin https://<domain> --state-dir <dir> --listen 127.0.0.1:<port> --trust-proxy
```

`--state-dir` is where it keeps the allowlist and `admin.sock` (mode 0700, owned by the user that runs it). A new directory starts with an empty allowlist, so no Computer can connect until one joins with an invitation. The commands are then `shayan-relay invite --state-dir <dir>` and so on, run as that user.
