globalThis.AtlasSound = (() => {
  const bank = globalThis.ATLAS_CUE_BANK;
  let context, bus, bufferTask;
  let enabled = true;
  let generation = 0;
  const playing = new Set();
  let lastStep = -Infinity;

  function setEnabled(value) {
    if (value === enabled) return;
    enabled = value;
    generation += 1;
    if (bus) bus.gain.setTargetAtTime(enabled ? 1 : 0, context.currentTime, .012);
    if (!enabled) {
      for (const source of playing) source.stop(context.currentTime + .04);
      playing.clear();
    }
  }

  async function play(cue) {
    const Audio = globalThis.AudioContext || globalThis.webkitAudioContext;
    const range = bank?.cues[cue];
    if (!enabled || !Audio || !range) return false;
    const version = generation;
    try {
      if (!context) {
        context = new Audio();
        bus = context.createGain();
        const limiter = context.createDynamicsCompressor();
        limiter.threshold.value = -8;
        limiter.knee.value = 5;
        limiter.ratio.value = 8;
        limiter.attack.value = .004;
        limiter.release.value = .13;
        bus.connect(limiter).connect(context.destination);
      }
      const resume = context.state === 'running' ? Promise.resolve() : context.resume();
      bufferTask ??= context.decodeAudioData(Uint8Array.from(atob(bank.aac), (byte) => byte.charCodeAt(0)).buffer)
        .catch(() => { bufferTask = null; return null; });
      const [, buffer] = await Promise.all([resume, bufferTask]);
      if (!buffer || !enabled || version !== generation || context.state !== 'running') return false;

      const at = context.currentTime;
      if (cue === 'step' && at - lastStep < .058) return false;
      if (cue === 'step') lastStep = at;
      if (playing.size >= 8) {
        const oldest = playing.values().next().value;
        playing.delete(oldest);
        oldest.stop();
      }
      const source = context.createBufferSource();
      source.buffer = buffer;
      source.connect(bus);
      source.onended = () => { playing.delete(source); source.disconnect(); };
      source.start(at, range[0], range[1]);
      playing.add(source);
      return true;
    } catch {
      return false;
    }
  }

  return {play, setEnabled};
})();
