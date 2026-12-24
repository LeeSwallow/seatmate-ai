import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { test } from 'node:test'
import { reason, versionOf, withSetting } from '../scripts/godot-export.ts'

const presets = readFileSync(new URL('../godot/export_presets.cfg', import.meta.url), 'utf8')

test('설치 파일의 판은 세 곳과 프로젝트가 모두 같다', () => {
  const project = readFileSync(new URL('../godot/project.godot', import.meta.url), 'utf8')
  assert.equal(versionOf(presets), project.match(/^config\/version="(.+)"/m)?.[1])
  assert.throws(() => versionOf(presets.replace('version/name="', 'version/name="9')), /서로 다르다/)
})

test('시험과 만드는 도구는 앱에 넣지 않고, json 자료는 넣는다', () => {
  assert.equal(presets.match(/^include_filter="\*\.json"$/gm)?.length, 3)
  for (const line of presets.match(/^exclude_filter=.*$/gm) ?? []) for (const part of ['*/tests/*', '*/dev/*', '*/tools/*']) assert.ok(line.includes(part), `${part}: ${line}`)
})

test('저장소에 열쇠나 비밀번호를 적지 않는다', () => {
  assert.doesNotMatch(presets, /^(keystore|codesign\/(certificate|apple|password)|notarization\/\w).*="[^"]+"/m)
})

test('편집기 설정은 그 줄만 바꾸고, 없으면 더한다', () => {
  assert.equal(withSetting('[resource]\na/b = "옛것"\nc = 1\n', 'a/b', '/새 $1/것'), '[resource]\na/b = "/새 $1/것"\nc = 1\n')
  assert.equal(withSetting('[resource]\n', 'a/b', 'C:\\Android'), '[resource]\na/b = "C:\\\\Android"\n')
})

test('실패하면 진행 표시를 빼고 이유를 보여 준다', () => {
  const log = '[   0% ] \x1b[90mscan | 시작\x1b[0m\n[ DONE ] scan\nERROR: Cannot export\nUnable to find build-tools\n   at: _fs_changed (x.cpp:1)\n'
  assert.equal(reason(log), 'ERROR: Cannot export\nUnable to find build-tools')
  assert.equal(reason('그냥 꺼졌다\n'), '그냥 꺼졌다')
})
