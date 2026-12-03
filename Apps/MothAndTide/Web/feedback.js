globalThis.AtlasFeedback = (() => {
  const cues = {
    lamp:{art:'storm_lantern.png', copy:['Lantern lit','灯亮了','燈亮了'], voice:['The seal answered.','铜印回应了。','銅印回應了。']},
    bell:{art:'tide_bell.png', copy:['Tide held','潮位停一拍','潮位停一拍'], voice:['The tide holds.','潮水停了一拍。','潮水停了一拍。']},
    relic:{art:'dead_letter.png', copy:['Evidence found','发现物证','發現物證'], voice:['Something survived.','有东西留了下来。','有東西留了下來。']},
    letter:{art:'dead_letter.png', copy:['Letter recovered','拾到死信','拾到死信']},
    clear:{art:'storm_lantern.png', copy:['Harbor lit','港口点亮','港口點亮'], voice:['The harbor is lit.','这一港的灯亮了。','這一港的燈亮了。']},
    water:{art:'echo_anchor.png', copy:['Crossing flooded','渡口淹没','渡口淹沒'], danger:true},
    bridge:{art:'echo_anchor.png', copy:['Echo needed','回声尚未到位','回聲尚未到位'], danger:true},
    gaze:{art:'gaze_eye.png', copy:['The eye is watching','凝视已察觉','凝視已察覺'], voice:['The eye saw the echo.','眼睛看见了回声。','眼睛看見了回聲。'], danger:true},
  };
  const panel = document.getElementById('action-flash');
  const artRoot = new URL('Art/', document.currentScript.src);
  let timer = 0;
  let animation;
  let lastVoice = -Infinity;
  let lastCue;
  let lastCueAt = -Infinity;

  function hide() {
    clearTimeout(timer);
    animation?.cancel();
    panel.hidden = true;
  }

  function say(line, force = false) {
    const now = performance.now();
    if (!force && now - lastVoice < 2400) return;
    if (AtlasVoice.speak(line, AtlasLocale.language())) lastVoice = now;
  }

  function flash(cue, voiceEnabled) {
    const event = cues[cue];
    const now = performance.now();
    if (!event || (cue === lastCue && now - lastCueAt < 470)) return;
    lastCue = cue;
    lastCueAt = now;
    hide();
    panel.dataset.event = cue;
    panel.classList.toggle('danger', Boolean(event.danger));
    panel.querySelector('img').src = new URL(event.art, artRoot).href;
    panel.querySelector('strong').textContent = AtlasLocale.choose(event.copy);
    panel.hidden = false;
    const lifetime = cue === 'clear' ? 1450 : 1050;
    if (!matchMedia('(prefers-reduced-motion: reduce)').matches) {
      animation = panel.animate([
        {opacity:0, transform:'translateY(6px) rotate(-3deg)', offset:0},
        {opacity:1, transform:'translateY(0) rotate(0)', offset:.14},
        {opacity:1, transform:'translateY(0)', offset:.81},
        {opacity:0, transform:'translateY(-3px)', offset:1},
      ], {duration:lifetime, easing:'ease-out'});
    }
    timer = setTimeout(hide, lifetime);
    if (voiceEnabled && event.voice) say(AtlasLocale.choose(event.voice));
  }

  return {flash, hide, say, stopVoice:AtlasVoice.stop, canSpeak:AtlasVoice.available};
})();
