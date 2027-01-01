import { createPrivateKey, X509Certificate } from 'node:crypto';
import { existsSync, lstatSync, mkdtempSync, readFileSync, renameSync, rmSync } from 'node:fs';
import { join } from 'node:path';

export function readEasyTLS(directory: string, host: string, dns: string, now = Date.now()) {
  if (!lstatSync(directory).isDirectory()) throw Error('Expected a local TLS directory.');
  const read = (name: string) => {
    const path = join(directory, name);
    if (!lstatSync(path).isFile()) throw Error('Expected a regular TLS file.');
    return readFileSync(path);
  };
  const leaf = new X509Certificate(read('Loom-public.pem'));
  const key = read('private.pem');
  if (leaf.ca || !leaf.checkIP(host) ||
      (dns && !leaf.checkHost(dns, { wildcards: false, subject: 'never' })) ||
      !leaf.checkPrivateKey(createPrivateKey(key)) || !leaf.verify(leaf.publicKey)) {
    throw Error('Invalid local TLS certificate or key.');
  }
  if (!(Date.parse(leaf.validFrom) <= now && now < Date.parse(leaf.validTo))) {
    throw Error('Check the clock or use Renew certificate.');
  }
  // The operator's share file must have the same single leaf as the HTTP download.
  return { cert: Buffer.from(leaf.toString() + '\n'), key, leaf };
}

export function issueEasyTLS(root: string, host: string, dns: string, issue: (dir: string) => void) {
  const active = join(root, 'tls');
  const temp = mkdtempSync(join(root, 'issue-'));
  const backup = join(root, 'previous-' + Date.now());
  try {
    issue(temp);
    // A broken issuer, SAN mismatch or clock error must leave the active pair in place.
    const material = readEasyTLS(temp, host, dns);
    const replacing = existsSync(active);
    if (replacing) {
      if (existsSync(backup)) throw Error('TLS backup already exists.');
      renameSync(active, backup);
    }
    try {
      renameSync(temp, active);
    } catch (error) {
      if (replacing) renameSync(backup, active);
      throw error;
    }
    return material;
  } finally {
    rmSync(temp, { recursive: true, force: true });
  }
}
