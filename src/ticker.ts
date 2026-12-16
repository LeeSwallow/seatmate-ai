export {};

// 브라우저는 가려진 탭의 타이머를 최대 1분까지 늦춘다. 워커의 타이머는 늦추지 않는다.
setInterval(() => postMessage(0), 250);
