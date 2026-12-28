// Run from any directory with Node and ImageMagick 6 installed.
const {execFileSync} = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
process.chdir(path.join(__dirname, '..'));
const brand = 'assets/brand';
const source = brand + '/png/loom-app-icon-1024.png';
execFileSync("convert",[brand+"/loom-launcher-color.svg","-alpha","off","-strip","-depth","8",source]);
const design = 'packages/loom_design/assets/branding';
const res = 'apps/loom/android/app/src/main/res';
function render(target, size, ...options) {
  fs.mkdirSync(path.dirname(target), {recursive: true});
  execFileSync('convert', [source, ...options, '-resize', size+'x'+size, '-strip', '-depth', '8', target]);
}
for (const target of ['icon.png', brand+'/loom-logo.png', brand+'/loom-app-icon.png', design+'/loom_launcher.png']) {
  fs.copyFileSync(source, target);
}
for (const size of [16,32,48,64,128,256,512,1024]) {
  render(brand+'/loom-launcher-color-'+size+'.png', size);
  if (size <= 48) render(brand+'/png/favicon-'+size+'.png', size);
}
render('services/loom_server/src/http/assets/loom-logo.png', 256);
for (const suffix of ['', '_light']) render(design+'/loom_logo'+suffix+'.png',512);
const ico = brand+'/loom-windows.ico';
execFileSync('convert', [source, '-define', 'icon:auto-resize=256,128,64,48,32,16', ico]);
for (const app of ['apps/loom', 'apps/loom_node_ui']) {
  fs.copyFileSync(ico, app+'/windows/runner/resources/app_icon.ico');
  for (const os of ['ios', 'macos']) {
    const dir = app+'/'+os+'/Runner/Assets.xcassets/AppIcon.appiconset/';
    if (!fs.existsSync(dir)) continue;
    for (const item of JSON.parse(fs.readFileSync(dir+'Contents.json')).images) {
      if (item.filename) render(dir+item.filename, Math.round(parseFloat(item.size)*parseFloat(item.scale)));
    }
  }
}
for (const [density,size] of Object.entries({mdpi:48,hdpi:72,xhdpi:96,xxhdpi:144,xxxhdpi:192})) {
  render(res+'/mipmap-'+density+'/ic_launcher.png',size);
}
const drawable = res+'/drawable-xxxhdpi/';
render(drawable+'ic_launcher_foreground.png',432,'-gravity','center','-background','#009ECC','-extent','1280x1280');
const mask = ['-colorspace','Gray','-threshold','79%','-alpha','copy','-channel','RGB','-evaluate','set','100%','+channel'];
render(drawable+'ic_launcher_monochrome.png',432,'-gravity','center','-background','#009ECC','-extent','1280x1280',...mask);
render(drawable+'ic_stat_message.png',96,...mask,'-trim','+repage','-gravity','center','-background','none','-extent','720x720');
for (const [suffix,size] of [['',168],['@2x',336],['@3x',504]]) {
  render('apps/loom/ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage'+suffix+'.png',size);
}
for(const [name,size] of [['icon-192',192],['icon-512',512],['favicon-32',32],['apple-touch-icon',180]]) {
  render('services/loom_server/web/public/brand/'+name+'.png',size);
}
