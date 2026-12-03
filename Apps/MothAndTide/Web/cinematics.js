globalThis.AtlasCinematics = (() => {
  const root = new URL('Art/', document.currentScript.src);
  const scenes = new Map(ATLAS_CUTSCENES.map((scene) => [scene.id, scene]));
  const images = new Map();
  const durations = {wide:3.8, close:3.6, track:3.9, reverse:3.7, detail:3.4, reveal:4.0};
  const worlds = {
    dock:['harbor_night'], water:['harbor_night',.25,0,.75,1], uncounted:['harbor_other'],
    office:['environment_plate',0,0,.498,.498], bridge:['environment_plate',.502,0,.498,.498],
    bell:['environment_plate',0,.502,.498,.498], dawn:['environment_plate',.502,.502,.498,.498]
  };
  const faces = {
    human:['cast_forms',.081,.047,.205,.54], moth:['cast_forms',.342,.025,.343,.65],
    echo:['cast_forms',.714,.049,.226,.59], ivo:['cast_support',.027,.057,.315,.88],
    ada:['cast_support',.362,.055,.25,.89], tamsin:['cast_support',.662,.014,.302,.92],
    transform:['cast_transform',.518,.023,.451,.905]
  };
  const props = {lantern:'storm_lantern',anchor:'echo_anchor',bell:'tide_bell',letter:'dead_letter',eye:'gaze_eye'};
  const width = 960;
  const height = 600;
  const ink = '#17121d';

  function asset(name) {
    if (!images.has(name)) {
      images.set(name,new Promise((resolve,reject) => {
        const image = new Image();
        image.onload = () => resolve(image);
        image.onerror = () => reject(new Error('Unable to load cinematic art ' + name));
        image.src = new URL(name + '.png',root).href;
      }).catch((error) => {images.delete(name);throw error;}));
    }
    return images.get(name);
  }

  function framing(shot, character) {
    const intimate = shot.shot === 'close' || shot.shot === 'reverse';
    return faces[character === 'moth' && intimate && shot.scene !== 'dock' ? 'transform' : character];
  }

  function smooth(progress) {
    const t = Math.max(0,Math.min(1,progress));
    return t*t*(3-2*t);
  }

  function cover(ctx, art, region, x,y,w,h, z = 1, bx = .5,by = .5) {
    const [name,rx=0,ry=0,rw=1,rh=1] = region;
    const image = art.get(name);
    const sw = rw*image.width;
    const sh = rh*image.height;
    const cutW = Math.min(sw,sh*w/h)/z;
    const cutH = cutW*h/w;
    ctx.drawImage(image,rx*image.width+(sw-cutW)*bx,ry*image.height+(sh-cutH)*by,cutW,cutH,x,y,w,h);
  }

  function drawWorld(ctx,art,shot,t) {
    cover(ctx,art,worlds[shot.scene],0,0,width,height,
      (shot.shot === 'close' ? 1.14 : 1.02)+smooth(t)*.1,
      shot.shot === 'reverse' ? .74-smooth(t)*.30 : .34+smooth(t)*.25,
      shot.scene === 'office' ? .65 : .51);
    const shade = ctx.createLinearGradient(0,0,0,height);
    shade.addColorStop(0,'#10121d72');
    shade.addColorStop(.45,'#12101e00');
    shade.addColorStop(1,'#130e1ee0');
    ctx.fillStyle = shade;
    ctx.fillRect(0,0,width,height);
  }

  function drawRain(ctx,shot,seconds) {
    if (['office','bell','dawn'].includes(shot.scene)) return;
    ctx.save();
    ctx.strokeStyle = shot.scene === 'uncounted' ? '#c8ed7765' : '#b2c9de54';
    for (let i=0; i<22; i++) {
      const x = (i*163.2 + seconds*20)%width;
      const y = (i*57.1+seconds*81)%height;
      ctx.lineWidth = i%3 === 1 ? 2 : 1;
      ctx.beginPath();
      ctx.moveTo(x,y);
      ctx.lineTo(x+9,y-14-(i%4)*3);
      ctx.stroke();
    }
    ctx.restore();
  }

  function drawCast(ctx,art,shot,t) {
    const count = shot.characters.length;
    if (!count) return;
    const small = shot.shot === 'detail' && shot.focus;
    const close = ['close','reverse'].includes(shot.shot);
    const w = count === 1 ? (small ? 235 : close ? 344 : 303) : count === 2 ? 217 : 160;
    const h = small ? 330 : close ? 416 : 370;
    const left = small || shot.shot === 'reverse' ? 42 : width-41-(w+10)*count;
    shot.characters.forEach((name,index) => {
      const motion = smooth((t-.04-index*.05)/.31);
      const x = left + index*(w+10) + (1-motion)*29;
      const y = (small ? 112 : 56) + index*11;
      const region = framing(shot,name);
      ctx.save();
      ctx.globalAlpha = motion;
      ctx.beginPath();
      ctx.moveTo(x+10,y);
      ctx.lineTo(x+w,y);
      ctx.lineTo(x+w-10,y+h);
      ctx.lineTo(x,y+h);
      ctx.closePath();
      ctx.fillStyle = '#ebd6b5';
      ctx.fill();
      ctx.clip();
      cover(ctx,art,region,x,y,w,h,(close ? 1.14 : 1.02)+t*.065,.5,region[0] === 'cast_transform' ? .19 : .025);
      if (name === 'echo') {
        ctx.fillStyle = '#54a99b31';
        ctx.fillRect(x,y,w,h);
      }
      ctx.restore();
      ctx.save();
      ctx.globalAlpha = motion;
      ctx.strokeStyle = ink;
      ctx.lineWidth = 6;
      ctx.beginPath();
      ctx.moveTo(x+10,y);
      ctx.lineTo(x+w,y);
      ctx.lineTo(x+w-10,y+h);
      ctx.lineTo(x,y+h);
      ctx.closePath();
      ctx.stroke();
      ctx.restore();
    });
  }

  function drawProp(ctx,art,shot,t) {
    const image = art.get(props[shot.focus]);
    if (!image) return;
    const large = shot.shot === 'detail';
    const size = (large ? 324 : 204)*(1+t*.08);
    const ease = smooth((t-.09)/.36);
    const x = large ? (shot.characters.length ? 660 : 480) : 220;
    const y = large ? 276 : 300;
    ctx.save();
    ctx.globalAlpha = ease;
    ctx.translate(x,y);
    ctx.rotate((1-ease)*-.10);
    const glow = ctx.createRadialGradient(0,0,size*.12,0,0,size*.56);
    glow.addColorStop(0,shot.focus === 'eye' ? '#c6f4a06b' : '#e7b47b55');
    glow.addColorStop(1,'#15142100');
    ctx.fillStyle = glow;
    ctx.fillRect(-size*.56,-size*.56,size*1.12,size*1.12);
    ctx.drawImage(image,-size/2,-size/2,size,size);
    ctx.restore();
  }

  function drawConsequence(ctx, shot, time) {
    if (!shot.effect) return;
    ctx.save();
    const reveal = smooth((time - .13) / .72);
    if (shot.effect === 'memory-fracture') {
      const x = shot.shot === 'close' ? 730 : 220;
      const y = 236;
      const cuts = [[-214,-148],[-197,92],[-94,202],[82,-170],[155,115],[212,-17],[88,198]];
      ctx.strokeStyle = '#f4d8a4aa';
      ctx.lineWidth = 1.8;
      for (const [dx,dy] of cuts) {
        ctx.beginPath();
        ctx.moveTo(x,y);
        ctx.lineTo(x+dx*.42*reveal,y+dy*.58*reveal);
        ctx.lineTo(x+dx*reveal,y+dy*reveal);
        ctx.stroke();
      }
    } else {
      const x = shot.shot === 'detail' ? 480 : 220;
      for (let i=0; i<3; i++) {
        const y = 252 + i*32;
        ctx.lineWidth = 11 - i*2;
        ctx.strokeStyle = '#241521cc';
        ctx.beginPath();
        ctx.moveTo(x - (213 - i*15)*reveal,y + 51);
        ctx.bezierCurveTo(x-42*reveal,y-98+54*reveal,x+87*reveal,y+75,x+191*reveal,y-33);
        ctx.stroke();
        ctx.lineWidth = 3;
        ctx.strokeStyle = ['#c77758','#9a4f4b','#d79a62'][i];
        ctx.stroke();
      }
    }
    ctx.restore();
  }

  function play(canvas, entry, lang = 'en', {narrate = true, subtitle} = {}) {
    const scene = typeof entry === 'string' ? scenes.get(entry) : entry;
    const narration = narrate && (AtlasDub.available || AtlasVoice.available);
    let spoken = false;
    let stopDub;
    let canceled = false;
    let animation = 0;
    let detachVisibility = () => {};
    function stopNarration() {
      stopDub?.();
      stopDub = null;
      if (spoken) AtlasVoice.stop();
      spoken = false;
    }
    if (subtitle) subtitle.textContent = '';
    canvas.hidden = true;
    delete canvas.dataset.scene;
    delete canvas.dataset.shot;
    delete canvas.dataset.voiceSource;
    if (!scene) return () => {};
    AtlasReplay.remember(scene.id);
    const needed = new Set(scene.shots.flatMap((shot) => [
      worlds[shot.scene][0],...shot.characters.map((character) => framing(shot,character)[0]),props[shot.focus]
    ].filter(Boolean)));
    const imagesReady = Promise.all([...needed].map(async (name) => [name,await asset(name)]));
    const dubReady = narration ? Promise.race([
      AtlasDub.prepare(), new Promise((resolve) => setTimeout(resolve,650)),
    ]) : Promise.resolve();
    Promise.all([imagesReady,dubReady]).then(([loaded]) => {
      if (canceled) return;
      const art = new Map(loaded);
      const ctx = canvas.getContext('2d',{alpha:false});
      let end = 0;
      let lastShot;
      const reducedMotion = matchMedia('(prefers-reduced-motion: reduce)').matches;
      const shots = scene.shots.map((shot, index) => {
        const start = end;
        const words = shot.en?.trim().split(/\s+/).length || 0;
        const recorded = AtlasDub.duration(scene.id,index);
        end += Math.max(durations[shot.shot], narration ? (recorded ? recorded + .35 : .7 + words / 2.25) : 0);
        return {...shot,start,end,index};
      });
      const render = (time) => {
        const shot = shots.find((item) => time < item.end) || shots.at(-1);
        const t = reducedMotion ? .5 : Math.min(1,(time-shot.start)/(shot.end-shot.start));
        drawWorld(ctx,art,shot,t);
        drawRain(ctx,shot,reducedMotion ? 0 : time);
        drawCast(ctx,art,shot,t);
        drawProp(ctx,art,shot,t);
        drawConsequence(ctx,shot,t);
        if (shot.sigil) {
          ctx.fillStyle = '#241921';
          ctx.fillRect(396,204,168,168);
          ctx.strokeStyle = '#d8ac72';
          ctx.lineWidth = 3;
          ctx.strokeRect(402,210,156,156);
          ctx.font = '82px Georgia,serif';
          ctx.textAlign = 'center';
          ctx.textBaseline = 'middle';
          ctx.fillStyle = '#f4d5a5';
          ctx.fillText(shot.sigil,480,288);
          ctx.textAlign = 'start';
        }
        if (lastShot !== shot) {
          lastShot = shot;
          canvas.dataset.shot = String(shot.index+1);
          stopNarration();
          if (subtitle && scene.group !== 'artifact') {
            const caption = lang.startsWith('zh') ? shot.zh : shot.en;
            subtitle.textContent = (lang === 'zh-Hant'
              ? shot.zhHant || globalThis.TIDE_HANT?.[caption] || caption : caption) || '';
          }
          if (narration && shot.en) {
            stopDub = AtlasDub.play(scene.id,shot.index);
            if (!stopDub) spoken = AtlasVoice.speak(shot.en,'en');
            canvas.dataset.voiceSource = stopDub ? 'dub' : spoken ? 'device' : 'unavailable';
            canvas.dispatchEvent(new CustomEvent('cinematicline',{bubbles:true,detail:{
              text:shot.en, source:canvas.dataset.voiceSource, id:scene.id, index:shot.index,
            }}));
          }
        }
      };
      canvas.width = width;
      canvas.height = height;
      canvas.hidden = false;
      canvas.dataset.scene = scene.id;
      canvas.dispatchEvent(new Event('cinematicready'));
      let origin = null;
      let offset = .45;
      let complete = false;
      const tick = (now) => {
        if (canceled || document.hidden) return;
        origin ??= now;
        const time = Math.min((now-origin)/1000+offset,end-.01);
        render(time);
        complete = time >= end-.01;
        if (!complete) animation = requestAnimationFrame(tick);
      };
      const onVisibility = () => {
        cancelAnimationFrame(animation);
        if (document.hidden) {
          stopNarration();
          if (complete) return;
          // Rebase both the picture and narration to the same shot on return.
          offset = lastShot?.start ?? offset;
          origin = null;
          lastShot = null;
        } else if (!complete) {
          if (narration) void AtlasDub.prepare();
          animation = requestAnimationFrame(tick);
        }
      };
      document.addEventListener('visibilitychange', onVisibility);
      detachVisibility = () => document.removeEventListener('visibilitychange', onVisibility);
      if (!document.hidden) animation = requestAnimationFrame(tick);
    }).catch(() => { if (!canceled) canvas.hidden = true; });
    return () => {
      canceled = true;
      cancelAnimationFrame(animation);
      detachVisibility();
      stopNarration();
      if (subtitle) subtitle.textContent = '';
      canvas.hidden = true;
    };
  }

  return {play};
})();
