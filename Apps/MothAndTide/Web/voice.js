globalThis.AtlasVoice = (() => {
  const native = globalThis.webkit?.messageHandlers?.atlasVoice;
  const speech = globalThis.speechSynthesis;
  let current;

  function stop() {
    if (!current) return;
    if (native) native.postMessage({stop:true});
    else speech?.cancel();
    current = null;
  }

  function speak(text, language = 'en') {
    if (!text?.trim() || document.hidden) return false;
    const locale = {'zh-Hans':'zh-CN', 'zh-Hant':'zh-TW', en:'en-US'}[language] || 'en-US';
    if (native) {
      native.postMessage({text, lang:locale});
      current = true;
      return true;
    }
    const available = speech?.getVoices().filter((voice) => voice.localService) || [];
    const matches = available.filter((voice) =>
      voice.lang.replace('_', '-').toLowerCase() === locale.toLowerCase());
    const candidates = matches.length || locale !== 'en-US' ? matches
      : available.filter((voice) => /^en[-_]/i.test(voice.lang));
    const voice = candidates.find((candidate) => /premium|enhanced|natural/i.test(candidate.name)) || candidates[0];
    if (!voice) return false;
    stop();
    const line = new SpeechSynthesisUtterance(text);
    line.voice = voice;
    line.lang = voice.lang;
    line.rate = .91;
    line.volume = .78;
    current = line;
    const finished = () => { if (current === line) current = null; };
    line.onend = finished;
    line.onerror = finished;
    speech.speak(line);
    return true;
  }

  document.addEventListener('visibilitychange', () => { if (document.hidden) stop(); });
  speech?.getVoices();
  return {speak, stop, available:Boolean(native || speech)};
})();
