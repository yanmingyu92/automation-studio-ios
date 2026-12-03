(() => {
  'use strict';

  const { choose, language, text } = AtlasLocale;
  const lessonData = globalThis.GUIDE_LEVELS || [];
  const levels = lessonData.map(Tide.prepare);
  const get = (id) => document.getElementById(id);
  const board = get('board');
  const tabs = get('lessons');
  const controls = [...document.querySelectorAll('[data-action]')];
  const actionNames = ['Move up', 'Move right', 'Move down', 'Move left', 'Wait one turn'];
  const glyphs = { A:'○', B:'△', C:'□', a:'⊙', b:'▵', c:'▣', '~':'≈', '=':'∿', '+':'╫' };
  const tokens = { X:'gate', '*':'bell', o:'anchor', A:'lamp', B:'lamp', C:'lamp' };
  const seals = { a:'circle', b:'triangle', c:'square' };
  const blocking = {
    wall:'A wall blocks the way.',
    water:'That crossing will be flooded. Try holding on dry ground.',
    bridge:'The echo must reach the anchor as you step onto the bridge.',
    gaze:'The eye sees your echo. Keep it at least three steps away.',
    gate:'Light every lantern to open the harbor gate.'
  };
  const storageKey = 'siltmoth.courier-lessons.v1';
  let unlocked = 0;
  let index = 0;
  let savedAttempt;
  let level, state, cursor, history, tiles, notice;
  let stopFilm = () => {};
  let narrate = true;
  const film = get('lesson-film');

  function local(pair) {
    return language() === 'zh-Hant' && pair[2] ? pair[2] : choose(pair);
  }

  function loadProgress() {
    try {
      const saved = JSON.parse(localStorage.getItem(storageKey));
      if (!saved || !Number.isInteger(saved.unlocked) || !levels[saved.unlocked]) return;
      unlocked = saved.unlocked;
      if (Number.isInteger(saved.index) && saved.index >= 0 && saved.index <= unlocked) index = saved.index;
      savedAttempt = saved.attempt;
    } catch {
      // File previews may disable storage.
    }
  }

  function saveProgress() {
    try {
      localStorage.setItem(storageKey, JSON.stringify({
        unlocked, index,
        attempt:{index, layout:Tide.saveKey(level), route:level.expected.join(''), cursor}
      }));
    } catch {
      // Lesson progression still works during this session.
    }
  }

  function setLanguage() {
    document.documentElement.lang = language();
    document.title = local(['Courier lessons', '信使练习', '信使練習']);
    get('lesson-film-label').textContent = text('▶ Scene');
    get('title').textContent = document.title;
    get('back').textContent = local(['← Back to the atlas', '← 返回灯谱', '← 返回燈譜']);
    tabs.setAttribute('aria-label', local(['Lessons', '练习关卡', '練習關卡']));
    const labels = {
      'tide-label':'Tide', 'echo-label':'Echo', 'courier-legend':'Courier', 'echo-legend':'Echo',
      undo:'↶ Undo', restart:'↺ Restart'
    };
    for (const [id, label] of Object.entries(labels)) get(id).textContent = text(label);
    board.setAttribute('aria-label', text('Harbor board'));
    get('controls').setAttribute('aria-label', text('Movement controls'));
    controls.forEach((button) => button.setAttribute('aria-label', text(actionNames[Number(button.dataset.action)])));
    controls.find((button) => button.dataset.action === '4').textContent = text('◌ Hold');
  }

  function setLesson(next, attempt) {
    stopFilm();
    film.open = false;
    index = next;
    level = levels[index];
    const route = level.expected.join('');
    const count = attempt?.cursor;
    const restored = attempt?.index === index && attempt.layout === Tide.saveKey(level) &&
      attempt.route === route && Number.isInteger(count) && count >= 0 && count <= route.length
      ? Tide.restore(level, route.slice(0, count)) : null;
    state = restored?.state ?? Tide.initial(level);
    history = restored?.timeline ?? [];
    cursor = history.length;
    notice = '';
    saveProgress();
    get('lesson-name').textContent = local(level.name);
    get('lesson-intro').textContent = local(level.intro);
    board.style.setProperty('--cols', level.width);
    tiles = [...level.tiles].map((glyph, tile) => {
      const button = document.createElement('button');
      button.type = 'button';
      if (glyph === '#') {
        button.disabled = true;
        button.setAttribute('aria-hidden', 'true');
      }
      button.addEventListener('click', () => {
        const action = actionTo(tile);
        if (action >= 0) step(action);
      });
      return button;
    });
    board.replaceChildren(...tiles);
    renderTabs();
    render();
  }

  function renderTabs() {
    tabs.replaceChildren(...levels.map((lesson, position) => {
      const button = document.createElement('button');
      button.type = 'button';
      button.textContent = position + 1;
      button.setAttribute('aria-label', local(['Lesson ', '练习 ', '練習 ']) + (position + 1) + ': ' + local(lesson.name));
      if (position === index) button.setAttribute('aria-current', 'step');
      button.disabled = position > unlocked;
      button.addEventListener('click', () => {
        if (position !== index) setLesson(position);
      });
      return button;
    }));
  }

  function actionTo(tile) {
    const current = Tide.position(state);
    const dx = tile % level.width - current % level.width;
    const dy = Math.floor(tile / level.width) - Math.floor(current / level.width);
    return Tide.actions.findIndex(([x, y]) => x === dx && y === dy);
  }

  function targetTile(action, current) {
    const [dx, dy] = Tide.actions[action] || [Infinity, Infinity];
    const column = current % level.width + dx;
    const row = Math.floor(current / level.width) + dy;
    return column >= 0 && column < level.width ? column + row * level.width : -1;
  }

  function art(css, fallback = '') {
    const element = document.createElement('span');
    element.className = css;
    element.textContent = fallback;
    element.setAttribute('aria-hidden', 'true');
    return element;
  }

  function renderTile(tile, current, echo, forecast, target, done) {
    const button = tiles[tile];
    const glyph = level.tiles[tile];
    const classes = ['tile'];
    const names = [];
    const bits = Tide.bit(glyph);
    const action = actionTo(tile);
    button.replaceChildren();

    if (glyph === '#') classes.push('wall');
    if (glyph === '~' || glyph === '=') {
      const open = Tide.open(glyph, !state.high);
      classes.push(open ? 'dry' : 'water');
      names.push(text(glyph === '~' ? 'Low tide crossing' : 'High tide crossing'), text(open ? 'open next turn' : 'flooded next turn'));
    }
    if (glyph === 'o') {
      classes.push('anchor');
      names.push(text('Echo anchor'));
      if (tile === forecast) classes.push('energized');
    }
    if (glyph === '+') {
      const bridged = level.tiles[forecast] === 'o';
      classes.push('bridge');
      if (bridged) classes.push('energized');
      names.push(text(bridged ? 'Echo bridge, open next turn' : 'Echo bridge, needs the echo at an anchor'));
    }
    if (glyph === '*') {
      classes.push('bell');
      names.push(text('Tide bell, landing holds the current tide'));
    }
    if (glyph === '%') {
      const watched = Tide.gaze(level, tile, forecast);
      classes.push('gaze');
      if (watched) classes.push('watched');
      names.push(text(watched ? 'Watchful water, the echo is too close to cross' : 'Watchful water, open next turn'));
      button.append(art('eye-mark'));
    }
    if (glyph === '!') {
      classes.push('mail');
      if (!state.letter) button.append(art('mail-mark'));
      names.push(text(state.letter ? 'Dead letter collected' : 'Dead letter, only the echo can pick it up'));
    }
    if (seals[glyph]) {
      classes.push('seal');
      names.push(text('{0} seal', text(seals[glyph])));
    }
    if (bits) {
      const lit = Boolean(bits & state.lights);
      classes.push('lamp');
      if (lit) classes.push('lit');
      names.push(text(lit ? '{0} lantern, lit' : '{0} lantern', text(seals[glyph.toLowerCase()])));
    }
    if (glyph === 'X') {
      const ready = state.lights === level.target;
      classes.push('exit');
      if (ready) classes.push('open-exit');
      names.push(text(ready ? 'Open exit' : 'Locked exit'));
    }
    if (tokens[glyph]) button.append(art('board-token token-' + tokens[glyph]));
    if (glyphs[glyph]) button.append(art(bits ? 'glyph lamp-mark' : 'glyph', glyphs[glyph]));
    if (tile === forecast) {
      if (tile !== echo) classes.push('forecast');
      names.push(text('Echo lands here next turn'));
    }
    if (tile === echo) {
      button.append(art('echo token-echo', '◇'));
      names.push(text('Echo'));
    }
    if (tile === current) {
      button.append(art('agent token-courier', '✦'));
      names.push(text('Courier, hold one turn'));
      if (tile === echo) classes.push('overlap');
    }
    if (action >= 0 && action < 4 && glyph !== '#') classes.push('adjacent');
    if (!done && tile === target) {
      classes.push('guided-target');
      names.push(text('Suggested next move'));
    }

    button.className = classes.join(' ');
    button.tabIndex = !done && glyph !== '#' && action >= 0 ? 0 : -1;
    button.setAttribute('aria-label', text('Row {0}, column {1}', Math.floor(tile / level.width) + 1, tile % level.width + 1) +
      ', ' + (names.join(', ') || text('walkway')));
  }

  function render() {
    const done = cursor >= level.expected.length;
    const action = level.expected[cursor];
    const current = Tide.position(state);
    const echo = Tide.echo(level, state);
    const forecast = Tide.echo(level, state, 1);
    const target = targetTile(action, current);
    get('tide').textContent = text(state.high ? 'High' : 'Low');
    get('next-tide').textContent = '→ ' + text(state.high ? 'Low' : 'High');
    get('echo').textContent = text('{0} turns', level.lag);
    get('turns').textContent = text('{0} turns', state.turn);

    const hint = get('hint');
    const instruction = done ? local(level.ending) : local(level.steps[cursor] || level.intro);
    const message = notice ? notice + ' ' + instruction : instruction;
    if (hint.textContent !== message) hint.textContent = message;
    hint.classList.toggle('is-complete', done);
    get('undo').disabled = history.length === 0;
    get('restart').disabled = history.length === 0 && !notice;

    const next = get('next');
    next.hidden = !done;
    next.textContent = index === levels.length - 1
      ? local(['Return to the atlas →', '返回灯谱 →', '返回燈譜 →'])
      : local(['Next lesson →', '下一课 →', '下一課 →']);
    controls.forEach((button) => {
      button.disabled = done;
      button.classList.toggle('guided-control', !done && Number(button.dataset.action) === action);
    });

    tiles.forEach((_, tile) => renderTile(tile, current, echo, forecast, target, done));
  }

  function step(action) {
    if (cursor >= level.expected.length) return;
    const result = Tide.advance(level, state, action);
    const explanation = blocking[result.reason] ? text(blocking[result.reason]) : '';
    if (action !== level.expected[cursor] || !result.state) {
      notice = explanation || local(['Try the highlighted move.', '试试高亮提示的动作。', '試試高亮提示的動作。']);
      void AtlasSound.play(result.reason || 'wall');
      render();
      return;
    }

    const lit = state.lights !== result.state.lights;
    history.push(state);
    state = result.state;
    notice = explanation;
    cursor += 1;
    const cue = cursor === level.expected.length ? 'clear' : lit ? 'lamp' : action === 4 ? 'hold' : 'step';
    void AtlasSound.play(cue);
    if (cursor === level.expected.length && index + 1 < levels.length && unlocked === index) {
      unlocked += 1;
      renderTabs();
    }
    saveProgress();
    render();
  }

  function undo() {
    if (history.length === 0) return;
    state = history.pop();
    cursor -= 1;
    saveProgress();
    notice = '';
    void AtlasSound.play('undo');
    render();
  }

  try {
    const campaign = JSON.parse(localStorage.getItem('moth-and-tide.harbors.v1'));
    AtlasSound.setEnabled(campaign?.sound !== false);
    narrate = campaign?.sceneVoice !== false;
  } catch { /* Guide remains playable without persistent settings. */ }
  setLanguage();
  if (levels.length === 0) {
    get('hint').textContent = local(['Lesson data is unavailable.', '练习关卡暂不可用。', '練習關卡暫不可用。']);
    controls.forEach((button) => { button.disabled = true; });
    return;
  }

  loadProgress();
  setLesson(index, savedAttempt);
  film.querySelector('summary').addEventListener('click', () => {
    if (narrate && !film.open) void AtlasDub.prepare();
  });
  film.addEventListener('toggle',() => {
    stopFilm();
    if (film.open) {
      const part = cursor < level.expected.length ? 'intro' : 'ending';
      stopFilm = AtlasCinematics.play(get('lesson-cinema'),'guide-' + level.id + '-' + part,language(),{
        narrate, subtitle:get('lesson-subtitle')
      });
    }
  });
  controls.forEach((button) => button.addEventListener('click', () => step(Number(button.dataset.action))));
  get('undo').addEventListener('click', undo);
  get('restart').addEventListener('click', () => setLesson(index));
  get('next').addEventListener('click', () => {
    if (cursor < level.expected.length) return;
    if (index + 1 < levels.length) setLesson(index + 1);
    else location.assign('../index.html');
  });
  document.addEventListener('keydown', (event) => {
    if (event.altKey || event.ctrlKey || event.metaKey || event.shiftKey || event.repeat) return;
    const key = event.key.toLowerCase();
    const action = { arrowup:0, w:0, arrowright:1, d:1, arrowdown:2, s:2, arrowleft:3, a:3 }[key];
    if (action !== undefined || (key === ' ' && event.target.tagName !== 'BUTTON')) {
      event.preventDefault();
      step(action ?? 4);
    } else if (key === 'z') undo();
  });
})();
