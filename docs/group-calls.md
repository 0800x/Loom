# Encrypted group voice and video

The [Home Node wizard](node-setup.md) can provision this service during first
installation: enable voice calls and select group calls `on`. `loom setup`
reopens the same choices. Allow the media ports in your provider firewall too.
The steps below cover configuration through the TUI or advanced scripts.


Group calls use a self-hosted LiveKit SFU;
there is no LiveKit Cloud dependency. Updating Node alone does not enable the
optional SFU. Existing one-to-one calls retain their TURN configuration.

## Signaling retry

On Node 0.10.17 or later, an early signaling failure or a stalled first signaling attempt (11 seconds) automatically triggers one attempt through `/realtime/v1/conference/rtc` on the same origin. Forward WebSocket upgrades and Authorization on both this path and `/conference/rtc`, plus HTTP GET on their `/validate` suffixes. Keep the LiveKit signaling port private. Both attempts share a 26-second deadline. Check TURN and the public TCP 7881 and UDP 50000–50100 rules if signaling succeeds but media does not arrive. The default coturn relay range is UDP 49160–49200.

## Joining a live call

Use the banner in an open group to join with the microphone and camera off. If the call has ended or changed, reopen the lobby and confirm the current call. A locked room, removal or a different device already connected to the same account can block entry.

For a connection error, check the exact public hostname and port, WebSocket upgrade forwarding for `/conference/rtc`, then the media firewall below. For an admission timeout, check the authenticated media API and webhook delivery. Node periodically compares joining participants with the active identities reported by the private media service. It still checks membership, device status, lease and epoch before granting access.

The Windows and Linux LAN-only packages do not ship the media service. Use the full deployment below.

## Installed server

Update Node and Node Manager together, then open **Calls → Set up group calls**.
Enter the server public IPv4, select participant capacity and video policy, and
review before applying. The Manager generates independent private credentials,
writes `.env`, `livekit.yaml` and the Compose overlay, saves a private backup,
starts the media service, recreates the Node and checks the authenticated media
API. No shell setup commands or environment-file editing are needed. Existing
credentials and unrelated settings are preserved. Failed startup restores the
previous files and restarts the previous services; recovery errors show the
backup path. Calls end during restart. Video policy also applies to direct calls.

**Check group media service**, **Group media logs** and **Disable group calls**
are available in Calls. Disabling keeps the configuration for later. Readiness
checks verify configuration/private API, not media reachability through NAT.
Provider firewalls remain external; the review page shows the required ports.

For installations needing scripted setup instead, from the updated
source checkout, run as the installation owner/root:

```sh
sudo bash /opt/loom-src/scripts/enable-group-calls.sh SERVER_PUBLIC_IPV4
```

Replace `SERVER_PUBLIC_IPV4` with the server's reachable public IPv4. Python 3
and Docker Compose are required. The helper backs up settings, preserves existing
SFU credentials, creates independent keys when absent, and starts the pinned
`livekit/livekit-server:v1.13.9` on the existing Compose network. It preserves
other environment values, including `LOOM_VIDEO_CALLS_ENABLED=false`.

Allow **TCP 7881 and UDP 50000–50100** through host/cloud firewalls and NAT.
Keep **TCP 7880 private**: never publish or directly reverse-proxy it. HTTPS/WSS
`/conference/rtc` and `/conference/rtc/validate` go to the Node through the normal
Caddy proxy. Signed SFU webhooks go privately to
`http://loom-node:7483/api/v1/group-calls/webhook`.

The updater preserves the existing Compose/environment files and running SFU.
Include both files when restarting the whole stack:

```sh
cd /opt/loom-node/deploy
docker compose --env-file .env -f docker-compose.production.yml -f docker-compose.group-calls.yml up -d
```

Use the same Compose options with `logs --tail=100 livekit loom-node` to inspect
startup failures. Do not share `.env`, `livekit.yaml`, tokens, or raw signaling.

## Manual configuration

Set `LOOM_CALLS_ENABLED=true`, `LOOM_GROUP_CALLS_ENABLED=true`,
`LOOM_GROUP_CALLS_API_URL` to the private SFU HTTP origin,
`LOOM_GROUP_CALLS_API_KEY`, and an independent
`LOOM_GROUP_CALLS_API_SECRET` of at least 32 characters. Optional
`LOOM_GROUP_CALLS_MAX_PARTICIPANTS` accepts 2–32, default 16. Configure the same
credentials and signed webhook in the SFU. Never reuse admin, S3, or TURN secrets.
Calling policy and SFU environment overrides apply to existing JSON configs too.

## Call experience

With Node 0.10.13 and client 0.6.15, admins can enable **Anyone can start calls**
in an individual group's call lobby. The default is admins only. Members who
start an open call receive no moderation privileges. The conversation banner
opens the lobby and never joins or captures media automatically.

Open the ordinary group chat and tap its call button. Owners/admins start a voice
or video call, choose everyone-can-speak or approval-to-speak, lock admission and
end the call for everyone. Members join an existing call and raise/lower a hand.
Admins grant/revoke speaking, block microphone/camera, decline requests or remove
an account. Only owners moderate other admins. Removal ends the room for all participants. Start another call to derive new media keys.

Joining leaves microphone/camera off. Granting permission never enables capture;
the user turns it on explicitly. Minimize to chat, then tap the ongoing call banner
to return. One account joins on one device. Group and one-to-one calls cannot
overlap. Requests have endpoint limits and a ten-second hand cooldown. While no
admin is admitted, one seat stays reserved for moderation.

## Encryption and revocation

Native and Web use a 32-byte OpenMLS export bound to the current group
epoch and room UUID. The clients configure LiveKit frame encryption separately
from WebRTC transport. The Web client waits for the local encryption worker,
then admits remote GCM tracks for Opus microphones and VP8/H264 cameras or
screen video. Screen audio is disabled. Local readiness does not confirm
remote decryption. Compare the call code independently.

On native clients, an older heartbeat cannot renew the current authorization
or restore a grant after a newer revision. Both endpoints must be connected
in the roster. Receiving a microphone requires the sender’s microphone grant.
Camera and screen video require the sender’s camera grant. Rendering also checks
the receiver’s subscription permissions. If a subscribed track cannot be
unsubscribed within two seconds, the client leaves the room. These checks
depend on the node reporting permissions accurately.

The shared key covers the MLS group. The call roster controls media access,
but does not cryptographically identify individual senders. A participant
removed only from a call can retain the current key. The Node ends that room. Remove
the device from the MLS group before starting a new room for confidential
discussion. A new MLS epoch ends the current room. There is no in-place rekey.

Native authorization times out after eight seconds. Web checks every 2.5
seconds against a 12-second threshold. Browser suspension may delay timers.
Server leases expire after fifteen seconds with a three-second enforcement sweep.

The Node gateway verifies current device, membership, room and lease for every
connection and periodically afterwards. Even SFU-refreshed JWTs are reissued with
zero grants; signed join webhooks apply fresh source permissions. Revocation
removes publications; removal closes the whole room. A revoked device in the MLS roster blocks creation until the group commits its removal.
Control-plane outages can delay remote enforcement: this is not atomic revocation
across network partitions. Previously admitted recipients cannot be made to
forget keys or media. Node/SFU can still observe membership, timings and speaking
activity.

## Validation

See the [development evidence and outstanding checks](security-0.8.5.md).
For the browser SDK fixture, install the locked Node and Web dependencies,
set `LIVEKIT_BIN` to a local LiveKit 1.13.9 executable and
`PLAYWRIGHT_CHROMIUM_PATH` to Chromium. From `services/loom_server/web`
run `node scripts/test-encrypted-room.mjs`. It starts a disposable loopback
room and Chromium contexts with synthetic inputs. The fixture injects its own
roster and session key. The separate [gateway test](https://github.com/0800x/Loom/actions/runs/52907243059/job/163795874347)
uses the Node, two Web accounts, OpenMLS and a local SFU. Repeat with native
devices and your public reverse proxy before deploying.
