type Elements = {
  stage: HTMLCanvasElement;
  message: HTMLInputElement;
  goal: HTMLInputElement;
  progress: HTMLProgressElement;
  start: HTMLButtonElement;
  quit: HTMLButtonElement;
  send: HTMLButtonElement;
  setup: HTMLFormElement;
  chat: HTMLFormElement;
  'task-quick': HTMLFormElement;
  'task-quick-input': HTMLInputElement;
  'home-form': HTMLFormElement;
  'home-input': HTMLInputElement;
  'task-input': HTMLInputElement;
  'task-due': HTMLInputElement;
  'task-at': HTMLInputElement;
  'picked-form': HTMLFormElement;
  'picked-input': HTMLInputElement;
  'picked-at': HTMLInputElement;
  'journal-day': HTMLInputElement;
  'task-form': HTMLFormElement;
  'jot-form': HTMLFormElement;
  'jot-input': HTMLInputElement;
  park: HTMLFormElement;
  'park-input': HTMLInputElement;
  'journal-form': HTMLFormElement;
  'journal-input': HTMLTextAreaElement;
  'auto-switch': HTMLInputElement;
  sound: HTMLInputElement;
  voice: HTMLInputElement;
  'voice-name': HTMLSelectElement;
  'voice-rate': HTMLInputElement;
  'voice-pitch': HTMLInputElement;
  'voice-try': HTMLButtonElement;
  notify: HTMLInputElement;
  settings: HTMLDialogElement;
  log: HTMLDialogElement;
  care: HTMLDialogElement;
};

// index.html의 요소를 id로 찾는다
export const $ = <K extends string>(id: K) => document.getElementById(id) as K extends keyof Elements ? Elements[K] : HTMLElement;
export const $$ = <T extends Element = HTMLElement>(selector: string) => [...document.querySelectorAll<T>(selector)];

export function el<K extends keyof HTMLElementTagNameMap>(tag: K, props: Partial<HTMLElementTagNameMap[K]> = {}, ...children: (Node | string)[]): HTMLElementTagNameMap[K] {
  const node = document.createElement(tag);
  Object.assign(node, props);
  node.append(...children);
  return node;
}

export function icon(name: string): SVGSVGElement {
  const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  svg.setAttribute('class', 'i');
  svg.setAttribute('aria-hidden', 'true');
  const use = document.createElementNS('http://www.w3.org/2000/svg', 'use');
  use.setAttribute('href', `#i-${name}`);
  svg.append(use);
  return svg;
}

// 아이콘만 있는 버튼에는 무엇을 하는지 이름과 설명을 함께 단다
export function label(node: HTMLElement, text: string, tip = text): void {
  node.setAttribute('aria-label', text);
  node.dataset.tip = tip;
}
export function iconButton(name: string, text: string, onclick: () => void, tip = text): HTMLButtonElement {
  const button = el('button', { type: 'button', className: 'icon', onclick }, icon(name));
  label(button, text, tip);
  return button;
}

// ---------- 화면 안 알림 ----------
// now: 방금 한 일의 결과와 되돌리기. 바로 뜬다
// later: 알려 주기만 하는 것. 집중과 대화가 끝날 때까지 기다린다
// moment: 새로 모은 순간. 다른 알림이 다 사라진 뒤 하나씩 뜬다
type Kind = 'now' | 'later' | 'moment';
type Notice = { text: string; kind: Kind; undo?: () => void; icon?: string; open?: () => void };
const LAST: Record<Kind, number> = { now: 4000, later: 3500, moment: 6000 };
const MAX = 3;
const waiting: Notice[] = [];
let quiet = () => false;

export const holdToastsWhile = (check: () => boolean) => (quiet = check);

export function toast(text: string, undo?: () => void, kind: Kind = undo ? 'now' : 'later'): void {
  notify({ text, undo, kind });
}

export function notify(notice: Notice): void {
  if (notice.kind === 'now') return show(notice);
  waiting.push(notice);
  flushToasts();
}

export function flushToasts(): void {
  while (waiting.length && !quiet()) {
    const shown = $('toasts').childElementCount;
    const at = waiting.findIndex((n) => n.kind === 'later');
    if (at >= 0 ? shown >= 2 : shown > 0) return;
    show(waiting.splice(Math.max(0, at), 1)[0]);
  }
}

function show({ text, kind, undo, icon: name, open }: Notice): void {
  const box = $('toasts');
  const item = el('div', { className: `toast ${kind}` }, ...(name ? [icon(name)] : []), el('span', { textContent: text }));
  let timer: number;
  const close = () => {
    clearTimeout(timer);
    if (item.classList.contains('out')) return;
    item.classList.add('out');
    setTimeout(() => {
      item.remove();
      flushToasts();
    }, 240);
  };
  const act = (title: string, run: () => void) =>
    item.append(el('button', { type: 'button', textContent: title, onclick: () => {
      close();
      run();
    } }));
  if (undo) act('실행 취소', undo);
  if (open) act('보기', open);
  const start = () => (timer = window.setTimeout(close, undo ? 8000 : LAST[kind]));
  // 누르려고 다가가는 동안에는 사라지지 않는다
  item.onpointerenter = item.onfocus = () => clearTimeout(timer);
  item.onpointerleave = start;
  // 자리가 모자라면 되돌리기가 없는 것부터 치운다
  if (box.childElementCount >= MAX) ([...box.children].find((x) => !x.querySelector('button')) ?? box.firstElementChild)?.remove();
  box.append(item);
  start();
}
