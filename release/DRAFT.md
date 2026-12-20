# Loom 0.6.9 · Android build 46 · unreleased candidate

Keep the installed account and its app data. Back up recovery material before testing. A recovery phrase alone does not restore chat history.
- The attachment strip scrolls horizontally. Tap a thumbnail to edit or use its corner to select several. Contacts now have direct voice, video and message shortcuts. Map previews keep live controls on the map. Settings use directional navigation and the lock screen has a new keypad.
- Linux operators with existing servers can test the [Node and Manager upgrade](node-upgrade.md).

- The conversation view handles malformed records separately. Settings → About Loom can copy a sanitized health report.
- Server acceptance and recipient delivery remain separate. Readable inbox acknowledgements have a local retry queue. Delivery updates refresh the visible chat and the pending count.
- Settings pages share a continuous background. The image editor uses the same normalized crop for preview and export. Document mode skips compression. Calls return to the preceding screen after ending.
- On supported Android devices, enable App Lock before adding an optional four- or six-digit PIN. Device authentication is required to change or remove it. Default lock delay is immediate. Biometric prompting is optional.
- New Android messaging databases require SQLCipher. Existing plaintext databases retain explicit migration. Other databases are not all encrypted. GitHub polling now requires opt-in in About, including after upgrade. Direct requests disclose your IP to GitHub.
- The previous Home Node is still needed for some services. No secure node migration protocol or new production ratchet is included. Cached device keys expire. Queued storage does not guarantee eventual delivery.

See [test and release gates](0.6.9-progress.md) and [the published 0.6.7 notes](history/0.6.7.md). This alpha has not received an independent security audit.
