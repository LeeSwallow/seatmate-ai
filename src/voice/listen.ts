// 음성 인식. 브라우저 기능을 쓴다.
// 음성 인식은 아직 표준 타입이 없어 쓰는 부분만 적는다
type Recognizer = {
  lang: string;
  interimResults: boolean;
  onresult: (ev: { results: ArrayLike<ArrayLike<{ transcript: string }>> }) => void;
  onerror: (ev: { error: string }) => void;
  onend: () => void;
  start(): void;
  abort(): void;
};
const w = window as unknown as Record<string, (new () => Recognizer) | undefined>;
const Recognition = w.SpeechRecognition ?? w.webkitSpeechRecognition;
export const canListen = Boolean(Recognition);
let recognizer: Recognizer | null = null;

export function stopListening() {
  recognizer?.abort();
  recognizer = null;
}

// 들은 문장을 돌려준다. 아무 말이 없거나 취소되면 빈 문자열, 실패하면 오류를 던진다.
export function listen(onPartial: (text: string) => void): Promise<string> {
  stopListening();
  return new Promise((resolve, reject) => {
    if (!Recognition) return resolve('');
    const r = (recognizer = new Recognition());
    let heard = '';
    r.lang = 'ko-KR';
    r.interimResults = true;
    r.onresult = (ev) => {
      heard = Array.from(ev.results).map((x) => x[0].transcript).join('');
      onPartial(heard);
    };
    r.onerror = (ev) => (['no-speech', 'aborted'].includes(ev.error) ? resolve('') : reject(new Error(ev.error)));
    r.onend = () => {
      if (recognizer === r) recognizer = null;
      resolve(heard.trim());
    };
    r.start();
  });
}
