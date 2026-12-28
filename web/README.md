# Shayan Web

English | [简体中文](README.zh-CN.md)

**Run coding agents on your computer. Stay in control wherever you work.**

Shayan (/ˈʃɑːjɛn/ SHAH-yen; 沙燕, *shāyàn*) is named after the Beijing swallow kite. Its Chinese name is 纸鸢.

Shayan Web is the browser interface for Shayan. It is a set of static files that Caddy on a server serves under the Web's own domain; the page reaches `shayand` on the Computer through a Relay. The Web and the Relay are installed separately ([Relay guide](../relay/README.md)) and can be on the same server or on different ones. The Web runs from its own package, `shayan-web-<version>-any.tar.gz`, published in the releases of [`kotaoching/shayan-releases`](https://github.com/kotaoching/shayan-releases).

## Requirements

- A domain whose A record (and AAAA record, if you have IPv6) points to this server, with inbound TCP 80 and 443 open.
- Debian 12 or 13, or Ubuntu 24.04 LTS or 26.04 LTS, and root or a user who can `sudo`.
- `sudo apt install caddy curl`. Caddy runs as a system service, configured by `/etc/caddy/Caddyfile`.
- `/etc/caddy/Caddyfile` contains this line once, at the top level (it does no harm while there are no site files yet):

  ```
  import sites/*.caddy
  ```

## Install

Set `WEB_DOMAIN` to your own domain, and run these in a directory you can write to, such as your home:

```sh
WEB_DOMAIN=app.example.com
VERSION=$(curl -fsSL https://github.com/kotaoching/shayan-releases/raw/HEAD/web/latest)
curl -fsSLO https://github.com/kotaoching/shayan-releases/releases/download/web-v$VERSION/shayan-web-$VERSION-any.tar.gz
sudo mkdir -p /srv/shayan-web /etc/caddy/sites
sudo tar -xzf shayan-web-$VERSION-any.tar.gz -C /srv/shayan-web && sudo ln -sfn shayan-web-$VERSION-any /srv/shayan-web/current
sed "s/app\.example\.com/$WEB_DOMAIN/" /srv/shayan-web/current/site.caddy | sudo tee /etc/caddy/sites/shayan-web.caddy
sudo systemctl reload caddy
```

The files are now in `/srv/shayan-web/shayan-web-<version>-any`, `current` points to them, and Caddy serves `https://<your domain>`, with a certificate it gets by itself. The downloaded package can be deleted.

To install a particular version, set `VERSION` to its number instead, for example `VERSION=0.8.0`.

### Verify the package

Optional. The download is protected by HTTPS, and the files of a published version cannot be changed. To check what arrived as well, run this after the download, before unpacking:

```sh
sha256sum shayan-web-$VERSION-any.tar.gz
```

It is the `sha256` shown beside the file on the version's page in the [releases](https://github.com/kotaoching/shayan-releases/releases). If it is not, do not unpack the package. With GitHub's command line, `gh release verify-asset web-v$VERSION shayan-web-$VERSION-any.tar.gz -R kotaoching/shayan-releases` compares them for you.

## Upgrade

```sh
VERSION=$(curl -fsSL https://github.com/kotaoching/shayan-releases/raw/HEAD/web/latest)
curl -fsSLO https://github.com/kotaoching/shayan-releases/releases/download/web-v$VERSION/shayan-web-$VERSION-any.tar.gz
sudo tar -xzf shayan-web-$VERSION-any.tar.gz -C /srv/shayan-web && sudo ln -sfn shayan-web-$VERSION-any /srv/shayan-web/current
```

The next request gets the new version. Caddy is not reloaded, so a Relay behind the same Caddy keeps its connections. Pages that are already open keep working with what they loaded; they show "A new version of Shayan is ready.", and tapping "Reload" switches to it.

The site file stays as it is. When a version changes it, its release notes say so: then run the last two commands under "Install" again too.

## Configuration

`/etc/caddy/sites/shayan-web.caddy` is all of it. After editing it, run `sudo systemctl reload caddy`. A reload closes the connections of a Relay behind the same Caddy; they come back by themselves.

- Changing the domain: change it on the site's first line. Everything a phone has stored belongs to the old address, so on each phone open the new address, add it to the Home Screen again and pair again.
- Changing the directory: move `/srv/shayan-web` and change the path in the `root` line.

## Roll back

Versions stay in `/srv/shayan-web` until you delete them. To go back to one:

```sh
ls /srv/shayan-web
sudo ln -sfn shayan-web-<version>-any /srv/shayan-web/current
```

To delete one that `current` does not point to: `sudo rm -r /srv/shayan-web/shayan-web-<version>-any`. Every version stays available in the releases.

## Uninstall

```sh
sudo rm /etc/caddy/sites/shayan-web.caddy && sudo systemctl reload caddy
sudo rm -r /srv/shayan-web
```

## Troubleshooting

- Logs: `journalctl -u caddy`. Whether Caddy is running: `systemctl status caddy`.
- `systemctl reload caddy` fails: the logs say which line Caddy does not accept. It keeps serving with the configuration it had.
- HTTPS does not answer: check that `/etc/caddy/Caddyfile` has the line `import sites/*.caddy`, then the domain's A record, ports 80 and 443, and Caddy's certificate (in its logs).
- The phone reports `protocol`: the Web and the Relay use different versions of the Relay protocol; upgrade both to the latest.

## On the phone

Open `https://<web domain>`, add it to the Home Screen, and in it scan the pairing code that `shayan devices pair` shows on the Computer.
