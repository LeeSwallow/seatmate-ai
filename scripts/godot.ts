// Godot 버전(godot/)을 어느 OS에서나 같은 명령으로 다룬다. 저장소 맨 위에서:
//   node scripts/godot.ts setup [--templates]      Godot 4.8을 받는다. --templates는 설치 파일을 만들 때 필요하다(1GB 넘음)
//   node scripts/godot.ts run [app|모듈] [--screen 0]
//   node scripts/godot.ts check [app|모듈]         켜서 6초 뒤 스스로 끄고 오류를 센다
//   node scripts/godot.ts import
//   node scripts/godot.ts test [모듈...]           이름 검사와 모듈 시험을 나란히 돌린다
//   node scripts/godot.ts export <mac|windows|android>...
// Godot은 GODOT 환경 변수, godot/tools/godot/4.8-stable, PATH, C:\Applications 순서로 찾는다.
import { spawn, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { createReadStream, createWriteStream, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { availableParallelism, tmpdir } from 'node:os';
import { delimiter, join } from 'node:path';
import { Readable } from 'node:stream';
import { pipeline } from 'node:stream/promises';

export const VERSION = '4.8';
const ROOT = join(import.meta.dirname, '..');
const PROJECT = join(ROOT, 'godot');
const HOME = join(PROJECT, 'tools/godot', `${VERSION}-stable`);
const RELEASE = `https://github.com/godotengine/godot/releases/download/${VERSION}-stable`;
const BROKEN = /SCRIPT ERROR|Parse Error|Failed to load script/;
const WINDOWED = ['look']; // 진짜로 그려야 하는 시험. 창이 잠깐 뜬다

// OS마다 다른 것은 이 표에만 둔다
export interface Desktop {
  zip: (arch: string) => string;
  exe: (arch: string) => string; // 압축을 푼 폴더에서 실행 파일의 자리
  data: string; // Godot이 user://를 두는 곳을 정하는 환경 변수
}
export const DESKTOPS: Partial<Record<NodeJS.Platform, Desktop>> = {
  darwin: { zip: (a) => `macos.${a === 'arm64' ? 'arm64' : 'x86_64'}.zip`, exe: () => 'Godot.app/Contents/MacOS/Godot', data: 'HOME' },
  win32: { zip: (a) => `win${a === 'arm64' ? '64_arm64' : '64'}.exe.zip`, exe: (a) => `Godot_v${VERSION}-stable_win64${a === 'arm64' ? '_arm64' : ''}_console.exe`, data: 'APPDATA' },
  linux: { zip: (a) => `linux.${a === 'arm64' ? 'arm64' : 'x86_64'}.zip`, exe: (a) => `Godot_v${VERSION}-stable_linux.${a === 'arm64' ? 'arm64' : 'x86_64'}`, data: 'XDG_DATA_HOME' },
};
const desktop = (): Desktop => DESKTOPS[process.platform] ?? fail(`이 OS(${process.platform})에서는 쓸 수 없다.`);

function fail(why: string): never {
  console.error(why);
  process.exit(2);
}

function findGodot(): string {
  const names = process.platform === 'win32' ? ['godot.exe', 'godot4.exe'] : ['godot', 'godot4'];
  const places = [
    process.env.GODOT,
    join(HOME, desktop().exe(process.arch)),
    ...(process.env.PATH ?? '').split(delimiter).flatMap((dir) => names.map((name) => join(dir, name))),
    ...(process.platform === 'win32' && existsSync('C:/Applications')
      ? readdirSync('C:/Applications').filter((d) => d.startsWith(`Godot_v${VERSION}`)).map((d) => join('C:/Applications', d, desktop().exe(process.arch)))
      : []),
  ];
  const other: string[] = [];
  for (const place of places) {
    if (!place || !existsSync(place)) continue;
    const version = spawnSync(place, ['--version'], { encoding: 'utf8' }).stdout?.trim() ?? '';
    if (version.startsWith(`${VERSION}.`)) return place;
    other.push(`${place} (${version})`);
  }
  return fail(`Godot ${VERSION}을 찾지 못했다. 'node scripts/godot.ts setup'으로 받거나 GODOT 환경 변수에 실행 파일의 자리를 적는다.${other.length ? `\n다른 판만 있다: ${other.join(', ')}` : ''}`);
}

interface Done { code: number; log: string }
function godot(exe: string, args: string[], env: NodeJS.ProcessEnv = {}, show = false): Promise<Done> {
  return new Promise((done) => {
    const child = spawn(exe, ['--path', PROJECT, ...args], { env: { ...process.env, ...env }, stdio: show ? 'inherit' : 'pipe' });
    let log = '';
    child.stdout?.on('data', (d) => (log += d));
    child.stderr?.on('data', (d) => (log += d));
    child.on('error', (e) => done({ code: 1, log: `${log}${e.message}` }));
    child.on('close', (code) => done({ code: code ?? 1, log }));
  });
}

async function bringAssets(exe: string, always = false): Promise<void> {
  if (!always && existsSync(join(PROJECT, '.godot/imported'))) return;
  console.log('에셋을 가져온다. 처음에는 몇 분 걸린다.');
  const { code, log } = await godot(exe, ['--headless', '--import']);
  if (code) fail(`가져오기가 실패했다(${code}).\n${log.slice(-2000)}`);
}

const scene = (what: string): string[] => {
  if (what === 'app') return [];
  if (!existsSync(join(PROJECT, 'modules', what, 'demo.tscn'))) fail(`시연 화면이 없다: ${what}`);
  return [`res://modules/${what}/demo.tscn`];
};

const APP = ['names', 'host', 'press']; // 모듈이 아니라 본 앱의 시험. app/tests/<이름>.gd

// 시험은 저마다 빈 사용자 폴더를 쓴다. 같이 쓰면 서로의 저장 파일을 덮어쓴다
async function test(exe: string, only: string[]): Promise<boolean> {
  await bringAssets(exe);
  const all = readdirSync(join(PROJECT, 'modules')).filter((m) => existsSync(join(PROJECT, 'modules', m, 'tests/run.gd')));
  const wrong = only.filter((m) => !all.includes(m) && !APP.includes(m));
  if (wrong.length) fail(`시험이 없는 모듈: ${wrong.join(', ')}\n있는 것: ${APP.join(', ')}, ${all.join(', ')}`);
  const jobs = [...APP, ...all].filter((m) => !only.length || only.includes(m));
  const base = mkdtempSync(join(tmpdir(), 'seatmate-test-'));
  const failed: string[] = [];
  const next = async (): Promise<void> => {
    for (let job = jobs.shift(); job; job = jobs.shift()) {
      const home = join(base, job);
      mkdirSync(home);
      const begun = Date.now();
      const script = APP.includes(job) ? `res://app/tests/${job}.gd` : `res://modules/${job}/tests/run.gd`;
      const { code, log } = await godot(exe, [...(WINDOWED.includes(job) ? ['--audio-driver', 'Dummy'] : ['--headless']), '-s', script], { [desktop().data]: home });
      const broken = BROKEN.test(log) && code === 0 && job !== 'diagnostics'; // diagnostics는 일부러 틀린 것을 넣어 본다
      // 앱이 시험 도중에 스스로 꺼지면 0으로 끝난다. 틀린 줄이 있거나 끝까지 가지 못했으면 통과가 아니다
      const cut = code === 0 && (/^\s*틀림:/m.test(log) || (['host', 'press'].includes(job) && !/개 중 0개 틀림/.test(log)));
      const last = log.trimEnd().split('\n').at(-1) ?? '';
      const note = log.trimEnd().split('\n').filter((l) => /\d+\s*개|통과 \d|확인 \d/.test(l)).at(-1) ?? last;
      console.log(`${code || broken || cut ? '틀림' : '통과'}  ${job.padEnd(12)} ${((Date.now() - begun) / 1000).toFixed(1)}초  ${note.trim()}`);
      if (code || broken || cut) {
        failed.push(job);
        console.log(log.split('\n').filter((l) => /^\s*(틀림|실패)|SCRIPT ERROR|Parse Error|Failed to load script/.test(l)).slice(0, 30).map((l) => `      ${l.trim()}`).join('\n'));
      }
    }
  };
  await Promise.all(Array.from({ length: Math.max(2, Math.floor(availableParallelism() / 2)) }, next));
  rmSync(base, { recursive: true, force: true });
  console.log(failed.length ? `틀린 묶음: ${failed.join(', ')}` : '모두 통과');
  return !failed.length;
}

async function check(exe: string, what: string): Promise<boolean> {
  await bringAssets(exe);
  const { code, log } = await godot(exe, [...scene(what), '--audio-driver', 'Dummy', '--quit-after', '360']);
  const bad = log.split('\n').filter((l) => BROKEN.test(l));
  console.log(`${what} 끝난 값 ${code}, 스크립트 오류 ${bad.length}`);
  for (const line of bad.slice(0, 5)) console.log(`  ${line}`);
  return code === 0 && !bad.length;
}

async function download(name: string, folder: string): Promise<string> {
  const file = `Godot_v${VERSION}-stable_${name}`;
  const to = join(folder, file);
  const get = async (url: string): Promise<Response> => {
    const r = await fetch(url);
    return r.ok ? r : fail(`받지 못했다(${r.status}): ${url}`);
  };
  const sums = await (await get(`${RELEASE}/SHA512-SUMS.txt`)).text();
  const want = sums.split('\n').find((l) => l.trim().endsWith(file))?.split(/\s+/)[0] ?? fail(`확인할 값이 없다: ${file}`);
  console.log(`받는다: ${file}`);
  await pipeline(Readable.fromWeb((await get(`${RELEASE}/${file}`)).body as import('node:stream/web').ReadableStream), createWriteStream(to));
  const hash = createHash('sha512');
  await pipeline(createReadStream(to), hash);
  if (hash.digest('hex') !== want) fail(`받은 파일이 공식 값과 다르다: ${file}`);
  return to;
}

const unzip = (zip: string, to: string): void => {
  mkdirSync(to, { recursive: true });
  // tar는 macOS와 Windows 10부터 들어 있고 zip도 푼다. Linux의 tar는 풀지 못해 unzip을 쓴다
  const r = process.platform === 'linux' ? spawnSync('unzip', ['-qo', zip, '-d', to]) : spawnSync('tar', ['-xf', zip, '-C', to]);
  if (r.status) fail(`압축을 풀지 못했다: ${zip}\n${r.stderr}`);
};

// _sc_ 파일이 있으면 Godot 편집기가 설정과 틀을 이 폴더에 둔다. 컴퓨터에 있던 다른 Godot은 건드리지 않는다
async function setup(templates: boolean): Promise<void> {
  const work = mkdtempSync(join(tmpdir(), 'seatmate-godot-'));
  if (!existsSync(join(HOME, desktop().exe(process.arch)))) unzip(await download(desktop().zip(process.arch), work), HOME);
  if (!existsSync(join(HOME, '_sc_'))) writeFileSync(join(HOME, '_sc_'), '');
  const at = join(HOME, 'editor_data/export_templates');
  if (templates && !existsSync(join(at, `${VERSION}.stable`))) {
    const from = join(work, 'templates');
    unzip(await download('export_templates.tpz', work), from);
    mkdirSync(at, { recursive: true });
    const { cpSync } = await import('node:fs');
    cpSync(join(from, 'templates'), join(at, `${VERSION}.stable`), { recursive: true });
  }
  rmSync(work, { recursive: true, force: true });
  console.log(`준비됐다: ${findGodot()}`);
}

async function main(): Promise<void> {
  const [what = 'run', ...rest] = process.argv.slice(2);
  if (what === 'setup') return setup(rest.includes('--templates'));
  const exe = findGodot();
  const at = rest.indexOf('--screen');
  const screen = at >= 0 ? rest.splice(at, 2) : [];
  if (what === 'import') await bringAssets(exe, true);
  else if (what === 'test') process.exitCode = (await test(exe, rest)) ? 0 : 1;
  else if (what === 'check') process.exitCode = (await check(exe, rest[0] ?? 'app')) ? 0 : 1;
  else if (what === 'run') {
    await bringAssets(exe);
    process.exitCode = (await godot(exe, [...screen, ...scene(rest[0] ?? 'app')], {}, true)).code;
  } else if (what === 'export') {
    const { exportAll } = await import('./godot-export.ts');
    await bringAssets(exe);
    process.exitCode = (await exportAll(exe, PROJECT, rest)) ? 0 : 1;
  } else fail(readFileSync(import.meta.filename, 'utf8').split('\n').filter((l) => l.startsWith('//')).slice(0, 9).join('\n'));
}

if (process.argv[1] === import.meta.filename) await main();
