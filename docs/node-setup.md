# Loom Home Node setup

A Home Node is the server that stores account state, synchronizes encrypted
messages, serves attachments and provides the public connection endpoint for
your Loom clients. You operate it yourself; Loom does not assign a hosted domain
or run a managed public service for you.

## Requirements

- Linux on **amd64/x86_64 or arm64/aarch64**, booted with **systemd**.
- Root access or a sudo-capable account.
- Git, curl, OpenSSL, `ss`, `tar`, Docker Engine and Docker Compose v2. The bootstrap installs supported prerequisites when possible.
- A maintained Linux distribution with working vendor repositories.
- For a small initial deployment, start with **2 CPU cores and 4 GB RAM**. More capacity is needed as concurrent users, attachments and calls increase. A 1 GB RAM VPS is a constrained test host; do not enable group-call media on it.
- For public HTTPS, a DNS hostname and inbound reachability on TCP **80 and 443**.

The production installer uses prebuilt Node and MinIO images. The Home Node
does not compile the Loom server, Go tools, Node.js packages or MinIO on the
VPS. GitHub Actions builds and publishes those artifacts.

## Before running the installer

1. Create a DNS **A** record for your hostname that points to the VPS provider's public ingress IPv4.
2. If the hostname has an **AAAA** record, make sure that IPv6 address also reaches this server. Remove a stale AAAA record rather than leaving clients or certificate authorities to reach the wrong host.
3. For public certificate issuance, turn off a CDN/proxy layer for this hostname unless it is explicitly configured to pass the ACME challenge and forward the traffic correctly.
4. Allow inbound TCP **80 and 443** in the VPS provider firewall/security group and any host firewall. The installer opens these ports in active UFW or firewalld rules when applicable, but it cannot change the provider's external firewall.
5. Make the `loom-node` and `loom-minio` packages in GitHub Container Registry public so a fresh server can pull them.

## One-command installation or reconfiguration

Connect to the server over SSH and run:

```bash
curl --proto '=https' --tlsv1.2 -fsSL \
  https://raw.githubusercontent.com/0800x/Loom/main/install.sh \
  -o /tmp/loom-install.sh &&
bash /tmp/loom-install.sh
```

The installer downloads a bootstrap that pins and verifies an immutable source
revision and its archive before privileged setup. Use the official repository
URL above. Do not pipe an unverified branch snapshot directly into a root shell,
disable TLS verification, or remove the source-integrity checks.

The interactive wizard asks for the server hostname or IP and lets you select
the remaining options with **Up/Down** and **Enter**. On a basic terminal, add
`--text` to use line prompts. **Esc** cancels before installation starts.

## Wizard options

| Setting | Choices | Meaning |
| --- | --- | --- |
| Download sources | `official`, `liara`, `arvan` | Choose upstream sources or the supported regional mirrors described below |
| HTTPS mode | `public`, `local` | Public CA certificate, or a locally generated certificate that each client must explicitly trust |
| HTTPS proxy | `auto`, `caddy`, `nginx` | Preserve/detect a proxy, use bundled Caddy, or configure host Nginx with Certbot |
| Registration | `approval`, `open`, `closed` | Review new registrations, allow them automatically, or stop new registrations |
| Federation | `trusted`, `disabled`, `open` | Approved peers, no federation, or any compatible cryptographically verified peer |
| Voice calls | `auto`, `manual`, `off` | Configure local TURN, keep relay configuration operator-managed, or disable calling |
| Video calls | `yes`, `no` | Enable or disable video calling when calls are enabled |
| Group calls | `on`, `off`, `keep` | Install group media, disable it, or retain the existing setting during reconfiguration |

`auto` proxy mode preserves the existing Loom choice on reconfiguration. On a
fresh install it detects host Nginx when available; otherwise it uses bundled
Caddy. Public Caddy and public Nginx both need inbound TCP 80/443 for automatic
certificate issuance. Switching proxies does not bypass a provider firewall
or blocked inbound ports.

Local HTTPS uses Nginx and a locally generated certificate. The installer
prints the SHA256 fingerprint and the path to the public certificate:
`/opt/loom-node/deploy/tls-local/fullchain.pem`. Transfer **only** that public
certificate to the client, compare the fingerprint, and use Loom's
**Import local HTTPS certificate** action. Keep `privkey.pem` on the server.
Local certificates are not a silent fallback after a public certificate error.

## Regional download sources for servers in Iran

For a server whose route to upstream package registries is unreliable, choose
**Liara** or **Arvan** in the wizard, or pass `--downloads liara` or
`--downloads arvan` to the installer. The profiles redirect selected Docker Hub
image references and supported Ubuntu/Debian package-manager operations to
regional mirrors.

| Component | `liara` | `arvan` |
| --- | --- | --- |
| Docker Hub images used by the stack (for example PostgreSQL, Caddy and LiveKit) | `docker-mirror.liara.ir` | `docker.arvancloud.ir` |
| Ubuntu host package downloads | Temporary Liara APT sources (amd64) | Temporary Arvan Ubuntu APT sources (amd64) |
| Debian host package downloads | Temporary Liara APT sources | Temporary Liara Debian APT sources |
| Loom Node and MinIO images | GitHub Container Registry (`ghcr.io`) | GitHub Container Registry (`ghcr.io`) |
| GitHub bootstrap and source archive | GitHub | GitHub |

The mirror profile does **not** change the entire server's network route.
It does not install a VPN, proxy arbitrary HTTPS traffic, tunnel inbound
connections, or make every blocked service reachable. In particular:

- The bootstrap and source archive still come from GitHub.
- Loom Node and MinIO images still come from GHCR; the Docker Hub prefix does
  not rewrite `ghcr.io`.
- The public HTTPS certificate authority must still be reachable in `public`
  mode.
- For distributions other than Ubuntu and Debian, host packages continue to
  use the repositories configured for that distribution.
- Ubuntu ARM64 uses Ubuntu Ports; the built-in APT mirror profile does not
  configure that repository automatically.
- When a mirror profile must install Docker Engine from distribution packages,
  the automated fresh-install route covers Ubuntu and Debian 13+. On an older
  Debian release, provide a working Docker Engine plus Compose v2 first, or
  use the official package route where your network permits it.
- Home Node setup is pull-only. It does not locally compile Go, run npm
  installs or build Alpine-based images. Go/npm/Alpine mirror settings belong
  to separate maintainer build workflows, not a magic fix for a blocked GHCR
  or GitHub connection.

These profiles keep TLS, repository signatures, immutable source verification
and any image digest pins already defined by the deployment enabled. The
installer does not silently fall back to another mirror after a download or
checksum error. If a selected mirror is unavailable, rerun setup and explicitly
choose another source. Mirror availability and terms are controlled by their
operators; verify the provider's current service status before depending on it.

Provider references: [Liara Docker](https://docs.liara.ir/mirrors/docker/),
[Liara Ubuntu](https://docs.liara.ir/mirrors/ubuntu/),
[Liara Debian](https://docs.liara.ir/mirrors/debian/),
[Arvan Docker](https://www.arvancloud.ir/fa/dev/docker),
[Arvan Linux repositories](https://www.arvancloud.ir/fa/dev/linux-repository).

## Public network ports

| Feature | Inbound ports | Notes |
| --- | --- | --- |
| Home page, messaging, discovery and public HTTPS | TCP 80, 443 | Required for public proxy and certificate setup |
| Caddy HTTP/3 | UDP 443 | Optional transport; TCP 443 is still required |
| TURN voice/video relay | TCP and UDP 3478; UDP 49160–49200 | Needed when local TURN is selected |
| Group-call media | TCP 7881; UDP 50000–50100 | Needed only when group calls are enabled |

The database, object-storage ports, Node's internal port 7483 and the group
media control port 7880 are not intended to be exposed publicly. The Node
container binds to `127.0.0.1:7483`; Caddy or host Nginx proxies public HTTPS
to that loopback address.

## After installation

The terminal Node Manager opens after setup. Run `loom` to open it again
(`loom-node` is an alias). Arrow keys select items, **Tab** changes focus,
**Enter** opens an action, **?** displays help, **r** refreshes and **q** exits
the interface. Exiting the interface does not stop the server.

Useful commands:

```bash
loom                 # Open Node Manager
loom setup           # Reopen the verified setup wizard
loom doctor          # Diagnose services and readiness
loom stop            # Stop the Home Node without deleting data
loom start           # Start the existing Home Node
```

Use **Overview** and **Services** to check readiness. Use **Registrations**
to approve new accounts when registration is set to `approval`. Use
**Federation** to inspect fingerprints and approve peers. Use **Calls** to
configure TURN or group-call media, and **Network & TLS** to diagnose public
connectivity and certificate expiry.

To connect a client, open `https://YOUR_DOMAIN` from another network and scan
the QR code or use the connection link. Test sending and receiving messages
between two physical devices. Test calls on different networks; a healthy
container or a passing control-plane check does not prove that the provider
firewall permits media traffic.

## Updating and preserving data

Node Manager checks the configured update channel while it is running.
A check does not install anything automatically. Review **Updates → Install
update** to apply a publisher-approved immutable revision.

Rerunning the verified Home Node installer is also supported. Existing
configuration, `.env` secrets, Node identity and persistent data are preserved
when the install directory is intact. Never delete Docker volumes as a routine
troubleshooting step. Keep backups of the database, attachments, Node identity
and configuration. Do not publish `.env`, database credentials, admin tokens,
TURN secrets, private keys or recovery phrases.

For manual update recovery and prepared transfers, see
[updates and offline transfer](loom-node-update-and-offline.md). A source
bundle is not a complete offline fresh-install bundle; offline deployments
must also stage every required image and package separately.

## Offline standalone node

[Windows x64](https://github.com/0800x/Loom/releases/download/preview-0.8.0-db9df85e503d/Loom-0.8.0-node-windows-x64-setup.exe) · [Linux amd64](https://github.com/0800x/Loom/releases/download/preview-0.8.0-db9df85e503d/Loom-0.8.0-node-linux-amd64-offline.zip) · [Linux arm64](https://github.com/0800x/Loom/releases/download/preview-0.8.0-db9df85e503d/Loom-0.8.0-node-linux-arm64-offline.zip)

Run the Windows installer or extract the Linux ZIP on a recent glibc system and run `bash setup.sh` as a regular user. Keep the process running. This SQLite node works without Docker or online downloads. It does not include LiveKit or upgrade a Docker installation.

Choose your LAN address on first launch. To include a hostname, enter e.g. `192.168.1.20 loom.home.arpa` and point local DNS to that IP. The server generates a one-year certificate. Use a trusted USB drive to transfer only `Loom-public.pem` from Share. Never share `private.pem`. Select **Import local HTTPS certificate** in Loom and compare the entire SHA-256 fingerprint with the server console before accepting. Use the same HTTPS host and port (default 7483).

**Loom Web** · Enable browser access on a trusted Node to show “Try Loom in your browser” on its homepage. Open `/web/` over HTTPS. Browser access and the Donate button are off by default.

- On a fresh LAN Node, extract the offline ZIP and run `bash setup.sh --web-on` as a regular user. Use `--web-off` to disable hosting. In a running session use W for Web or D for donations, then enter ON or OFF. In the Windows setup use Loom Web or Donations. Choices persist in the data directory.
- For an existing Docker Node, back up your installation and use the Linux upgrade archive. Set `LOOM_WEB_ENABLED=true` in the installation's `deploy/.env` and optionally `LOOM_SHOW_PROJECT_SUPPORT=true`. Recreate the loom-node service using the same Compose project and environment. Keep the existing database, keys, media services and volumes. The upgrade ZIP includes the Node image and relies on the existing local database and media services. Set the flags before applying the upgrade to avoid an extra restart.
- Check the homepage and open `/web/` through the same HTTPS origin. A local certificate must be trusted by the browser separately. Verify its fingerprint with the operator over a trusted channel. Never distribute private keys. Only enter recovery details on a Node you trust to serve the client code.
- Disabling hosting hides the link and blocks new page and realtime ticket requests. Revoke devices separately to sign out existing sessions. In Manager 0.8.20 use Services → Web client or Public page. Restart Node applies .env without restarting media services. MLS membership requires a Welcome for each browser device.
