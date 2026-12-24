// 손으로 만지기. 머리 위에서는 손바닥이, 볼과 어깨 위에서는 손가락이 나타난다.
// 머리는 누른 채 문지르면 쓰다듬는다. 그동안 하린은 손이 있는 쪽으로 고개를 숙이고,
// 쓸어 줄수록 편안해져서(comfort.ts) 가까운 사이라면 눈을 감고 손에 기댄다.
import { PET, meltOf } from '../config/motion.ts';
import { $ } from '../dom.ts';
import type { Stage, Touch } from '../scene.ts';
import { pat } from '../sound.ts';
import { Comfort } from './comfort.ts';
import { Rub } from './rub.ts';

type Parts = {
  scene: Pick<Stage, 'touchAt' | 'headAt' | 'pet' | 'hold'>;
  story: { touch(kind: Touch, more?: boolean): boolean };
  talk: { form: string | null };
  close: () => number; // 얼마나 가까운 사이인지(0~1)
};
type Hand = 'palm' | 'finger';
const HANDS: Partial<Record<string, Hand>> = { headpat: 'palm', cheek: 'finger', poke: 'finger' };
const between = (value: number) => Math.max(-1, Math.min(1, value));

// 이 자리에 손 모양이 나타나는가. 대화창이 떠 있으면 화면을 눌러 넘기는 것이 먼저다
export const handAt = ({ scene, talk }: Pick<Parts, 'scene' | 'talk'>, x: number, y: number): Hand | null =>
  (talk.form !== 'box' && HANDS[scene.touchAt(x, y) ?? '']) || null;

export function bindPetting(p: Parts) {
  const { scene, story } = p;
  const stage = $('stage');
  const hand = $('hand');
  const comfort = new Comfort();
  let rub: Rub | null = null; // 머리를 누르고 있는 동안에만 있다
  let last = { x: 0, y: 0 };
  let rubbed = false; // 방금 문질렀다. 손을 뗄 때의 클릭을 누른 것으로 치지 않는다
  let said = 0; // 이번에 손을 얹고 한마디 들은 때. 아직이면 0
  let more = false; // 계속 쓰다듬어서 한 번 더 반응했다

  const show = (kind: Hand | null, ev?: PointerEvent) => {
    if (ev) hand.style.translate = `${ev.clientX}px ${ev.clientY}px`;
    if (kind) hand.dataset.kind = kind;
    hand.toggleAttribute('data-on', kind !== null);
  };

  // 손이 머리 가운데에서 벗어난 만큼 고개가 따라간다
  const lay = (ev: PointerEvent) => {
    const head = scene.headAt();
    const reach = innerHeight * PET.reach;
    const sway = head ? between((ev.clientX - head[0]) / reach) : 0;
    scene.pet({ sway, dip: head ? between((ev.clientY - head[1]) / reach) : 0, comfort: comfort.at(ev.timeStamp) });
    return sway;
  };

  // 마음이 놓인 만큼 하트가 떠오른다
  const puff = (ev: PointerEvent, melt: number) => {
    if (melt <= 0) return;
    const heart = document.createElement('i');
    heart.className = 'puff';
    heart.style.translate = `${ev.clientX}px ${ev.clientY}px`;
    heart.style.setProperty('--drift', `${Math.round((Math.random() - 0.5) * 56)}px`);
    heart.style.setProperty('--size', (0.5 + melt * 0.45).toFixed(2));
    document.body.append(heart);
    setTimeout(() => heart.remove(), 1000);
  };

  const stroke = (ev: PointerEvent, strokes: number) => {
    const value = comfort.stroke(p.close(), ev.timeStamp);
    hand.dataset.stroke = strokes % 2 ? 'a' : 'b'; // 이름을 바꿔야 쓱 하는 선이 다시 그려진다
    pat(value);
    puff(ev, meltOf(value));
    if (strokes === PET.strokes) {
      hand.setAttribute('data-known', ''); // 문지르는 법을 알았으니 더 알려 주지 않는다
      if (story.touch('headpat')) said = ev.timeStamp;
    } else if (said && !more && strokes >= PET.strokes + PET.more && ev.timeStamp - said > PET.wait) {
      more = story.touch('headpat', true);
    }
  };

  stage.addEventListener('pointerdown', (ev) => {
    rubbed = false;
    if (ev.button || handAt(p, ev.clientX, ev.clientY) !== 'palm') return;
    rub = new Rub(Math.min(innerWidth, innerHeight) * PET.stroke);
    last = { x: ev.clientX, y: ev.clientY };
    [said, more] = [0, false];
    scene.hold(true);
    document.body.toggleAttribute('data-petting', true);
    lay(ev);
    show('palm', ev);
    hand.setAttribute('data-press', '');
  });

  addEventListener('pointermove', (ev) => {
    if (!rub) return show(ev.target === stage && ev.pointerType === 'mouse' ? handAt(p, ev.clientX, ev.clientY) : null, ev);
    const stroked = rub.move(ev.clientX - last.x, ev.clientY - last.y);
    last = { x: ev.clientX, y: ev.clientY };
    if (stroked) stroke(ev, rub.strokes);
    show('palm', ev);
    hand.style.rotate = `${lay(ev) * 16}deg`;
  });

  for (const type of ['pointerup', 'pointercancel'] as const)
    addEventListener(type, (ev) => {
      if (!rub) return;
      rubbed = rub.strokes > 0;
      rub = null;
      comfort.leave(ev.timeStamp);
      scene.pet(null);
      scene.hold(false);
      document.body.removeAttribute('data-petting');
      hand.removeAttribute('data-press');
      hand.removeAttribute('data-stroke');
      hand.style.rotate = '';
      if (ev.pointerType !== 'mouse') show(null);
    });

  stage.addEventListener('click', (ev) => rubbed && ev.stopImmediatePropagation(), { capture: true });
  stage.addEventListener('pointerleave', () => !rub && show(null));
}
