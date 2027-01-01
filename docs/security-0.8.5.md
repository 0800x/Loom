# Loom 0.8.5 development review

**0.8.5 was published with outstanding verification work.** This is a focused engineering review. It does
not certify a public release or replace independent assessment. Published
0.8.4 binaries predate the changes described below.

## Findings and follow-up

| Priority | Evidence and scope | Action |
| --- | --- | --- |
| Medium · Database key replacement | A direct call to configureKey with malformed input could retain a previously configured key. Account preparation already called requireKey separately. Cross-account reads have not been demonstrated. | Clear the old key before decoding, refuse new opens on failure and wipe decoded bytes even on invalid length. Dart strings and open connections can still retain key material. |
| High · Web conference admission | At aeed1cf, Room.tsx selected publications by the SDK encryption flag and local subscribe grant. It did not reconcile playback against the current roster and source grants. | e32b091 checks both before subscribing and rendering, drops stale tracks and closes on SDK encryption errors. b717ee6 additionally rejects account/device pairs outside the MLS epoch, duplicate accounts and stale revisions. Test revocation under packet loss. |
| High · Native conference permissions | At 541b154 the native subscription loop checked sender presence and encryption without checking the sender’s source grant. Late heartbeats could replace a newer policy. | Check connected states, source permissions and roster revision. Reject mismatched rooms and local identities. Leave on failed unsubscribe. Verify under real device loss and reconnect. |
| High · Call membership | The OpenMLS exporter in native/loom_mls/src/lib.rs binds a 32-byte secret to group state and room context. This is a group-wide secret. Removing a caller through the SFU alone cannot revoke knowledge of the current secret. | For sensitive membership changes, end the room, commit MLS removal and start a fresh room. Validate device-specific rekey and sender authentication before claiming either property. |
| High · Direct call identity | Calls.tsx matches conversation and identity fields. callIdentity.ts calculates a comparison code from SDP fingerprints. Manual comparison depends on an independent channel. Automatic cryptographic identity binding of both peer descriptions has not been demonstrated. | Verify authenticated signaling across native and Web, including a rejected identity change. Do not equate signaling success with peer verification. |
| Medium · Linux preview transport | Earlier versions checked the final response URL after following redirects. An intermediate request could leave HTTPS. | Reject non-HTTPS redirects before following them for both metadata and packages. Preserve system certificate verification. Digest pins still depend on GitHub and publisher account integrity. Verify independent release signatures before distribution. |
| Medium · Endpoint memory | WebCrypto imports, MLS serialization and JSON parsing create additional secret-bearing buffers. | Clear mutable buffers on completion and cancellation. JavaScript strings, browser internals, swap, crash dumps and a compromised process remain outside this guarantee. |
| Medium · Storage | storage.ts seals remembered vaults in IndexedDB. Without a passcode, the origin has access to a stored nonextractable device key. The vault does not cover every event, preference or browser cache. | Use trusted Web origins and a passcode. Verify migration from old vaults, cache clearing and device revocation. Same-origin code can use a key even if it cannot export it. |
| High · Interrupted migration | Before this change, the migration removed a previous staged file before establishing that the database could be opened. | A failed key check now preserves it. A validated plaintext retry moves the earlier export into a private workspace recovery directory. Keep that directory with the database until recovery is complete. |
| Release gate · Native storage | secure_sqlite.dart checks cipher_version and reads sqlite_master. Source checks alone cannot prove encryption of a packaged database. | Upgrade populated installations on each OS, preserve failed originals, verify message counts and wrong-key refusal, and inspect WAL, journals, exports and caches. |

## Call architecture

1. A device syncs MLS membership. The exporter rejects inactive groups, pending commits and stale epochs.
2. The Web client imports key material into WebCrypto and gives the LiveKit worker the SDK provider. It clears temporary byte arrays and waits for local enablement.
3. The Node issues a limited join token. Its policy uses the device, lease and current group epoch. The browser checks the call roster against the MLS journal, then checks LiveKit grants when attaching remote tracks.
4. The SFU routes media. Its operator can observe room metadata. An enabled local worker alone cannot prove that a remote device decrypted media, that every sender is authentic or that a malicious Web origin is safe.

See [group operations](group-calls.md) for admission, port forwarding and recovery.

## Test evidence

- Local Chromium on bed145c passed 27 cases against the Node, including OpenMLS, encrypted media, retry, account switching and browser cache recovery. The local call test used signaling only. In a subsequent Firefox run the chat switch after sending a note timed out with Saved Messages still selected. List reordering was a possible cause. The test now checks the delivery tick and the updated list before selecting the named chat. The rerun passed seven Firefox and three Chromium cases. Rapid taps during reordering still need device testing.

- [Browser media on bed145c](https://github.com/0800x/Loom/actions/runs/53104261502/job/164443794506) — synthetic capture via LiveKit yielded 104 and 101 frames with nonzero audio energy. Both advanced by 30 frames. The deliberately mismatched participant had no rendered track, frames or audio energy. Two MLS gateway runs with removal passed. Direct calls via loopback TURN included screen sharing and return to camera. These results concern browser endpoints. Sender binding, rotation after removal and native interoperability remain open.

- [Native CI on bed145c](https://github.com/0800x/Loom/actions/runs/53104261502/job/164443794626) passed 100 design, 261 interaction and 15 preview tests. Flutter analysis reported no issues. SQLCipher 4.10.0 passed migration and recovery with the app dependency graph, and the separate storage tests confirmed refusal after an invalid replacement key.
- Browser tests used disposable local accounts. The previous recovery page capture included test words. The suite now checks layout without saving that screenshot and disables automatic tracing. This change does not remove historical test files. Do not publish traces, failure snapshots or recovery screens.

- Local Node suite at the inspected baseline — 192 passed. Manager Go tests passed. Setup ran 30 cases with 3 skips. Eight preview updater tests passed, including a loopback CONNECT proxy with a temporary trust anchor, an HTTPS redirect, an HTTP downgrade refusal and a wrong-host certificate refusal. The published amd64 ZIP passed digest and ZIP checks with the new downloader. Production Compose could not run locally without Docker.
- Rust — 6 MLS tests, 8 session-provider tests and 2 additional integration tests passed. The provider experiment does not establish forward secrecy for deployed direct messaging.
- Web — production build and 55 unit/integration tests passed. The local browser suite passed 22 cases with direct calls limited to signaling. An earlier run stalled at Connecting without a relay. Local SFU and TURN startup required network interfaces unavailable in the sandbox.
- [Browser media on b717ee6](https://github.com/0800x/Loom/actions/runs/52907243059/job/163795874347) — two real browser accounts created an MLS group, joined through the Node gateway, matched comparison codes, received video frames and nonzero audio samples and stopped remote playback on participant removal. Separate tests exercised an incorrect frame key, direct voice and video via loopback TURN, and synthetic screen sharing. All used simulated capture devices. Kicking a participant does not demonstrate key rotation.
- [Flutter checks before the migration extraction](https://github.com/0800x/Loom/actions/runs/52907243059/job/163795874381) passed. Local testing used standalone Dart 3.13.0 and SQLCipher 4.6.1 and 4.10.0 on Linux. Reproduce the latter with `bash scripts/check-sqlcipher-linux.sh` after resolving the app dependencies. It verifies the Linux plugin archive and its amalgamation before compiling against system OpenSSL. A populated WAL fixture retained the schema version and messages, conversations and pending operations after migration. Missing and incorrect keys left the original bytes and staged recovery file intact. The check covered interruption between renames and rejected a backup with mismatched counts. Run `dart run tool/check_cipher_migration.dart /path/to/libsqlcipher.so` from `packages/loom_storage` after installing its dependencies. This check uses a synthetic schema. It does not exercise OS credential storage or certify a packaged upgrade.
- [Voice RC evidence](voice-0.8.5.md) — Chromium processed short human Persian and English samples and repaired an evicted model cache. The file-fed browser microphone cannot measure microphone quality. The Android JS fixture separated invalid audio from invalid pack bytes. Existing 0.10.26 model files match the new pins. The node can observe model downloads. No audio upload is required for recognition.
- [Browser checks on e6dc27e](https://github.com/0800x/Loom/actions/runs/53138316695/job/164550196160) exercised two-way relayed video, switching back from screen sharing and both MLS room removal cases. Physical Android interoperability and in-place rekey remain open.
- Linux [amd64](https://github.com/0800x/Loom/actions/runs/53138316746/job/164551089031) and [arm64](https://github.com/0800x/Loom/actions/runs/53138316746/job/164551089070) candidate upgrade and rollback jobs passed. This checks isolated installations. It does not establish safety on an operator's populated deployment.

## Published RC6 upgrade

The [Android 15 x86_64 job](https://github.com/0800x/Loom/actions/runs/53214161412/job/164789642096) checked both pinned public APK hashes, launched 0.8.4 (4075), installed RC6 (4076) with adb install -r and launched it under the original package UID. The emulator had no account or messages. The [publication job](https://github.com/0800x/Loom/actions/runs/53213728313) checked all 40 uploaded digests. The public 0.8.5 APKs have the same hashes as RC6.

## Open release gates

- Validate Android, desktop and browser media, screen sharing, routing, loss and reconnect on real devices. Repeat gateway admission with native peers and a live membership change.
- Finish the repository-wide API, federation, DTN, installer, supply-chain and update review. Validate release signatures, restore and rollback using populated copies.
- Complete remaining client parity and performance checks. Test ARM upgrades with existing encrypted histories and exercise desktop and node restore on existing installations.
