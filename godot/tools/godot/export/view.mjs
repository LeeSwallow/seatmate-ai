// 캔버스로 그리던 창밖 그림(src/stage/campus-view.ts)을 PNG로 굽는다. 설치된 크롬을 화면 없이 띄워 그린다.
//   node view.mjs <웹 앱 폴더> <godot 폴더> <임시 폴더>
import { readFileSync, writeFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { spawnSync } from 'node:child_process';
import { join } from 'node:path';
const [web, godot, temp] = process.argv.slice(2);
const code = stripTypeScriptTypes(readFileSync(join(web, 'src/stage/campus-view.ts'), 'utf8')).replace(/^export /gm, '');
const page = join(temp, 'campus-view.html');
writeFileSync(page, `<body><script>${code}
const out = {};
for (const layer of [0, 1]) {
  const [body, lights] = [0, 1].map(() => Object.assign(document.createElement('canvas'), { width: 2048, height: 512 }));
  const [b, l] = [body.getContext('2d'), lights.getContext('2d')];
  b.fillStyle = '#fff';
  campusView(layer, b, l);
  out['campus_' + layer + '_body'] = body.toDataURL();
  out['campus_' + layer + '_lights'] = lights.toDataURL();
}
document.body.textContent = JSON.stringify(out);
</script>`);
const chrome = 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const run = spawnSync(chrome, ['--headless=new', '--disable-gpu', `--user-data-dir=${join(temp, 'chrome-view')}`, '--dump-dom', `file:///${page.replaceAll('\\', '/')}`], { encoding: 'utf8', maxBuffer: 1 << 28 });
const json = run.stdout.slice(run.stdout.indexOf('{"campus'), run.stdout.lastIndexOf('}') + 1);
for (const [name, url] of Object.entries(JSON.parse(json))) {
  writeFileSync(join(godot, 'assets/stage', `${name}.png`), Buffer.from(url.split(',')[1], 'base64'));
  console.log(name);
}
