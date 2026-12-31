# Linux Node updates

Loom 0.8.4 bundles Manager 0.8.21. [راهنمای فارسی](node-upgrade.fa.md) Node 0.10.26 includes local HTTPS support for standalone installations. After upgrading, check **Calls → Set up group calls** in the Manager. [LiveKit setup](../docs/group-calls.md) is separate.

The older CLI has no update command. The publisher channel selects dedicated Node releases. It deliberately ignores client preview tags. An existing preview image also used to prevent the next ZIP upgrade from finding the image line in Compose.

## One-command upgrade

For a healthy Docker Node in the default path, back up data and configuration, close Manager and expect a brief restart.

**Keep the Node running.** Back up configuration and data first. If stopped, run `loom start` and confirm health with `sudo loom doctor`. For a busy lock, inspect `sudo lslocks | grep loom`. Wait for the updater to exit. Never remove the lock or start a concurrent install.

The rollback path prints before download. Older scripts download silently. Check the size of `upgrade.zip` in that directory. The command below shows progress and times out stalled transfers. Retry after the previous process exits.

```bash
sudo bash -c 'set -e; f=$(mktemp); curl -fsSL --connect-timeout 20 --max-time 90 --retry 3 --proto "=https" --proto-redir "=https" https://raw.githubusercontent.com/0800x/Loom/d1c1b0804e5b8dd4255324668fdf76f05d1c5ff5/easy.sh -o "$f"; echo "17442e3d9de286cd6e51883bc58244ef21ee6f3bd78a983e90310681bf7ba95f  $f" | sha256sum -c -; bash "$f" upgrade; rm -f "$f"'
```

## Download progress on the development branch

The updated Linux preview helper reports bytes and throughput. With a known
size, it also estimates the remaining download time. The Manager reserves the
last part of its progress bar for checksum verification, extraction, preflight
and service health. Interrupted downloads restart up to twice. A digest
mismatch stops installation. Update both the helper and Manager to see this
in the dashboard. The published 0.8.4 package predates this change.

## One-time setup for an existing Linux installation

Use this only on a healthy production Node in /opt/loom-node with Docker Compose v2 and the original local images. Close Manager and make a verified backup of data and configuration first. Schedule brief downtime. Keep the original images for rollback.

1. Choose the **Linux Node upgrade ZIP** from the [release](https://github.com/0800x/Loom/releases). For x86_64 use amd64. For aarch64 use arm64. Verify the archive with the matching SHA256SUMS from the trusted release before extracting it into a new root-only directory. Check the version and revision before proceeding.
2. In that directory, run the following as root.

```sh
bash node-candidate.sh --check
bash node-candidate.sh --install
```

This updates the Manager and Node service image. It leaves .env, data volumes, MinIO, storage initialization and the production channel record alone. Check readiness and message delivery.

3. To follow future **beta** packages, enable preview tracking once from the same directory. This requires Python 3 and the existing publisher policy. Manual approval policies are preserved.

```sh
bash node-candidate.sh --enable-preview-updates
loom update --check
```

From then on, run `loom update` to install a newer preview. The CLI uses the fixed GitHub repository, checks the architecture, version, GitHub asset digest and tag-specific checksum, then runs the archive checks and service health checks. It requires access to api.github.com, raw.githubusercontent.com, github.com and GitHub release downloads. It does not update on a timer.

## Rollback and production channel

Keep the matching ZIP and run `bash node-candidate.sh --rollback` as root from its verified extraction directory. This restores the previous Compose file, Manager and any saved CLI state. It does not restore database contents.

A production installation with the new CLI and Manager and no preview opt-in uses the protected Node channel for `loom update --check` and `loom update`. The dashboard checks the selected channel. The preview installer runs only through the CLI. Do not remove the approval ledger or replace the policy to work around an update error.

## Optional daily updates on Linux

After installing this CLI on a systemd host with publisher policy, run **sudo loom auto-update on**. This schedules **loom update** daily between 04:00 and 04:30 server time. Missed runs can start after boot. An upgrade can restart Node. Preview tracking remains a separate choice.

Check with **loom auto-update status**. Use **sudo loom auto-update off** to stop future runs without interrupting an installation in progress. Inspect results with **sudo journalctl -u loom-auto-update.service**.

**Loom Web** · Enable browser access on a trusted Node to show “Try Loom in your browser” on its homepage. Open `/web/` over HTTPS. Browser access and the Donate button are off by default.

- On a fresh LAN Node, extract the offline ZIP and run `bash setup.sh --web-on` as a regular user. Use `--web-off` to disable hosting. In a running session use W for Web or D for donations, then enter ON or OFF. In the Windows setup use Loom Web or Donations. Choices persist in the data directory.
- For an existing Docker Node, back up your installation and use the Linux upgrade archive. Set `LOOM_WEB_ENABLED=true` in the installation's `deploy/.env` and optionally `LOOM_SHOW_PROJECT_SUPPORT=true`. Recreate the loom-node service using the same Compose project and environment. Keep the existing database, keys, media services and volumes. The upgrade ZIP includes the Node image and relies on the existing local database and media services. Set the flags before applying the upgrade to avoid an extra restart.
- Check the homepage and open `/web/` through the same HTTPS origin. A local certificate must be trusted by the browser separately. Verify its fingerprint with the operator over a trusted channel. Never distribute private keys. Only enter recovery details on a Node you trust to serve the client code.
- Disabling hosting hides the link and blocks new page and realtime ticket requests. Revoke devices separately to sign out existing sessions. In Manager 0.8.21 use Services → Web client or Public page. Restart Node applies .env without restarting media services. MLS membership requires a Welcome for each browser device.

## Development archives after 0.8.4

The 0.8.4 command above still requires a healthy running service. New candidate archives also recognize an existing, cleanly stopped container. Check and install leave it stopped. To activate it, run `sudo loom start` and then `sudo loom doctor`. A successful offline install verifies the selected image and files only. Check health after starting. If the previous service crashed, ran out of memory or is unhealthy, diagnose it first. Keep the matching archive and its rollback snapshot.

### Optional local HTTP proxy in development builds

The Linux Manager and preview helper read `/etc/loom/update-proxy` at update time.
On an existing installation, put one line such as `http://127.0.0.1:10809` in
that file. Use the actual HTTP CONNECT port on the node. Set ownership to
root and mode to 0600. The file must be regular. No credentials, remote
hosts or SOCKS URLs are accepted. Removing the file restores direct access.
HTTPS certificate checks and archive verification stay enabled. This setting
does not configure Docker pulls or the initial bootstrap.
