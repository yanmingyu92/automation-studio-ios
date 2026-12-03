globalThis.AtlasDub = (() => {
  const bank = globalThis.ATLAS_DUB;
  let context, decoding, audio;
  let active;

  async function prepare() {
    const Audio = globalThis.AudioContext || globalThis.webkitAudioContext;
    if (!bank || !Audio) return;
    try {
      context ??= new Audio({sampleRate:24000});
      const resume = context.state === 'running' ? Promise.resolve() : context.resume();
      decoding ??= context.decodeAudioData(Uint8Array.from(atob(bank.audio), value => value.charCodeAt(0)).buffer)
        .then((buffer) => { audio = buffer; })
        .catch(() => { decoding = null; });
      await Promise.all([resume,decoding]);
    } catch { /* The local system voice remains available as a fallback. */ }
  }

  function duration(id,index) {
    return bank?.cues[id + ':' + index]?.[1] || 0;
  }

  function play(id,index) {
    const cue = bank?.cues[id + ':' + index];
    if (!cue || !audio || context.state !== 'running' || document.hidden) return null;
    active?.stop();
    const source = context.createBufferSource();
    source.buffer = audio;
    source.connect(context.destination);
    const stop = () => {
      if (active?.source !== source) return;
      active = null;
      source.stop();
    };
    source.onended = () => {
      if (active?.source === source) active = null;
      source.disconnect();
    };
    source.start(context.currentTime,cue[0],cue[1]);
    active = {source, stop};
    return stop;
  }

  document.addEventListener('visibilitychange', () => { if (document.hidden) active?.stop(); });
  return {prepare, duration, play, available:Boolean(bank)};
})();
