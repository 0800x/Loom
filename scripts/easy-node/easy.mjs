import { networkInterfaces, tmpdir, homedir } from 'node:os';
import { join, resolve } from 'node:path';
import { rmSync, mkdirSync, existsSync, readFileSync, readdirSync, renameSync, writeFileSync, mkdtempSync } from 'node:fs';
import { X509Certificate, createPrivateKey } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { createInterface } from 'node:readline/promises';
import { get } from 'node:https';
import { fileURLToPath } from 'node:url';
import { createDefaultConfig,validateConfig } from './src/config/config.ts';
import { LoomNodeServer } from './src/bootstrap/server.ts';
import { attachV2DeliveryService } from './src/delivery/attach_v2_delivery.ts';
import { RegistrationApprovalStore } from './src/registration/approval_store.ts';
import { serverVersion } from './src/build_info.ts';

const win = process.platform==='win32';
const test = process.argv[2]==='--self-test';
const bundle = fileURLToPath(new URL('.', import.meta.url));
const portable = win && existsSync(join(bundle,'PORTABLE.txt'));
const root = test ? mkdtempSync(join(tmpdir(),'loom-smoke-')) :
  win ? join(portable ? bundle : process.env.LOCALAPPDATA,'LoomNodeData') : join(homedir(),'.local','share','loom-node-easy');
const tlsPath=join(root,'tls');
const settings=join(root,'address.txt');
const cli=createInterface({input:process.stdin,output:process.stdout});
const privateIP=ip=>/^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.)/.test(ip);
const candidates=test?[]:Object.values(networkInterfaces()).flat().filter(a=>a.family==='IPv4'&&privateIP(a.address)).map(a=>a.address);
const file=name=>readFileSync(join(tlsPath,name));
const windowed=win && process.argv[2]==='--window';
const ask=async (label,mode='input')=>{
 if(windowed)console.log('@loom:'+mode+':'+label.trim());
 return (await cli.question(windowed?'':label)).trim();
};

async function run(){
 process.umask(0o077);
 mkdirSync(root,{recursive:true,mode:0o700});
 console.log('\n  LOOM   /   HOME NODE   '+serverVersion+'     •     Private LAN\n');
 if(!existsSync(settings)){
  if(readdirSync(root).length)throw Error('Address missing. Restore your saved address.txt before starting.');
  if(!test && !candidates.length)throw Error('Connect to a private IPv4 LAN, then reopen Loom Node.');
  candidates.forEach((ip,i)=>console.log('  '+(i+1)+'   '+ip));
  let ip=test?'127.0.0.1':undefined;
  let dns=test?'loom.home.arpa':'';
  while(!ip){
    const value=(await ask('Choose LAN IP or number, optionally followed by DNS (1 loom.home.arpa) [1]  ','address')||'1').toLowerCase();
    const [choice,name='',extra]=value.split(/\s+/);
    if(extra||name&&(name.length>253||!name.includes('.')||!/[.][a-z][^.]*$/.test(name)||!name.split('.').every(p=>/^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$/.test(p)))){
      console.log('Use a full local DNS name without protocol, port or wildcard.');continue;
    }
    ip=candidates.includes(choice)?choice:candidates[Number(choice)-1];
    dns=name;
    if(!ip)console.log('Choose a listed private IPv4 address.');
  }
  writeFileSync(settings,ip+(dns?' '+dns:'')+'\n',{flag:'wx',mode:0o600});
 }
 const [host,dns='']=readFileSync(settings,'utf8').trim().split(/\s+/);
 if(!test&&!candidates.includes(host))throw Error('Restore the original LAN address '+host+' on this computer. Data has not been reset.');
 if(!existsSync(tlsPath)||process.argv.includes('--renew')){
  if(!existsSync(tlsPath)&&existsSync(join(root,'data')))throw Error('Restore the TLS directory from backup.');
  if(existsSync(tlsPath)&&await ask('All clients will need to import the new certificate. Type RENEW  ')!=='RENEW')return;
  const temp=mkdtempSync(join(root,'issue-'));
  execFileSync(fileURLToPath(new URL(win?'./issue.exe':'./issue',import.meta.url)),dns?[host,dns]:[host],{cwd:temp});
  const old=join(root,'previous-'+Date.now());
  if(existsSync(tlsPath))renameSync(tlsPath,old);
  try{renameSync(temp,tlsPath);}catch(err){if(existsSync(old))renameSync(old,tlsPath);throw err;}
 }
 const cert=file('Loom-public.pem'),key=file('private.pem'),leaf=new X509Certificate(cert);
 if(leaf.ca||(dns&&!leaf.checkHost(dns,{wildcards:false}))||!leaf.checkIP(host)||!leaf.checkPrivateKey(createPrivateKey(key)))throw Error('Invalid local TLS certificate or key.');
 if(Date.now()<Date.parse(leaf.validFrom)||Date.now()>=Date.parse(leaf.validTo))throw Error('Check the clock or use Renew certificate.');
 const port=test?17483:7483;
 const domain=(dns||host)+':'+port;
 const data=resolve(root,'data');
 const webFile=join(root,'web-enabled.txt');
 const supportFile=join(root,'project-support.txt');
 const showProjectSupport=existsSync(supportFile)?readFileSync(supportFile,'utf8').trim()==='true':process.env.LOOM_SHOW_PROJECT_SUPPORT==='true';
 const saveWeb=enabled=>{
   writeFileSync(webFile+'.tmp',enabled?'true\n':'false\n',{mode:0o600});
   renameSync(webFile+'.tmp',webFile);
 };
 const option=process.argv[2];
 if(option==='--web-on'||option==='--web-off')saveWeb(option==='--web-on');
 const webEnabled=test||(existsSync(webFile)?readFileSync(webFile,'utf8').trim()==='true':process.env.LOOM_WEB_ENABLED==='true');
 // Do not pick up a production store or secrets from the parent terminal.
 for(const k of Object.keys(process.env))if(k.startsWith('LOOM_'))delete process.env[k];
 const limitFile=join(root,'upload-mib.txt');
 const limit=existsSync(limitFile)?Number(readFileSync(limitFile,'utf8').trim()):100;
 if(!Number.isInteger(limit)||limit<1||limit>2048)throw Error('Set upload-mib.txt to 1 through 2048');
 const config={...createDefaultConfig(),showProjectSupport,webEnabled,maxAttachmentBytes:limit*1048576,publicDomain:domain,publicBaseUrl:'https://'+domain,listenHost:host,listenPort:port,dataDirectory:data,attachmentsDirectory:join(data,'attachments')};
 validateConfig(config);
 mkdirSync(data,{recursive:true,mode:0o700});
 const approvals=RegistrationApprovalStore.sqliteStore(data);
 const node=new LoomNodeServer(config,undefined,undefined,approvals,undefined,undefined,undefined,undefined,{cert,key});
 await attachV2DeliveryService(node,config);
 await node.listen();
 const share=join(root,'Loom-public.pem');
 // Share this file alone. The key stays in the private TLS directory.
 const copy=join(root,'.public-'+Date.now());
 writeFileSync(copy,cert,{mode:0o600,flag:'wx'});renameSync(copy,share);
 if(dns)console.log('  Local DNS must map '+dns+' to '+host+' on client devices.');
 const info=()=>console.log('\n  Online   '+config.publicBaseUrl+'\n  Data     '+root+'\n  Public   '+config.publicBaseUrl+'/Loom-public.pem\n  Share    '+share+'\n  SHA256   '+leaf.fingerprint256+'\n  Expires  '+leaf.validTo+'\n\n  Import ONLY Loom-public.pem in Loom. Verify the fingerprint separately.');
 const webInfo=()=>console.log('  Loom Web   '+(config.webEnabled?config.publicBaseUrl+'/web/':'Off')+'    [W] Change');
 info();webInfo();
 if(test){
  // A certificate sent by this server is not itself a trust anchor.
  await new Promise((ok,fail)=>get('https://'+host+':'+port+'/Loom-public.pem',
   {ca:[],rejectUnauthorized:true,agent:false,timeout:5000},r=>{
    r.resume();fail(Error('Untrusted local TLS accepted'));
   }).on('timeout',()=>fail(Error('TLS timeout'))).on('error',e=>{
    if(e.code==='DEPTH_ZERO_SELF_SIGNED_CERT')ok();else fail(e);
   }));
  await new Promise((ok,fail)=>get('https://'+host+':'+port+'/Loom-public.pem',{ca:cert,timeout:5000},r=>{
   let text='';r.on('data',d=>text+=d);r.on('end',()=>{
    if(r.statusCode===200 && r.headers['cache-control']==='no-store' &&
       text.trim()===leaf.toString().trim() && !text.includes('PRIVATE KEY'))ok();
    else fail(Error('Public certificate mismatch'));
   });
  }).on('timeout',()=>fail(Error('Certificate timeout'))).on('error',fail));
  await new Promise((ok,fail)=>get('https://'+host+':'+port+'/web/',{ca:cert,timeout:5000,servername:dns||undefined},r=>{
   let text='';r.on('data',d=>text+=d);r.on('end',()=>r.statusCode===200&&text.includes('/web/assets/')?ok():fail(Error('Web bundle missing')));
  }).on('timeout',()=>fail(Error('Web timeout'))).on('error',fail));
  if((await node.federationRouting.listUsers()).length!==0)throw Error("Non-empty test store");
  await new Promise((ok,fail)=>get('https://'+host+':'+port+'/healthz',{ca:cert,timeout:5000,servername:dns||undefined},r=>{
   let text='';r.on('data',d=>text+=d);r.on('end',()=>r.statusCode===200&&text.trim()==='ok'?ok():fail(Error('Health check failed')));
  }).on('timeout',()=>fail(Error('Timeout'))).on('error',fail));
  await node.close();return;
 }
 let closing=false;
 async function close(){if(closing)return;closing=true;cli.close();await node.close();process.exit(0);}
 cli.on('SIGINT',()=>void close());
 if(windowed)cli.once('close',()=>void close());
 process.on('SIGTERM',()=>void close());
 console.log('\n  P  Pending    U  Users and uploads    L  Limit    I  Info    Q  Stop\n');
 for(;;){
  const cmd=(await ask(windowed?'Choose an action above.':'[I] Overview   [P] Requests   [U] Users   [L] Limit   [W] Web   [D] Donations   [Q] Stop  > ','menu')).toLowerCase();
  if(!cmd)continue;
  if(cmd==='q'){await close();return;}
  if(cmd==='i'){info();webInfo();continue;}
  if(cmd==='d'){
   const answer=(await ask('Show project donations on the landing page? Type ON or OFF: ')).toLowerCase();
   if(answer==='on'||answer==='off'){
    writeFileSync(supportFile+'.tmp',answer==='on'?'true\n':'false\n',{mode:0o600});
    renameSync(supportFile+'.tmp',supportFile);
    config.showProjectSupport=answer==='on';
    console.log('Project donations: '+answer);
   }
   continue;
  }
  if(cmd==='w'){
   webInfo();
   const answer=(await ask('Serve Loom Web on this node? Type ON or OFF, Enter to cancel: ')).toLowerCase();
   if(answer==='on'||answer==='off'){
    saveWeb(answer==='on');
    config.webEnabled=answer==='on';
    webInfo();
    if(!config.webEnabled)console.log('Existing browser sessions remain signed in. Revoke devices separately.');
   }
   continue;
  }
  if(cmd==='u'){
   const users=await node.federationRouting.listUsers(500);
   console.table(users.map(u=>({user:'@'+u.username,devices:u.deviceCount,files:u.uploadedFiles,uploadedMiB:(u.uploadedBytes/1048576).toFixed(2)})));
   console.log('Latest 500 accounts. Uploads since upgrade, not disk usage.');
   continue;
  }
  if(cmd==='l'){
   const input=await ask('Active limit '+limit+' MiB. New limit 1–2048 MiB, Enter to cancel: ');
   if(!input)continue;
   if(!/^[1-9][0-9]{0,3}$/.test(input)||Number(input)>2048){console.log('Invalid limit.');continue;}
   writeFileSync(limitFile+'.tmp',input+'\n',{mode:0o600});
   renameSync(limitFile+'.tmp',limitFile);
   console.log('Saved. Restart the server to apply.');
   continue;
  }
  if(cmd!=='p'){console.log('P   Pending     U   Users     L   Upload limit     I   Info     Q   Stop');continue;}
  const rows=await approvals.list();
  if(!rows.length){console.log('No pending registrations.');continue;}
  rows.forEach((r,i)=>console.log((i+1)+'   @'+r.username+'   '+r.identityFingerprint));
  const choice=await ask('Approve or reject by number (a 1 / r 1), Enter to cancel  ');
  const match=/^([ar]) ([1-9][0-9]*)$/.exec(choice);
  if(!match){if(choice)console.log('Use a 1 to approve or r 1 to reject.');continue;}
  const row=rows[Number(match[2])-1];
  if(!row){console.log('No request at that number. Refresh the list.');continue;}
  try{
   if(match[1]==='a')await approvals.approve(row.requestId,domain);
   else await approvals.reject(row.requestId);
   console.log('Registration updated.');
  }catch{console.log('Request changed or no longer available. Press P to refresh.');}
 }
}
try{await run();cli.close();if(test){rmSync(root,{recursive:true,force:true});process.exit(0)};}
catch(error){console.error('Loom Node:',error.code==='EADDRINUSE'?'Port already in use. Close the other instance first.':error.message);if(!test&&process.stdin.isTTY)await ask('Press Enter to exit. ');process.exit(1);}
