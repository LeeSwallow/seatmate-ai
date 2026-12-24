// 설치 파일을 만든다. 결과는 godot/export/에 놓이고 저장소에는 올라가지 않는다.
//   node scripts/godot.ts export mac        → SeatMate-<판>-mac.dmg      (macOS에서만. 다른 OS에서는 .zip)
//   node scripts/godot.ts export windows    → SeatMate-<판>-windows-setup.exe (makensis가 있어야 한다)와 그대로 켜는 .zip
//   node scripts/godot.ts export android    → SeatMate-<판>-android.apk  (Android SDK와 JDK 17 이상)
// 스토어에 올릴 서명은 환경 변수로 준다. 열쇠는 저장소에 두지 않는다.
//   Android: GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER, _PASSWORD. 없으면 시험용 열쇠로 서명한다
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync, symlinkSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { dirname, join } from 'node:path';

export type Target = 'mac' | 'windows' | 'android';
export const TARGETS: Target[] = ['mac', 'windows', 'android'];

// export_presets.cfg가 판의 기준이다. 세 곳의 판이 다르면 만들지 않는다
export function versionOf(presets: string): string {
  const found = ['application/short_version', 'application/product_version', 'version/name'].map((key) => presets.match(new RegExp(`^${key}="(\\d+\\.\\d+\\.\\d+)`, 'm'))?.[1]);
  if (!found[0] || new Set(found).size !== 1) throw new Error(`export_presets.cfg의 판이 서로 다르다: ${found.join(', ')}`);
  return found[0];
}

// Godot 편집기 설정(.tres)에서 한 줄을 바꾸거나 더한다
export function withSetting(text: string, key: string, value: string): string {
  const line = `${key} = ${JSON.stringify(value)}`;
  const at = new RegExp(`^${key.replaceAll('/', '\\/')} = .*$`, 'm');
  return at.test(text) ? text.replace(at, () => line) : `${text.trimEnd()}\n${line}\n`;
}

const run = (program: string, args: string[], env: NodeJS.ProcessEnv = {}) => {
  const r = spawnSync(program, args, { encoding: 'utf8', env: { ...process.env, ...env }, maxBuffer: 1 << 28 });
  return { code: r.status ?? 1, log: `${r.stdout ?? ''}${r.stderr ?? ''}${r.error?.message ?? ''}` };
};

function androidTools(): { sdk: string; java: string } {
  const sdk = [process.env.ANDROID_HOME, process.env.ANDROID_SDK_ROOT, join(homedir(), 'Library/Android/sdk'), '/opt/homebrew/share/android-commandlinetools', join(homedir(), 'Android/Sdk'), join(process.env.LOCALAPPDATA ?? '', 'Android/Sdk')]
    .find((p) => p && existsSync(join(p, 'build-tools')) && existsSync(join(p, 'platform-tools')));
  if (!sdk) throw new Error('Android SDK(build-tools, platform-tools)를 찾지 못했다. ANDROID_HOME에 자리를 적는다.');
  const mac = process.platform === 'darwin' ? run('/usr/libexec/java_home', ['-v', '17+']).log.trim().split('\n')[0] : '';
  const java = [process.env.JAVA_HOME, mac].find((p) => p && existsSync(join(p, 'bin', process.platform === 'win32' ? 'java.exe' : 'java')));
  if (!java) throw new Error('JDK 17 이상을 찾지 못했다. JAVA_HOME에 자리를 적는다.');
  return { sdk, java };
}

// 이 저장소의 Godot만 쓰는 설정 폴더(_sc_)에 적는다. 컴퓨터에 있던 Godot의 설정은 건드리지 않는다
function tellEditor(exe: string, tools: { sdk: string; java: string }): string {
  let home = dirname(exe);
  while (!existsSync(join(home, '_sc_'))) {
    if (dirname(home) === home) throw new Error("Android는 'node scripts/godot.ts setup --templates'로 받은 Godot으로만 만든다. 다른 Godot의 설정을 바꾸지 않기 위해서다.");
    home = dirname(home);
  }
  const data = join(home, 'editor_data');
  const file = join(data, readdirSync(data).find((f) => /^editor_settings-.*\.tres$/.test(f)) ?? 'editor_settings-4.8.tres');
  let text = existsSync(file) ? readFileSync(file, 'utf8') : '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n';
  text = withSetting(withSetting(text, 'export/android/android_sdk_path', tools.sdk), 'export/android/java_sdk_path', tools.java);
  writeFileSync(file, text);
  return data;
}

function debugKey(data: string, java: string): NodeJS.ProcessEnv {
  if (process.env.GODOT_ANDROID_KEYSTORE_RELEASE_PATH) return {};
  const path = join(data, 'keystores/debug.keystore');
  if (!existsSync(path)) {
    mkdirSync(dirname(path), { recursive: true });
    const made = run(join(java, 'bin/keytool'), ['-genkeypair', '-keyalg', 'RSA', '-keysize', '2048', '-alias', 'androiddebugkey', '-keypass', 'android', '-storepass', 'android', '-keystore', path, '-dname', 'CN=Android Debug,O=Android,C=US', '-validity', '9999']);
    if (made.code) throw new Error(`시험용 열쇠를 만들지 못했다.\n${made.log}`);
  }
  console.log('  Android: 시험용 열쇠로 서명한다. 직접 깔 수는 있지만 스토어에는 올릴 수 없다.');
  return { GODOT_ANDROID_KEYSTORE_RELEASE_PATH: path, GODOT_ANDROID_KEYSTORE_RELEASE_USER: 'androiddebugkey', GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD: 'android' };
}

// 이유는 ERROR 다음 줄에 적힌다. 진행 표시만 빼고 그 뒤를 모두 보여 준다
export function reason(log: string): string {
  const lines = log.replace(/\x1b\[[0-9;]*m/g, '').split('\n').filter((l) => l.trim() && !/^\[ *(\d+%|DONE) *\]|^\s+at: /.test(l));
  const at = lines.findIndex((l) => /ERROR/.test(l));
  return (at < 0 ? lines.slice(-15) : lines.slice(at, at + 15)).join('\n');
}

// 열면 앱과 '응용 프로그램' 바로 가기가 나란히 있는 dmg. 끌어다 놓으면 설치된다
function diskImage(app: string, stage: string, to: string): void {
  symlinkSync('/Applications', join(stage, 'Applications'));
  const made = run('hdiutil', ['create', '-quiet', '-volname', 'SeatMate', '-srcfolder', stage, '-fs', 'HFS+', '-format', 'ULMO', '-ov', to]);
  if (made.code || run('codesign', ['--verify', '--deep', '--strict', app]).code) throw new Error(`dmg를 만들지 못했다.\n${made.log}`);
}

function build(exe: string, project: string, target: Target, version: string): string[] {
  const out = join(project, 'export');
  mkdirSync(out, { recursive: true });
  writeFileSync(join(out, '.gdignore'), '');
  const name = `SeatMate-${version}`;
  let env: NodeJS.ProcessEnv = {};
  let to = join(out, `${name}-mac.${process.platform === 'darwin' ? 'dmg' : 'zip'}`);
  if (target === 'windows') {
    rmSync(join(out, 'windows'), { recursive: true, force: true });
    mkdirSync(join(out, 'windows'));
    to = join(out, 'windows/SeatMate.exe');
  } else if (target === 'android') {
    const tools = androidTools();
    env = { ...debugKey(tellEditor(exe, tools), tools.java) };
    to = join(out, `${name}-android.apk`);
  }
  if (target !== 'windows') rmSync(to, { force: true });
  const stage = join(out, 'mac');
  const dmg = target === 'mac' && process.platform === 'darwin' ? to : '';
  if (dmg) {
    rmSync(stage, { recursive: true, force: true });
    mkdirSync(stage);
    to = join(stage, 'SeatMate.app');
  }
  const { code, log } = run(exe, ['--headless', '--path', project, '--export-release', target, to], env);
  // Godot은 몇몇 잘못을 적기만 하고 0으로 끝난다. 파일이 진짜로 생겼는지도 본다
  if (code || !existsSync(to)) throw new Error(`내보내지 못했다(${code}).\n${reason(log)}`);
  if (dmg) {
    diskImage(to, stage, dmg);
    rmSync(stage, { recursive: true, force: true });
    return [dmg];
  }
  if (target !== 'windows') return [to];
  const made: string[] = [];
  const zip = join(out, `${name}-windows.zip`);
  rmSync(zip, { force: true });
  const files = ['SeatMate.exe', 'SeatMate.pck'];
  const packed = process.platform === 'win32' ? run('tar', ['-a', '-cf', zip, '-C', join(out, 'windows'), ...files]) : run('zip', ['-qj', zip, ...files.map((f) => join(out, 'windows', f))]);
  if (packed.code) throw new Error(`압축하지 못했다.\n${packed.log}`);
  made.push(zip);
  const setup = join(out, `${name}-windows-setup.exe`);
  const nsis = run('makensis', ['-V2', `-DVERSION=${version}`, `-DSOURCE=${join(out, 'windows')}`, `-DOUTPUT=${setup}`, join(project, 'packaging/windows/installer.nsi')]);
  if (nsis.code) throw new Error(`설치 파일을 만들지 못했다. makensis(NSIS)가 있어야 한다(macOS: brew install makensis, Windows: winget install NSIS.NSIS).\n${nsis.log.slice(-1500)}`);
  return [...made, setup];
}

export async function exportAll(exe: string, project: string, wanted: string[]): Promise<boolean> {
  const targets = wanted.length ? wanted : TARGETS;
  const odd = targets.filter((t) => !TARGETS.includes(t as Target));
  if (odd.length) { console.error(`모르는 것: ${odd.join(', ')}. 고를 수 있는 것: ${TARGETS.join(', ')}`); return false; }
  const version = versionOf(readFileSync(join(project, 'export_presets.cfg'), 'utf8'));
  let fine = true;
  for (const target of targets as Target[]) {
    const begun = Date.now();
    try {
      for (const file of build(exe, project, target, version)) console.log(`${target}: ${file} (${(statSync(file).size / 1048576).toFixed(0)}MB, ${((Date.now() - begun) / 1000).toFixed(0)}초)`);
    } catch (e) {
      fine = false;
      console.error(`${target}: ${(e as Error).message}`);
    }
  }
  return fine;
}
