import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { appendFileSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { issueEasyTLS, readEasyTLS } from '../src/bootstrap/easy_tls.ts';

const ip = '192.168.1.40';
const dns = 'loom.home.arpa';
function issue(dir: string, ca = false) {
  execFileSync('openssl', ['req', '-new', '-x509', '-nodes', '-days', '1',
    '-newkey', 'ec', '-pkeyopt', 'ec_paramgen_curve:prime256v1',
    '-subj', '/CN=Loom Local HTTPS', '-addext', 'subjectAltName=IP:' + ip + ',DNS:' + dns,
    '-addext', 'basicConstraints=critical,CA:' + (ca ? 'TRUE' : 'FALSE'),
    '-keyout', 'private.pem', '-out', 'Loom-public.pem'], { cwd: dir, stdio: 'pipe' });
}

test('Easy offline IP enrollment exports only the verified leaf and reuses it on restart', t => {
  const root = mkdtempSync(join(tmpdir(), 'loom-tls-'));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const active = join(root, 'tls');
  const first = issueEasyTLS(root, ip, '', dir => {
    issue(dir);
    appendFileSync(join(dir, 'Loom-public.pem'), readFileSync(join(dir, 'private.pem')));
  });
  assert.equal(first.cert.toString(), first.leaf.toString() + '\n');
  assert.doesNotMatch(first.cert.toString(), /PRIVATE KEY/);
  assert.deepEqual(readEasyTLS(active, ip, dns).cert, first.cert);
  assert.throws(() => readEasyTLS(active, ip, dns, Date.parse(first.leaf.validTo)), /clock/);
  assert.throws(() => readEasyTLS(active, ip, dns, Date.parse(first.leaf.validFrom) - 1), /clock/);
});

test('Failed Easy renewals preserve the original pair and clean up partial keys', t => {
  const root = mkdtempSync(join(tmpdir(), 'loom-tls-'));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const first = issueEasyTLS(root, ip, dns, issue);
  assert.throws(() => issueEasyTLS(root, ip, dns, dir => {
    writeFileSync(join(dir, 'private.pem'), 'partial');
    throw Error('issuer failure');
  }), /issuer failure/);
  assert.throws(() => issueEasyTLS(root, '192.168.1.41', dns, issue), /Invalid local TLS/);
  assert.throws(() => issueEasyTLS(root, ip, 'other.home.arpa', issue), /Invalid local TLS/);
  assert.throws(() => issueEasyTLS(root, ip, dns, dir => issue(dir, true)), /Invalid local TLS/);
  assert.throws(() => issueEasyTLS(root, ip, dns, dir => {
    issue(dir);
    writeFileSync(join(dir, 'private.pem'), first.key);
  }), /Invalid local TLS/);
  assert.deepEqual(readdirSync(root), ['tls']);
  assert.deepEqual(readEasyTLS(join(root, 'tls'), ip, dns).cert, first.cert);
  const next = issueEasyTLS(root, ip, dns, issue);
  assert.notEqual(next.leaf.fingerprint256, first.leaf.fingerprint256);
  const old = readdirSync(root).find(name => name.startsWith('previous-'));
  assert.ok(old);
  assert.deepEqual(readEasyTLS(join(root, old), ip, dns).cert, first.cert);
  assert.deepEqual(readEasyTLS(join(root, 'tls'), ip, dns).cert, next.cert);
});

const issuer = process.env.LOOM_TEST_EASY_ISSUER;
test('Go issuer provisions IP-only LAN nodes without a DNS name', { skip: !issuer }, t => {
  const root = mkdtempSync(join(tmpdir(), 'loom-tls-'));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const material = issueEasyTLS(root, ip, '', cwd => execFileSync(issuer!, [ip], { cwd }));
  assert.equal(material.leaf.checkIP(ip), ip);
  assert.equal(material.leaf.checkHost(dns), undefined);
  assert.equal(material.leaf.ca, false);
  assert.deepEqual(readEasyTLS(join(root, 'tls'), ip, '').cert, material.cert);
});
