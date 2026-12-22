// 손으로 만지기. 머리 위에서는 손바닥이, 볼과 어깨 위에서는 손가락이 나타난다.
// 머리는 누른 채 문지르면 쓰다듬는다. 그동안 하린은 손이 있는 쪽으로 고개를 숙인다.
import { PET } from '../config/motion.ts';
import { $ } from '../dom.ts';
import type { Stage, Touch } from '../scene.ts';
import { Rub } from './rub.ts';

type Parts = {
  scene: Pick<Stage, 'touchAt' | 'headAt' | 'pet' | 'hold'>;
  story: { touch(kind: Touch): void };
  talk: { form: string | null };
};
type Hand = 'palm' | 'finger';
const HANDS: Partial<Record<string, Hand>> = { headpat: 'palm', cheek: 'finger', poke: 'finger' };

// 이 자리에 손 모양이 나타나는가. 대화창이 떠 있으면 화면을 눌러 넘기는 것이 먼저다
export const handAt = ({ scene, talk }: Pick<Parts, 'scene' | 'talk'>, x: number, y: number): Hand | null =>
  (talk.form !== 'box' && HANDS[scene.touchAt(x, y) ?? '']) || null;

export function bindPetting(p: Parts) {
  const { scene, story } = p;
  const stage = $('stage');
  const hand = $('hand');
  let rub: Rub | null = null; // 머리를 누르고 있는 동안에만 있다
  let last = { x: 0, y: 0 };
  let rubbed = false; // 방금 문질렀다. 손을 뗄 때의 클릭을 누른 것으로 치지 않는다

  const show = (kind: Hand | null, ev?: PointerEvent) => {
    if (ev) hand.style.translate = `${ev.clientX}px ${ev.clientY}px`;
    if (kind) hand.dataset.kind = kind;
    hand.toggleAttribute('data-on', kind !== null);
  };

  stage.addEventListener('pointerdown', (ev) => {
    rubbed = false;
    if (ev.button || handAt(p, ev.clientX, ev.clientY) !== 'palm') return;
    rub = new Rub(Math.min(innerWidth, innerHeight) * PET.stroke);
    last = { x: ev.clientX, y: ev.clientY };
    scene.hold(true);
    scene.pet(true);
    show('palm', ev);
    hand.setAttribute('data-press', '');
  });

  addEventListener('pointermove', (ev) => {
    if (!rub) return show(ev.target === stage && ev.pointerType === 'mouse' ? handAt(p, ev.clientX, ev.clientY) : null, ev);
    const head = scene.headAt();
    const sway = head ? Math.max(-1, Math.min(1, (ev.clientX - head[0]) / (innerHeight * PET.reach))) : 0;
    const stroked = rub.move(ev.clientX - last.x, ev.clientY - last.y);
    last = { x: ev.clientX, y: ev.clientY };
    scene.pet(true, sway);
    show('palm', ev);
    hand.style.rotate = `${sway * 16}deg`;
    if (stroked && rub.strokes === PET.strokes) {
      hand.setAttribute('data-known', ''); // 문지르는 법을 알았으니 더 알려 주지 않는다
      story.touch('headpat');
    }
  });

  for (const type of ['pointerup', 'pointercancel'] as const)
    addEventListener(type, (ev) => {
      if (!rub) return;
      rubbed = rub.strokes > 0;
      rub = null;
      scene.pet(false);
      scene.hold(false);
      hand.removeAttribute('data-press');
      hand.style.rotate = '';
      if (ev.pointerType !== 'mouse') show(null);
    });

  stage.addEventListener('click', (ev) => rubbed && ev.stopImmediatePropagation(), { capture: true });
  stage.addEventListener('pointerleave', () => !rub && show(null));
}
