import { projectSupport } from '../config/project_support.ts';
import { releaseChannel, releaseVersion } from '../release_metadata.ts';
import type { ServerResponse } from 'node:http';
export { nodeStatusScript } from './node_status_script.ts';
import { serverVersion } from '../build_info.ts';
import type { LoomNodeConfig } from '../config/config.ts';

export type PublicNodeStatus = {
  status: 'operational' | 'degraded';
  usersRegistered: number | null;
  usersConnected: number;
  uptimeSeconds: number;
  sampledAt: string;
  resources?: { processRssBytes: number; processHeapBytes: number };
};
const project = 'https://github.com/0800x/Loom';
const telegram = 'https://t.me/LoomMessanger';
const escape = (value: string) => value.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&#39;');
const mib = (bytes: number) => `${(bytes / 1048576).toFixed(1)} MiB`;
function uptime(seconds: number): string {
  const days = Math.floor(seconds / 86400), hours = Math.floor(seconds % 86400 / 3600), minutes = Math.floor(seconds % 3600 / 60);
  return days ? `${days}d ${hours}h` : hours ? `${hours}h ${minutes}m` : `${minutes}m`;
}

export function renderLandingPage(config: LoomNodeConfig, status?: PublicNodeStatus, shareUrl = config.publicBaseUrl,
  identity?: { nodeId: string; fingerprint: string }, localLeaf = false): string {
  const support=config.showProjectSupport ? projectSupport() : null;
  const domain = escape(config.publicDomain);
  const name = escape(config.operatorName === 'Private operator' ? config.publicDomain : config.operatorName);
  const registration = { open: 'Open registration', approval: 'Operator approval', closed: 'Registration closed' }[config.registrationPolicy];
  const federation = config.federationMode === 'disabled' ? 'Disabled' : `Enabled · ${config.federationMode}`;
  const health = status?.status ?? 'unknown';
  const healthLabel = health === 'operational' ? 'Operational' : health === 'degraded' ? 'Degraded service' : 'Status unavailable';
  const resources = status?.resources;
  const fundingLinks = (process.env.LOOM_DONATION_LINKS ?? '').split(';').flatMap(entry => {
    const index = entry.indexOf('|'); if (index < 1) return [];
    try { const url = new URL(entry.slice(index + 1).trim()); return url.protocol === 'https:' ? [`<a href="${escape(url.href)}" rel="noopener noreferrer">${escape(entry.slice(0, index).trim())}</a>`] : []; } catch { return []; }
  }).join('');
  const glyph=(path:string)=>`<svg aria-hidden="true" width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="${path}"/></svg>`;
  const heart=glyph('M12 21 3.6 12.5C-1 6.3 6 0 12 6.1 18 0 25 6.3 20.4 12.5Z');
  const browser=glyph('M4 4h16q2 0 2 2v12q0 2-2 2H4q-2 0-2-2V6q0-2 2-2ZM2 9h20M6 6.5h.2M9 6.5h.2');
  const download=glyph('M12 3v12m-5-5 5 5 5-5M4 16v4h16v-4');
  const openWeb=config.webEnabled===true;
  return `<!doctype html>
<html lang="en" dir="ltr"><head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<link rel="icon" href="/assets/loom-logo.png" type="image/png"><meta name="theme-color" content="#FFFFFF"><meta name="theme-color" media="(prefers-color-scheme: dark)" content="#0D1512"><meta name="description" content="Connection details and live status for the Loom node at ${domain}.">
<title>${domain} — Loom Node</title>
<style>
:root{color-scheme:light dark;--paper:#FFFFFF;--surface:#FFFFFF;--card:#FFFFFF;--ink:#101814;--muted:#4A5A52;--muted-2:#5F6F67;--line:#E3EAE6;--accent:#0B7D57;--accent-hover:#086646;--soft:#F3F6F4;--green:#2E7D4F;--warning:#9A5B00;--teal:#0E7C95;--on-accent:#FFFFFF;--shadow:14,26,20}
*{box-sizing:border-box}body{margin:0;background:var(--paper);color:var(--ink);font:15px/1.65 system-ui,-apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif}a{color:inherit;text-underline-offset:5px}button,select{font:inherit}button,summary,select{cursor:pointer}a,button,select,summary{-webkit-tap-highlight-color:transparent}a:focus-visible,button:focus-visible,select:focus-visible,summary:focus-visible{outline:2px solid var(--accent);outline-offset:5px}.wrap{max-width:1120px;margin:auto;padding:0 40px}header{display:flex;align-items:center;justify-content:space-between;gap:24px;padding:24px 0;border-bottom:1px solid var(--line)}.brand{display:flex;align-items:center;gap:12px;text-decoration:none}.brand img{border-radius:12px}.brand-name{font-size:23px;font-weight:700;letter-spacing:-.6px}.brand>span:last-child{color:var(--muted);font-size:12px;border-inline-start:1px solid var(--line);padding-inline-start:12px}.nav{display:flex;align-items:center;gap:24px;flex-wrap:wrap;font-size:13px}.nav a{text-decoration:none;min-height:44px;display:inline-flex;align-items:center}.language-switch select{color:var(--ink);background:transparent;border:0;padding:10px 4px;max-width:120px}.language-switch option{background:var(--surface);color:var(--ink)}main{padding:64px 0 24px}.overview{display:grid;grid-template-columns:minmax(0,1fr) 320px;gap:64px;align-items:center;margin-bottom:56px}.intro{min-width:0}.eyebrow,.small-heading{font-size:11px;text-transform:uppercase;letter-spacing:1.6px;color:var(--accent);margin:0 0 20px;font-weight:650}h1{font-size:clamp(36px,5vw,60px);font-weight:600;line-height:1.15;letter-spacing:-2px;margin:0 0 24px;overflow-wrap:anywhere}h1>span{display:block;color:var(--muted);font-size:22px;font-weight:400;letter-spacing:0;margin-bottom:12px}.hero-copy{max-width:440px;font-size:16px;color:var(--muted);margin:0 0 24px}.domain{font:12px/1.8 ui-monospace,monospace;overflow-wrap:anywhere;direction:ltr;unicode-bidi:isolate;color:var(--muted);margin-bottom:20px}.badge{display:inline-flex;align-items:center;gap:8px;font-size:12px;color:var(--green)}.badge:before{content:"";width:7px;height:7px;border-radius:50%;background:currentColor}.badge[data-state="degraded"],.badge[data-state="stale"]{color:var(--warning)}.badge[data-state="unknown"]{color:var(--muted)}.connect{background:var(--surface);border:1px solid var(--line);border-radius:24px;padding:24px;text-align:center}.connect h2{font-size:15px;margin-bottom:20px}.qr{display:block;width:200px;height:200px;max-width:100%;margin:0 auto 24px;background:#FFFFFF;padding:8px;border-radius:8px}.btn{display:inline-flex;align-items:center;justify-content:center;gap:8px;min-height:44px;padding:10px 16px;border:1px solid var(--line);border-radius:12px;color:var(--ink);background:transparent;font-size:13px;text-decoration:none;transition:background .18s,transform .18s}.btn:hover{background:var(--soft)}.btn:active{transform:scale(.98)}.btn.primary{width:100%;background:var(--accent);border-color:var(--accent);color:#FFFFFF}.btn.primary:hover{filter:brightness(1.08)}.connect>a.btn{border:0;padding:8px;min-height:40px}.note,.client-note{color:var(--muted);font-size:13px}.note{margin:16px 0 0}.connect .note{font-size:12px}details{margin-top:20px;padding-top:16px;border-top:1px solid var(--line);font-size:12px;text-align:start;color:var(--muted)}summary{min-height:32px}code{display:block;font:11px/1.8 ui-monospace,monospace;direction:ltr;unicode-bidi:isolate;overflow-wrap:anywhere;color:var(--ink);margin:8px 0 16px}details .small-heading{margin:16px 0 0;font-size:10px}.stats{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));border-top:1px solid var(--line);border-bottom:1px solid var(--line);padding:24px 0;gap:32px}.stat{min-width:0}.stat+.stat{border-inline-start:1px solid var(--line);padding-inline-start:32px}.stat span,.stat small{display:block;color:var(--muted);font-size:12px}.stat strong{display:block;font-size:36px;font-weight:500;letter-spacing:-1px;font-variant-numeric:tabular-nums;overflow-wrap:anywhere}.sample{font-size:11px;color:var(--muted);margin:12px 0 48px}.grid{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);gap:64px}.panel{padding:0 0 32px;margin-bottom:24px;border-bottom:1px solid var(--line);min-width:0}h2{font-size:18px;font-weight:600;letter-spacing:-.3px;margin:0 0 24px}dl{margin:0}.row{display:flex;justify-content:space-between;gap:24px;padding:12px 0;border-bottom:1px solid var(--line)}.row:last-child{border-bottom:0}dt{font-size:13px;color:var(--muted)}dd{margin:0;max-width:60%;text-align:end;font-size:13px;overflow-wrap:anywhere}.active{color:var(--green)}.links{display:flex;flex-wrap:wrap;gap:10px}.stack{display:flex;flex-wrap:wrap;gap:20px;margin-bottom:20px}.stack>span{display:inline-flex;align-items:center;gap:8px;font-size:12px;color:var(--muted)}.stack img{width:20px;height:20px}.memory{display:flex;flex-wrap:wrap;gap:32px}.memory strong{display:block;font-size:22px;font-weight:500}.memory span{font-size:12px;color:var(--muted)}.chart-card{margin-top:24px}.chart-head{display:flex;justify-content:space-between;align-items:start;gap:16px}.chart-head h2{margin-bottom:4px}.chart-head p,.chart-empty{font-size:12px;color:var(--muted);margin:0}.chart-metric{font-size:13px;color:var(--accent);white-space:nowrap}.chart-svg{width:100%;height:160px;display:block;margin-top:20px}.guide{stroke:var(--line);stroke-width:1}.chart-svg .line{fill:none;stroke:var(--accent);stroke-width:2;stroke-linecap:round;stroke-linejoin:round}.chart-svg .dot{fill:var(--accent)}.chart-svg text{fill:var(--muted);font:12px system-ui,sans-serif}footer{display:flex;justify-content:space-between;flex-wrap:wrap;gap:16px;padding:24px 0 40px;font-size:11px;color:var(--muted)}footer a{margin-inline-start:16px}.skip{position:absolute;top:-100px;padding:12px;background:var(--surface);z-index:2}.skip:focus{top:4px}[dir="rtl"] h1{letter-spacing:0}[dir="rtl"] .eyebrow,[dir="rtl"] .small-heading{letter-spacing:0}.intro,.connect{animation:arrive .45s ease-out both}.connect{animation-delay:.08s}@keyframes arrive{from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:translateY(0)}}
.support-options{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:12px;margin-top:20px}.support-option{border:1px solid var(--line);border-radius:12px;padding:16px;min-width:0}.support-option h3{font-size:13px;margin:0}.support-option code{user-select:all;margin:12px 0;direction:ltr;unicode-bidi:isolate}.support-option .btn{width:100%}@media(max-width:650px){.support-options{grid-template-columns:1fr}}
@media(prefers-color-scheme:dark){:root:not([data-theme="light"]){--paper:#0D1512;--surface:#131C18;--card:#131C18;--ink:#EDF4F0;--muted:#A6B8AF;--muted-2:#81958B;--line:rgba(255,255,255,.10);--accent:#3FCB8E;--accent-hover:#7FE3B5;--soft:#1A2420;--green:#6FD39A;--warning:#E5AE4E;--teal:#4FD1E8;--on-accent:#04221A;--shadow:0,0,0}}:root[data-theme="dark"]{--paper:#0D1512;--surface:#131C18;--card:#131C18;--ink:#EDF4F0;--muted:#A6B8AF;--muted-2:#81958B;--line:rgba(255,255,255,.10);--accent:#3FCB8E;--accent-hover:#7FE3B5;--soft:#1A2420;--green:#6FD39A;--warning:#E5AE4E;--teal:#4FD1E8;--on-accent:#04221A;--shadow:0,0,0}.btn.primary{color:var(--on-accent)}
@media(max-width:760px){.wrap{padding:0 24px}header{gap:12px;flex-wrap:wrap}.nav{gap:16px}.brand>span:last-child{display:none}main{padding-top:40px}.overview{grid-template-columns:1fr;gap:32px;margin-bottom:32px}.connect{width:100%;max-width:420px;justify-self:center}.intro h1{font-size:40px}.grid{grid-template-columns:1fr;gap:0}.sample{margin-bottom:32px}.stat+.stat{padding-inline-start:16px}.stats{gap:16px}.stat strong{font-size:28px}.stat small{font-size:11px}.chart-head{flex-wrap:wrap}footer{flex-direction:column}footer a{margin-inline-start:0;margin-inline-end:16px}}
@media(max-width:420px){.wrap{padding:0 18px}.nav{width:100%;justify-content:space-between}.stats{gap:10px}.stat+.stat{padding-inline-start:10px}.stat strong{font-size:24px}.stat span{font-size:11px}.stat small{display:none}.row{gap:12px}}

.wrap{max-width:1152px}
main{padding-top:28px}
.brand img{border-radius:29%}
.nav a{padding:6px;border-radius:8px}
.nav a:hover,.language-switch:hover{background:var(--soft)}
.overview{padding:clamp(18px,3vw,36px);gap:30px;margin-bottom:12px;border-radius:32px;color:#fff;background:radial-gradient(ellipse at 70% 115%,#328aeb 0,transparent 58%),linear-gradient(125deg,#0c1d49,#153dad 75%);isolation:isolate;position:relative;overflow:hidden}
.overview:before{content:"";position:absolute;inset:0;z-index:-1;background:repeating-radial-gradient(circle at 90% 94%,transparent 0 42px,#ffffff14 43px,transparent 44px)}
.overview .intro{padding:clamp(2px,2vw,24px);display:flex;flex-direction:column;align-items:flex-start}
.intro h1{font-size:clamp(32px,5vw,68px);font-weight:680;letter-spacing:-.04em}
[dir=rtl] h1{letter-spacing:normal}
.intro .hero-copy,.intro h1 span,.intro .eyebrow{color:#d8eaff}
.intro .domain{display:inline-block;color:white;font-size:14px;max-width:100%;margin:0}
.intro .badge{order:-1;background:#09174099;border:1px solid #ffffff36;border-radius:24px;padding:5px 13px;margin-bottom:30px;color:white}
.intro .badge:before{background:#ffcf80}
.intro .badge[data-state=operational]:before{background:#73f4c3;box-shadow:0 0 0 4px #73f4c322}
.connect{color:var(--ink);min-width:0;border:0;border-radius:22px;box-shadow:0 14px 32px #071a522e}
.connect .qr{width:min(192px,100%);height:auto;aspect-ratio:1;margin-bottom:16px}
.connect .btn.primary{background:#2258d6;border-color:transparent;font-weight:650}
.stats{border:0;gap:12px;padding:0}
.stat,.stat+.stat{padding:20px;border:0;border-radius:20px;background:var(--soft)}
.stat strong,.chart-metric{font-variant-numeric:tabular-nums}
.sample{margin:12px 0 18px}
.grid{gap:20px;margin-top:24px}
.panel{padding:24px;margin:0 0 20px;border:1px solid var(--line);border-radius:20px}
.chart-card{margin:0}
.chart-svg{padding:8px}
footer{border-top:1px solid var(--line);margin-top:24px}
@media(max-width:760px){.overview{grid-template-columns:1fr;gap:20px}.intro .badge{margin-bottom:18px}.stats{gap:6px}.stat,.stat+.stat{padding:12px 8px;border-radius:14px}.stat small{display:none}.panel{padding:16px}.connect{padding:16px}.nav{flex-wrap:wrap}.intro .hero-copy{margin-bottom:12px}}
@media(max-width:400px){.stats{grid-template-columns:1fr}.stat{display:flex;align-items:center;justify-content:space-between;padding-inline:16px}}
@media(prefers-reduced-motion:reduce){*,*::before,*::after{animation:none!important;transition:none!important;scroll-behavior:auto!important}.btn:active{transform:none}}

/* Local resources only. The first action is usable without JavaScript. */
:root{--accent:#00788d;--accent-hover:#006579;--paper:#f4f8fa;--ink:#122c38;--line:#dce7eb;--soft:#eaf3f6}
@media(prefers-color-scheme:dark){:root:not([data-theme="light"]){--paper:#08141c;--ink:#eefbff;--surface:#10222e;--card:#10222e;--line:#233945;--accent:#62d9e8;--accent-hover:#98e9f4;--soft:#142e3c;--muted:#a1bac7}}
header{border:0;gap:14px;flex-wrap:wrap}.nav{flex-wrap:wrap;align-items:center}.brand img{border-radius:14px}
.nav .give,.launch{display:inline-flex;align-items:center;justify-content:center;gap:9px;text-decoration:none;font-weight:650;border-radius:16px}
.nav .give{color:#aa284e;background:#ffe5ef;padding:8px 15px}
.overview{background:radial-gradient(ellipse at 86% 20%,#075864,transparent 58%),#0a2234;position:relative;isolation:isolate;overflow:hidden;padding:clamp(20px,4vw,48px)}
.overview:before{inset:-48% -15% -65% 32%;transform:rotate(-26deg);background:repeating-radial-gradient(ellipse at center,transparent 0 18px,#65edf717 19px 20px)}
.overview .intro{justify-content:center;min-width:0;padding:0}
.intro h1{font-size:clamp(30px,4.4vw,58px);line-height:1.14;overflow-wrap:anywhere;margin:14px 0}
.intro h1 span{display:block;color:#a8e8ec;font-size:.57em;letter-spacing:normal;margin-bottom:8px}
.intro .domain{direction:ltr;unicode-bidi:isolate;color:#b8d5e0;overflow-wrap:anywhere}
.intro .badge{margin-bottom:26px;background:#ffffff0e}
.launchers{display:flex;flex-wrap:wrap;gap:12px;margin:28px 0 12px}.launch{padding:14px 18px;min-height:52px;color:white;border:1px solid #ffffff50}
.launch svg{flex:none}.launch.web,.launch:only-child{color:#072736;background:#70eef0;border-color:transparent}.launch:hover{background:#fff;color:#092732}.version{color:#b8d5e0;font-size:13px}
.connect{background:var(--card);box-shadow:none}.connect .btn.primary{background:#007a8b;color:white}
.stats{margin-top:20px}.stat,.stat+.stat,.panel{background:var(--card);border:1px solid var(--line)}
.stat svg{float:right;color:var(--accent);margin-top:2px}[dir=rtl] .stat svg{float:left}
.giving{background:linear-gradient(130deg,#ff468814,transparent),var(--card);border-color:#e35b8a66}
.giving>svg{color:#e44778;width:32px;height:32px}.giving>.btn{background:#b82959;color:white;border:0}
#loom-support{scroll-margin:64px}.support-options{grid-template-columns:repeat(auto-fit,minmax(min(100%,195px),1fr))}
@media(max-width:620px){.launch{width:100%}.launchers{margin-top:20px}.nav{gap:10px;font-size:13px}.nav .give{padding:6px 10px}.stat svg{float:none!important;display:block;margin-bottom:10px}.stat,.stat+.stat{padding:12px}.stat span{overflow-wrap:anywhere}.intro .badge{margin-bottom:14px}.overview{border-radius:24px}}
#weave{position:absolute;inset:0;width:100%;height:100%;pointer-events:none;z-index:-1;opacity:.65}
.overview:has(#weave.live):before{display:none}
.nav a{display:inline-flex;align-items:center;gap:6px}
.nav svg{width:18px;height:18px}
@media(min-width:961px){.overview{display:grid;grid-template-columns:repeat(12,minmax(0,1fr));gap:16px}.overview .intro{grid-column:span 7}.overview .connect{grid-column:span 5;justify-self:stretch;width:auto}}
@media(prefers-reduced-motion:no-preference){
 .launch{transition:transform .18s,background .18s}
 .launch:hover{transform:translateY(-2px)}
 @keyframes enter{from{opacity:0;transform:translateY(10px)}}
 .intro,.connect,.stats{animation:enter .35s ease-out backwards}
 .connect{animation-delay:.08s}.stats{animation-delay:.16s}
}
</style><script defer src="/assets/node-status.js"></script></head><body><a class="skip" href="#main" data-i18n="skip">Skip to content</a><div class="wrap">
<header><a class="brand" href="/" aria-label="Loom home"><img src="/assets/loom-logo.png" width="44" height="44" alt=""><span class="brand-name" data-i18n="appName">Loom</span><span data-i18n="nodeStatus">Node status</span></a><nav class="nav" aria-label="Project"><label class="language-switch" aria-label="Select language" data-i18n-aria="languageAria"><select id="language" aria-label="Language" data-i18n-aria="languageAria"><option value="en">English</option><option value="fa">فارسی</option><option value="zh">中文</option><option value="ru">Русский</option></select></label><a href="${project}">${glyph('M9 22v-4c-4 1-4-2-6-2m12 6v-4c0-1-.3-1.6-1-2 4-.5 7-2 7-7 0-1.5-.5-2.7-1.6-3.8.4-1.3.3-2.4 0-3.2-1.5 0-3 .8-4 1.4a14 14 0 0 0-7 0C7 2.6 6 2 4.5 2c-.4 1-.4 2.2 0 3.2C3.5 6.3 3 7.5 3 9c0 5 3 6.5 7 7-.7.4-1 1-1 2')}GitHub</a><a href="${project}/releases" data-i18n="navClients">Clients ↗</a><a href="${telegram}" rel="noopener noreferrer"> ${glyph('M2 11 22 3l-4 18-7-6 6-7-9 5Z')}<span data-i18n="telegramLink">Telegram ↗</span></a>${support?`<a class="give" href="#loom-support">${heart}<span data-i18n="give">Donate</span></a>`:''}</nav></header>
<main id="main"><div class="overview"><canvas id="weave" width="720" height="340" aria-hidden="true"></canvas><div class="intro"><div><p class="eyebrow" data-i18n="eyebrow">Self-hosted Loom node</p><h1><span data-i18n="welcome">Welcome to</span> ${name}</h1><p class="domain">${escape(config.publicBaseUrl)}</p><div class="launchers">
${openWeb?`<a class="launch web" href="/web/">${browser}<span data-i18n="webLaunch">Try Loom in your browser</span></a>`:''}
<a class="launch" href="${project}/releases">${download}<span data-i18n="downloadApp">Download the app</span></a>
</div>${localLeaf ? `<div class="version"><a href="/Loom-public.pem" download="Loom-public.pem">Loom-public.pem</a> · <span data-i18n="verifyLeaf">Before import, compare the SHA-256 fingerprint with the operator over a separate trusted channel.</span></div>` : ''}${openWeb?`<div class="version"><span data-i18n="noInstall">No installation needed</span> · Loom Web ${escape(releaseVersion)}</div>`:''}</div><span class="badge"  id="status" data-state="${health}" role="status">${healthLabel}</span></div><aside class="connect"><h2 data-i18n="connectTitle">Connect to this node</h2><img class="qr" src="/node-qr.svg" width="224" height="224" alt="QR code containing this node's public URL and identity fingerprint" data-i18n-alt="nodeQrAlt"><button type="button" class="btn primary" data-copy="${escape(shareUrl)}" data-i18n="copyLink">Copy connection link</button><a class="btn" href="/node-qr.svg" download="loom-node.svg" style="margin-top:10px" data-i18n="downloadQR">Download QR</a><p class="note" data-i18n="scanNote">Scan in Loom → Add server → Scan QR.</p>${identity ? `<details><summary data-i18n="nodeIdentity">Node identity</summary><p class="small-heading" data-i18n="nodeId">Node ID</p><code>${escape(identity.nodeId)}</code><p class="small-heading" data-i18n="fingerprint">Fingerprint</p><code>${escape(identity.fingerprint)}</code><p data-i18n="identityHelp">The client checks this identity against signed discovery before connecting.</p></details>` : ''}</aside></div>
<section class="stats" aria-label="Live node statistics" data-i18n-aria="statsAria"><div class="stat">${glyph("M8 11a4 4 0 1 0 0-8 4 4 0 1 0 0 8ZM1 21v-2a7 5 0 0 1 14 0v2M16 4q6 3 0 6m1 4q6 1 5 7")}<span data-i18n="registeredLabel">Registered users</span><strong id="registered">${status?.usersRegistered ?? '—'}</strong><small data-i18n="registeredHelp">Accounts on this node</small></div><div class="stat">${glyph("M2 12h5l4-9 4 18 3-9h4")}<span data-i18n="connectedLabel">Connected now</span><strong id="connected">${status?.usersConnected ?? '—'}</strong><small data-i18n="connectedHelp">Unique users with a live connection</small></div><div class="stat">${glyph("M12 2a10 10 0 1 1 0 20 10 10 0 1 1 0-20m0 5v5l4 2")}<span data-i18n="uptimeLabel">Uptime</span><strong id="uptime">${status ? uptime(status.uptimeSeconds) : '—'}</strong><small data-i18n="uptimeHelp">Since this process started</small></div></section>
<p class="sample" id="sample" data-sampled-at="${status ? escape(status.sampledAt) : ''}">${status ? `Updated ${escape(status.sampledAt)} · refreshes every 30 seconds` : 'Live status is currently unavailable.'}</p>

<section class="panel chart-card" aria-labelledby="chart-heading"><div class="chart-head"><div><h2 id="chart-heading" data-i18n="chartTitle">Connected users · live trend</h2><p data-i18n="chartSubtitle">Samples collected in this browser every 30 seconds; no historical data is invented.</p></div><span class="chart-metric" id="chart-now">—</span></div><svg class="chart-svg" viewBox="0 0 600 190" role="img" aria-labelledby="chart-heading chart-desc"><desc id="chart-desc" data-i18n="chartDesc">Live connected users over time</desc><line class="guide" x1="38" y1="25" x2="584" y2="25"/><line class="guide" x1="38" y1="94" x2="584" y2="94"/><line class="guide" x1="38" y1="163" x2="584" y2="163"/><text id="chart-max" x="2" y="29">—</text><text x="4" y="167">0</text><polyline id="live-line" class="line" points=""/><circle id="live-dot" class="dot" cx="0" cy="0" r="0"/></svg><p class="chart-empty" id="chart-empty" data-i18n="chartWaiting">Collecting live samples; the trend appears after the next update.</p></section>
<div class="grid"><div>
<section class="panel"><h2 data-i18n="serverTitle">Server information</h2><dl><div class="row"><dt data-i18n="domainLabel">Domain</dt><dd>${domain}</dd></div><div class="row"><dt data-i18n="registrationLabel">Registration</dt><dd data-dynamic="registration" data-value="${config.registrationPolicy}">${registration}</dd></div><div class="row"><dt data-i18n="federationLabel">Federation</dt><dd class="${config.federationMode !== 'disabled' ? 'active' : ''}" data-dynamic="federation" data-value="${escape(config.federationMode)}">${escape(federation)}</dd></div><div class="row"><dt data-i18n="callsLabel">Voice / video calls</dt><dd data-dynamic="calls" data-enabled="${Boolean(config.callsEnabled)}" data-voice="${config.voiceCallsEnabled !== false}" data-video="${config.videoCallsEnabled !== false}">${config.callsEnabled ? `${config.voiceCallsEnabled !== false ? 'Voice enabled' : 'Voice disabled'} · ${config.videoCallsEnabled !== false ? 'Video enabled' : 'Video disabled'}` : 'Disabled'}</dd></div><div class="row"><dt data-i18n="fileLimitLabel">File limit</dt><dd data-dynamic="file-limit" data-value="${mib(config.maxAttachmentBytes - 28)}">${mib(config.maxAttachmentBytes - 28)} before encryption</dd></div><div class="row"><dt data-i18n="encryptedLimitLabel">Encrypted upload limit</dt><dd>${mib(config.maxAttachmentBytes)}</dd></div><div class="row"><dt data-i18n="jurisdictionLabel">Jurisdiction</dt><dd>${escape(config.networkJurisdiction)}</dd></div><div class="row"><dt data-i18n="versionLabel">Server version</dt><dd>${serverVersion}</dd></div></dl></section>
${resources ? `<section class="panel"><h2 data-i18n="resourcesTitle">Process resources</h2><div class="memory"><div><strong id="rss">${mib(resources.processRssBytes)}</strong><span data-i18n="rssLabel">Process memory · RSS</span></div><div><strong id="heap">${mib(resources.processHeapBytes)}</strong><span data-i18n="heapLabel">JavaScript heap used</span></div></div><p class="note" data-i18n="resourcesHelp">Values describe the Loom process, not the entire host.</p></section>` : ''}
</div><div><section class="panel"><h2 data-i18n="aboutTitle">About Loom</h2><div class="stack" aria-label="Implemented technology stack" data-i18n-aria="stackAria"><span><img src="/assets/devicon-flutter.svg" alt="" width="22" height="22"><span data-i18n="flutterClient">Flutter client</span></span><span><img src="/assets/devicon-nodejs.svg" alt="" width="22" height="22"><span data-i18n="nodeServer">Node.js server</span></span></div><p class="client-note" data-i18n="aboutBody">A messenger with more than one delivery path: Internet, local networks and opportunistic Android Nearby. The project includes a Flutter client, a self-hosted federated Node and a terminal manager.</p><p class="note" data-i18n="alphaBody">Public ${releaseChannel}. Nearby delivery depends on compatible devices and an available route; it cannot guarantee offline connectivity. Voice and video calls use live WebRTC connections.</p><div class="links"><a class="btn" href="${project}/tree/main#readme" data-i18n="overviewLink">Project overview ↗</a><a class="btn" href="${project}/blob/main/LICENSE" data-i18n="licenseLink">GNU GPLv3 ↗</a></div></section>
${support ? `<section class="panel giving" aria-labelledby="loom-support">${heart}<h2 id="loom-support" data-i18n="supportTitle">Support Loom development</h2><p class="client-note" data-i18n="supportOptional">Donations support development and testing. They are optional and separate from supporting this node's operator.</p><a class="btn" href="${escape(support.checkout)}" target="_blank" rel="noopener noreferrer" data-i18n="donateCheckout">Donate through NOWPayments ↗</a><div class="support-options">${support.wallets.map(wallet=>`<section class="support-option"><h3>USDT · ${escape(wallet.network)}</h3><code>${escape(wallet.address)}</code><button type="button" data-wallet-copy="${escape(wallet.address)}" data-i18n="copyWallet">Copy address</button></section>`).join('')}</div><p class="note" data-i18n="donationNetworkNote">Verify the network and destination; do not use TRC-20 or an unlisted network.</p></section>` : ''}
${fundingLinks ? `<section class="panel"><h2 data-i18n="operatorSupport">Support this node</h2><div class="links">${fundingLinks}</div></section>` : ''}
<section class="panel"><h2 data-i18n="clientsTitle">Get a client</h2><p class="client-note" data-i18n="clientBody">Available builds and installation instructions are maintained in the project repository.</p><div class="links"><a class="btn" href="${project}/releases" data-i18n="releaseLink">Client releases ↗</a><a class="btn" href="${project}/tree/main/apps/loom" data-i18n="buildLink">Source &amp; build instructions ↗</a></div></section>
</div></div>
</main><footer><span>Loom Node · ${domain}</span><span><a href="${project}" data-i18n="projectLink">Project</a><a href="${telegram}" rel="noopener noreferrer"> ${glyph('M2 11 22 3l-4 18-7-6 6-7-9 5Z')}<span data-i18n="telegramLink">Telegram ↗</span></a><a href="/.well-known/loom/server" data-i18n="discoveryLink">Discovery</a><a href="/api/v1/server/status" data-i18n="jsonLink">Status JSON</a></span></footer></div></body></html>`;
}




export function landingPage(response: ServerResponse, config: LoomNodeConfig, status?: PublicNodeStatus, shareUrl?: string,
 identity?: { nodeId: string; fingerprint: string }, localLeaf = false): void {
  const body = renderLandingPage(config, status, shareUrl, identity, localLeaf);
  response.writeHead(200, {'content-type':'text/html; charset=utf-8','content-length':String(Buffer.byteLength(body)),
    'cache-control':'no-store','content-security-policy':"default-src 'none'; style-src 'unsafe-inline'; script-src 'self'; connect-src 'self'; img-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'",
    'x-content-type-options':'nosniff','x-frame-options':'DENY'});
  response.end(body);
}
