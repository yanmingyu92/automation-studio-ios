(() => {
  'use strict';
  const {choose:localized, text:tr, language} = AtlasLocale;
  const levelName = (harbor) => localized([harbor.name, harbor.nameZh]);
  const levels = HARBORS.map(Tide.prepare);
  const get = (id) => document.getElementById(id);
  const board = get('board');
  const map = get('map');
  const comic = get('comic');
  const symbolBook = get('symbol-book');
  const instructions = get('instructions');
  const privacy = get('privacy-policy');
  const letterBook = get('letter-book');
  const score = get('score');
  const archiveBook = get('archive-book');
  const archiveWords = AtlasArchive.words;
  const decisionCard = get('decision-card');
  let stopComic = () => {};
  let comicEntry;
  let stopDecision = () => {};
  const dialogs = [map, comic, instructions, privacy, letterBook, decisionCard, archiveBook, symbolBook];
  const modalOpen = () => dialogs.some((dialog) => dialog.open);
  const guideSteps = [
    ['Light the lantern to open the gate. First, step onto the glowing seal.','点亮灯笼就能开门。先踩发光的铜印。','點亮燈籠就能開門。先踩發光的銅印。'],
    ['Move right again. Watch your echo appear behind you.','再往右一格。注意回声出现在你身后。'],
    ['Step onto the lantern. Your echo will reach the matching seal on this turn.','踏上灯笼。这一回合，回声会刚好抵达同形铜印。'],
    ['The lantern is lit. Walk through the open gate.','灯亮了。现在穿过打开的港门。']
  ];
  const ruleLines = [
    ['Tap a neighboring tile, swipe the board, or use the arrow buttons. Hold spends a turn in place. Undo rewinds one turn.','点相邻格、滑动棋盘或使用方向键。「等待」原地消耗一回合，「撤销」回到上一步。'],
    ['The echo repeats your past positions. The dotted ring shows where it goes on your next turn.','回声重复你走过的位置。虚线圈预告回声下一步会去哪。'],
    ['Light each lantern by stepping onto it as the echo reaches the copper seal with the same shape. Then use the gate.','让回声踩中铜印，同时让信使踏上同形灯笼。点亮所有灯笼后，从港门离开。'],
    ['Tide changes every turn. Look at the tile before landing. Echo bridges watch the anchor; tide bells hold the water when stepped onto.','潮位每步变化，先看下一步水况。回声踩锚时桥才会出现；踏上潮钟则让水位保持一拍。'],
    ['Dead letters are optional. Route your echo over an envelope and reach the gate to add it to your letterbook.','死信是支线。让回声踩到信封，再从港门离开，信才会收入信簿。']
  ];
  const moveButtons = [...document.querySelectorAll('[data-move]')];
  const progressKey = 'moth-and-tide.harbors.v1';
  const glyphs = { A:'○', B:'△', C:'□', a:'⊙', b:'▵', c:'▣', X:'▥', '~':'≈', '=':'∿', o:'⊕', '+':'╫', '*':'♧' };
  const marks = { a:'circle', b:'triangle', c:'square' };
  let progress = { current:0, best:{}, sound:true, music:true, voice:false, sceneVoice:true, guide:true, letters:{}, choices:{}, endings:{}, relics:{} };
  try {
    const saved = JSON.parse(localStorage.getItem(progressKey));
    if (saved && Number.isInteger(saved.current) && levels[saved.current] && saved.best) progress = {...progress,...saved};
  } catch { /* storage may be unavailable on file previews */ }
  let index, level, state, timeline, cells;
  let moves = '';
  let musicActivated = false;
  let scoreSource = '';
  let notice = '';
  let archiveNotice = [];
  let feedback = '';
  let swipe = null;
  let ignoreClick = false;

  function store() {
    progress.active = {harbor:index, layout:Tide.saveKey(level), moves};
    try { localStorage.setItem(progressKey, JSON.stringify(progress)); }
    catch { /* the current play session still works */ }
  }

  function updateScore() {
    if (!TIDE_MUSIC.harbor_score) return;
    if (!musicActivated || !progress.music || document.hidden) {
      score.pause();
      return;
    }
    const source = index === levels.length - 1 && TIDE_MUSIC.uncounted_score
      ? TIDE_MUSIC.uncounted_score
      : TIDE_MUSIC.harbor_score;
    if (source !== scoreSource) {
      score.src = source;
      scoreSource = source;
      }
    score.volume = progress.sceneVoice && (comic.open || decisionCard.open) ? .35 : .72;
    if (score.paused) void score.play().catch(() => {});
  }

  function setLevel(next, message = '', active) {
    index = next;
    level = levels[index];
    const restored = active?.harbor === index && active.layout === Tide.saveKey(level)
      ? Tide.restore(level, active.moves) : null;
    state = restored?.state ?? Tide.initial(level);
    timeline = restored?.timeline ?? [];
    moves = restored ? active.moves : '';
    notice = message;
    archiveNotice = [];
    feedback = '';
    AtlasFeedback.hide();
    AtlasFeedback.stopVoice();
    progress.current = index;
    store();
    board.style.setProperty('--cols', level.width);
    cells = [...level.tiles].map((tile, i) => {
      const cell = document.createElement('button');
      cell.type = 'button';
      if (tile === '#') {
        cell.disabled = true;
        cell.setAttribute('aria-hidden', 'true');
      }
      cell.addEventListener('click', () => {
        if (ignoreClick) return;
        const action = actionTo(i);
        if (action >= 0) step(action);
      });
      return cell;
    });
    board.replaceChildren(...cells);
    updateScore();
    render();
  }

  function actionTo(tile) {
    const current = Tide.position(state);
    const dx = tile % level.width - current % level.width;
    const dy = Math.floor(tile / level.width) - Math.floor(current / level.width);
    return Tide.actions.findIndex(([x, y]) => x === dx && y === dy);
  }

  function part(text, className) {
    const element = document.createElement('span');
    element.textContent = text;
    element.className = className;
    element.setAttribute('aria-hidden', 'true');
    return element;
  }

  function guide() {
    if (index !== 0 || !progress.guide || state.won) return null;
    const offset = Tide.position(state) - level.start;
    if (state.lights === level.target && offset === 3) return {target:level.start + 4, text:guideSteps[3]};
    if (offset >= 0 && offset < 2) return {target:level.start + offset + 1, text:guideSteps[offset]};
    if (offset === 2 && Tide.echo(level, state, 1) === level.start + 1) return {target:level.start + 3, text:guideSteps[2]};
    return {target:-1, text:['Use Undo if you lost the timing. You can also walk back to the seal and start the approach again.','如果走乱了回合，可以撤销。也可以走回铜印，再从那里重新出发。']};
  }

  function prepareLanguage() {
    document.documentElement.lang = language();
    document.title = tr('Siltmoth’s Lantern Atlas');
    const english = language() === 'en';
    get('title-name').textContent = english ? 'Siltmoth’s' : document.title;
    get('title-break').hidden = !english;
    get('title-subtitle').hidden = !english;
    const textLabels = {
      watch:'▶ Scene', help:'Rules', 'tide-label':'Tide', 'echo-label':'Echo', 'courier-legend':'Courier',
      'echo-legend':'Echo', undo:'↶ Undo', restart:'↺ Restart', letters:'Letters',
      'map-title':'Harbors', 'close-map':'Close', 'instructions-title':'How to play',
      'close-help':'Close', 'start-guide':'Play guide →', 'open-guide':'Play guide →', 'letter-book-title':'Dead letters', 'close-letters':'Close',
      'open-privacy':'Privacy policy', 'privacy-title':'Privacy policy', 'close-privacy':'Close',
      'decision-title':'Story decision', 'close-decision':'Close'
    };
    for (const [id, label] of Object.entries(textLabels)) get(id).textContent = tr(label);
    for (const [id, key] of Object.entries({
      'archive-label':'archive', 'archive-title':'title', 'commission-title':'commissions', 'relic-title':'evidence',
    })) get(id).textContent = localized(archiveWords[key]);
    get('close-archive').textContent = tr('Close');
    get('close-symbols').textContent = tr('Close');
    get('symbol-title').textContent = localized(['Chart marks','海图符号','海圖符號']);
    get('chart-key').setAttribute('aria-label',get('symbol-title').textContent);
    get('replay-title').textContent = localized(['Replays','回放','重播']);
    get('restart-comic').textContent = localized(['↺ Replay','↺ 重播','↺ 重播']);
    get('first-step').textContent = localized(['Step right →','向右一步 →','向右一步 →']);
    get('harbors').firstChild.textContent = tr('Harbors') + ' ';
    const accessible = {help:'How to play',board:'Harbor board',movement:'Movement controls'};
    for (const [id, label] of Object.entries(accessible)) get(id).setAttribute('aria-label', tr(label));
    for (const button of moveButtons) {
      const input = Number(button.dataset.move);
      button.setAttribute('aria-label', tr(['Move up','Move right','Move down','Move left','Wait one turn'][input]));
      if (input === 4) button.textContent = tr('◌ Hold');
    }
  }

  function branchStatus() {
    const decision = AtlasStory.decisionAt(index);
    const button = get('story-choice');
    const ending = index + 1 === levels.length && progress.best[index];
    button.hidden = !ending && (!decision || !progress.best[index]);
    if (ending) button.textContent = tr('Read ending');
    if (decision) button.textContent = tr(progress.choices[decision.id] === undefined ? 'Decision' : 'Change decision');
  }

  function render() {
    document.body.dataset.harbor = String(index);
    document.body.classList.toggle('other-harbor', index >= 5);
    const courier = Tide.position(state);
    const echo = Tide.echo(level, state);
    const forecast = Tide.echo(level, state, 1);
    const high = state.high;
    const ready = state.lights === level.target;
    get('chapter').textContent = tr('Harbor {0} / {1}', index + 1, levels.length);
    get('harbor-name').textContent = levelName(level);
    branchStatus();
    const anchors = get('anchor-readout');
    anchors.hidden = Object.keys(progress.choices).length === 0;
    if (!anchors.hidden) {
      anchors.textContent = anchorReadout(progress.choices);
      anchors.dataset.risk = AtlasStory.consequence(progress.choices) || 'safe';
    }
    const guidance = guide();
    const intro = get('intro');
    intro.classList.toggle('guided', !!guidance);
    const hint = guidance ? localized(guidance.text) : localized([level.intro, level.introZh]);
    if (intro.textContent !== hint) intro.textContent = hint;
    const firstStep = Boolean(guidance && state.turn === 0);
    get('first-step').hidden = !firstStep;
    get('start-guide').hidden = index !== 0 || state.turn !== 0;
    const guideStep = get('guide-step');
    guideStep.hidden = !guidance;
    if (guidance) guideStep.textContent = localized(['First delivery','第一封信','第一封信']) +
      ' · ' + Math.min(state.turn + 1, 4) + '/4';
    const objective = get('mail-objective');
    objective.hidden = !level.mailFrom;
    if (level.mailFrom) {
      objective.classList.toggle('collected', state.letter);
      objective.textContent = state.won && state.letter ? localized(['Letter archived', '死信已归档'])
        : state.letter ? localized(['Letter found · carry it to the gate', '已拾到死信 · 从港门离开以归档'])
        : localized(['Side route · let your echo visit the envelope', '支线 · 让回声去信封所在的格子']);
    }
    get('toggle-guide').textContent = progress.guide ? localized(['Hide first-harbor guide','关闭首关引导']) : localized(['Show first-harbor guide','开启首关引导']);
    const story = get('story');
    story.textContent = passage();
    get('lag').textContent = tr('{0} turns', level.lag);
    get('turns').dataset.value = state.turn;
    get('turns').textContent = tr('{0} turns', state.turn);
    get('par').textContent = tr('· Par {0}', level.par);
    const voice = get('toggle-voice');
    voice.hidden = !AtlasFeedback.canSpeak;
    voice.setAttribute('aria-pressed',String(progress.voice));
    voice.textContent = localized(progress.voice ?
      ['System voice on','系统语音已开','系統語音已開'] : ['System voice off','系统语音已关','系統語音已關']);
    get('sound').textContent = tr(progress.sound ? 'Sound on' : 'Sound off');
    get('sound').setAttribute('aria-pressed', String(progress.sound));
    get('music').hidden = !TIDE_MUSIC.harbor_score;
    get('music').textContent = tr(progress.music ? 'Music on' : 'Music off');
    get('music').setAttribute('aria-pressed', String(progress.music));
    get('tide').textContent = tr(high ? 'High' : 'Low');
    get('tide').classList.toggle('high', high);
    get('next-tide').textContent = '→ ' + tr(high ? 'Low' : 'High');
    const instrument = get('instrument');
    instrument.dataset.tide = high ? 'high' : 'low';
    instrument.dataset.guided = String(Boolean(guidance));
    instrument.dataset.briefing = String(state.turn === 0 && [1, 6, 7, 8].includes(index));
    instrument.dataset.exit = ready ? 'open' : 'closed';
    instrument.dataset.feedback = feedback;
    const relic = ATLAS_RELICS[index];
    const hasEvidence = Boolean(progress.relics[index]);
    instrument.dataset.evidence = hasEvidence ? 'filed' : 'unfiled';
    renderArchiveNotice();
    const echoMarks = get('echo-marks');
    const echoPhase = Math.min(state.turn, level.lag);
    echoMarks.replaceChildren(...Array.from({length:level.lag},
      (_,step) => part('', step < echoPhase ? 'echo-mark filled' : 'echo-mark')));
    get('message').textContent = notice;
    const lightReadout = get('lights');
    const lamps = ['A','B','C'].filter((lamp) => level.target & Tide.bit(lamp));
    const numLit = lamps.filter((lamp) => state.lights & Tide.bit(lamp)).length;
    lightReadout.setAttribute('aria-label', tr('{0} of {1} lanterns lit', numLit, lamps.length));
    lightReadout.replaceChildren(...lamps.map((lamp) =>
      part(glyphs[lamp], state.lights & Tide.bit(lamp) ? 'lantern-mark lit' : 'lantern-mark unlit')));
    get('undo').disabled = timeline.length === 0;
    get('restart').disabled = state.turn === 0;
    get('continue').hidden = !state.won;
    get('continue').textContent = tr(index + 1 === levels.length ? 'Ending →' : 'Next harbor →');
    moveButtons.forEach((button) => { button.disabled = state.won; });

    for (const [i, cell] of cells.entries()) {
      const tile = level.tiles[i];
      const classes = ['tile'];
      const names = [];
      const lamp = Tide.bit(tile);
      if (tile === '#') classes.push('wall');
      if (tile === '~' || tile === '=') {
        const dry = Tide.open(tile, !high);
        classes.push(dry ? 'dry' : 'water');
        names.push(tr(tile === '~' ? 'Low tide crossing' : 'High tide crossing') + ', ' + tr(dry ? 'open next turn' : 'flooded next turn'));
      }
      if (tile === 'o') {
        classes.push('anchor');
        names.push(tr('Echo anchor'));
        if (forecast === i) classes.push('energized');
      }
      if (tile === '+') {
        classes.push('bridge');
        const bridged = level.tiles[forecast] === 'o';
        names.push(tr(bridged ? 'Echo bridge, open next turn' : 'Echo bridge, needs the echo at an anchor'));
        if (bridged) classes.push('energized');
      }
      if (tile === '%') {
        classes.push('gaze');
        const watched = Tide.gaze(level, i, forecast);
        if (watched) classes.push('watched');
        names.push(tr(watched ? 'Watchful water, the echo is too close to cross' : 'Watchful water, open next turn'));
      }
      if (tile === '!') {
        classes.push('mail');
        if (state.letter) classes.push('delivered');
        names.push(tr(state.letter ? 'Dead letter collected' : 'Dead letter, only the echo can pick it up'));
      }
      if (tile === '*') {
        classes.push('bell');
        names.push(tr('Tide bell, landing holds the current tide'));
      }
      if (marks[tile]) {
        classes.push('seal');
        names.push(tr('{0} seal', tr(marks[tile])));
      }
      if (lamp) {
        classes.push('lamp');
        if (state.lights & lamp) classes.push('lit');
        names.push(tr(state.lights & lamp ? '{0} lantern, lit' : '{0} lantern', tr(marks[tile.toLowerCase()])));
      }
      if (tile === 'X') {
        classes.push('exit');
        if (ready) classes.push('open-exit');
        names.push(tr(ready ? 'Open exit' : 'Locked exit'));
      }
      const action = actionTo(i);
      if (action >= 0 && action < 4 && tile !== '#') classes.push('adjacent');
      if (i === forecast) {
        if (i !== echo) classes.push('forecast');
        names.push(tr('Echo lands here next turn'));
      }
      if (i === guidance?.target) { classes.push('guided-target'); names.push(tr('Suggested next move')); }
      if (i === courier && i === echo) classes.push('overlap');
      cell.className = classes.join(' ');
      cell.tabIndex = action >= 0 && !state.won && tile !== '#' ? 0 : -1;
      cell.replaceChildren();
      const token = lamp ? 'lamp' : {o:'anchor', '*':'bell', X:'gate'}[tile];
      if (token) cell.append(part('', 'board-token token-' + token));
      if (glyphs[tile] && (!token || lamp)) cell.append(part(glyphs[tile], lamp ? 'glyph lamp-mark' : 'glyph'));
      if (tile === '%') cell.append(part('', 'eye-mark'));
      if (tile === '!' && !state.letter) cell.append(part('', 'mail-mark'));
      if (AtlasArchive.spot(relic, level, i)) cell.append(part(relic.sigil, hasEvidence ? 'relic-trace filed' : 'relic-trace'));
      if (i === echo) { cell.append(part('◇', 'echo token-echo')); names.push(tr('Echo')); }
      if (i === courier) { cell.append(part('✦', 'agent token-courier')); names.push(tr('Courier, hold one turn')); }
      cell.setAttribute('aria-label', tr('Row {0}, column {1}', Math.floor(i / level.width) + 1, i % level.width + 1) +
        ', ' + (names.join(', ') || tr('walkway')));
    }
  }

  function step(action) {
    if (modalOpen() || state.won) return;
    archiveNotice = [];
    feedback = '';
    const result = Tide.advance(level, state, action);
    if (!result.state) {
      feedback = 'blocked';
      notice = tr({water:'That crossing will be flooded. Try holding on dry ground.', gaze:'The eye sees your echo. Keep it at least three steps away.', bridge:'The echo must reach the anchor as you step onto the bridge.', gate:'Light every lantern to open the harbor gate.', wall:'A wall blocks the way.'}[result.reason] || '');
      signal(result.reason);
      render();
      return;
    }
    const lit = result.state.lights !== state.lights;
    const found = result.state.letter && !state.letter;
    const rang = action !== 4 && level.tiles[Tide.position(result.state)] === '*';
    const relic = ATLAS_RELICS[index];
    const recovered = !progress.relics[index] && AtlasArchive.matches(relic, level, state, result.state);
    const previousSeals = recovered || result.state.won ? earnedSeals() : null;
    const tideChanged = result.state.high !== state.high;
    timeline.push(state);
    moves += action;
    state = result.state;
    animateTide(tideChanged);
    if (recovered) {
      progress.relics[index] = true;
      archiveNotice.push({kind:'recovered', name:relic.name});
      feedback = 'earned';
    } else if (lit || rang) feedback = 'lit';
    notice = tr(lit ? 'Lantern lit. The echo held its seal.' : rang ? 'Tide bell rang. The water holds for one turn.' : '');
    const tile = level.tiles[Tide.position(state)];
    const lamp = Tide.bit(tile);
    if (lit) {
      const record = AtlasSymbols.lamp(tile);
      if (record) notice += ' · ' + localized(record.name);
    }
    if (!notice && lamp && !(state.lights & lamp) && action !== 4) {
      notice = localized([
        'The lantern is waiting for your echo to land on the matching seal. You can undo this turn.',
        '灯还在等回声踩中同形铜印。可以撤销这一步。',
        '燈還在等回聲踩中同形銅印。可以撤銷這一步。',
      ]);
    }
    if (found && !notice) notice = localized(['The echo retrieved a dead letter.', '回声拾到了一封死信。']);
    if (state.won) {
      const best = progress.best[index];
      progress.best[index] = best ? Math.min(best, state.turn) : state.turn;
      if (state.letter) progress.letters[index] = true;
      feedback = 'earned';
      notice = levels.every((_, i) => progress.best[i])
        ? tr('All {0} harbors are lit.', levels.length)
        : tr(state.turn <= level.par ? 'Harbor lit in {0} turns · Par achieved.' : 'Harbor lit in {0} turns.', state.turn);
      if (best && state.turn < best) notice += ' ' + localized(['New best route.', '刷新最佳路线。']);
    }
    const cue = state.won ? 'clear' : rang ? 'bell' : recovered ? 'relic' : lit ? 'lamp'
      : found ? 'letter' : action === 4 ? 'hold' : 'step';
    signal(cue);
    if (previousSeals) {
      announceSeals(previousSeals);
    }
    store();
    render();
  }

  function signal(cue) {
    void AtlasSound.play(cue);
    AtlasFeedback.flash(cue, progress.voice);
  }

  let tideAnimation;
  function animateTide(changed) {
    if (matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    tideAnimation?.cancel();
    const icon = get('tide-hourglass');
    tideAnimation = icon.animate(changed ? [
      {transform:'rotate(-180deg)', opacity:.85}, {transform:'rotate(0deg)', opacity:1},
    ] : [
      {filter:'brightness(1)'}, {filter:'brightness(1.8)'}, {filter:'brightness(1)'},
    ], {duration:changed ? 275 : 420, easing:'ease-out'});
  }

  function undo() {
    if (!timeline.length) return;
    const previous = timeline.pop();
    moves = moves.slice(0, -1);
    if (previous.high !== state.high) animateTide(true);
    state = previous;
    feedback = '';
    archiveNotice = [];
    notice = tr('One turn rewound.');
    void AtlasSound.play('undo');
    AtlasFeedback.hide();
    AtlasFeedback.stopVoice();
    store();
    render();
  }

  function passage() {
    return localized(AtlasStory.passage(index, state.won, progress.choices) ||
      ['','']);
  }

  function showComic(arriving = false, showEnding = false) {
    const finale = index + 1 === levels.length && (state.won || showEnding) ? AtlasStory.finale(progress.choices) : null;
    if (finale) {
      const previousSeals = earnedSeals();
      progress.endings[AtlasStory.finaleId(progress.choices)] = true;
      announceSeals(previousSeals);
      store();
      renderArchiveNotice();
    }
    const phase = state.won ? 'closing' : 'opening';
    const scene = finale ? 'ending-' + AtlasStory.finaleId(progress.choices) : phase + '-' + String(index+1).padStart(2,'0');
    const fate = finale && AtlasStory.consequence(progress.choices);
    openComic(scene, index, finale ? localized(finale.title) : levelName(level),
      finale ? localized(finale.body) : passage(), finale?.consequence ? localized(finale.consequence) : '',
      arriving ? tr('Enter harbor →') : tr('Return to harbor →'));
    void AtlasSound.play(fate === 'bound' ? 'bell' : fate === 'unreturned' ? 'gaze' : 'page');
  }

  function openComic(entry, harbor, title, caption, consequence, closeLabel) {
    comicEntry = entry;
    get('comic-title').textContent = title;
    get('comic-chapter').textContent = tr('Harbor {0} / {1}', harbor + 1, levels.length);
    get('comic-caption').textContent = caption;
    const outcome = get('ending-consequence');
    outcome.textContent = consequence;
    outcome.hidden = !consequence;
    get('close-comic').textContent = closeLabel;
    comic.dataset.harbor = String(harbor);
    AtlasFeedback.hide();
    AtlasVoice.stop();
    comic.showModal();
    restartComic();
  }

  function restartComic() {
    stopComic();
    const voice = get('comic-voice');
    const narrate = progress.sceneVoice;
    voice.hidden = !AtlasDub.available && !AtlasVoice.available;
    voice.setAttribute('aria-pressed', String(narrate));
    voice.textContent = localized(narrate ? ['English voice on','英文配音开','英文配音開']
      : ['English voice off','英文配音关','英文配音關']);
    stopComic = AtlasCinematics.play(get('comic-cinema'),comicEntry,language(),{
      narrate, subtitle:get('comic-subtitle')
    });
    updateScore();
  }

  function anchorReadout(choices) {
    return localized(['Memory anchors','记忆锚点','記憶錨點']) + ' · ' +
      AtlasStory.anchors(choices) + '/' + AtlasStory.maxAnchors;
  }

  function openDecision() {
    const decision = AtlasStory.decisionAt(index);
    if (!decision || !progress.best[index]) return;
    get('decision-prompt').textContent = localized(decision.prompt);
    get('mind-rule').textContent = localized([
      'Keep at least two anchors to leave a way back to human form. One may leave you a moth. At zero, the harbor keeps you.',
      '至少留下两枚锚点，才有变回人的机会。只剩一枚，可能再也变不回人。全部失去，港口会把你永远留下。',
      '至少留下兩枚錨點，才有變回人的機會。只剩一枚，可能再也變不回人。全部失去，港口會把你永遠留下。',
    ]);
    const response = get('decision-reply');
    const presentChoice = () => {
      const chosen = decision.options[progress.choices[decision.id]];
      const count = AtlasStory.anchors(progress.choices);
      const readout = get('mind-readout');
      readout.textContent = anchorReadout(progress.choices);
      get('mind-meter').dataset.risk = AtlasStory.consequence(progress.choices) || 'safe';
      get('mind-gauges').replaceChildren(...Array.from({length:AtlasStory.maxAnchors},
        (_, i) => part('', i < count ? 'mind-anchor filled' : 'mind-anchor')));
      response.hidden = !chosen;
      get('decision-media').hidden = !chosen;
      response.textContent = chosen ? localized(chosen.reply) : '';
      stopDecision();
      if (chosen) stopDecision = AtlasCinematics.play(get('decision-cinema'),
        'choice-' + decision.id + '-' + progress.choices[decision.id],language(),{
          narrate:progress.sceneVoice, subtitle:get('decision-subtitle')
        });
    };
    const choices = decision.options.map((option, choice) => {
      const button = document.createElement('button');
      button.className = 'map-item';
      button.type = 'button';
      const label = document.createElement('strong');
      const impact = document.createElement('small');
      label.textContent = localized(option.label);
      button.append(label, impact);
      const predicted = {...progress.choices, [decision.id]:choice};
      const projected = AtlasStory.anchors(predicted);
      const risk = AtlasStory.consequence(predicted);
      button.dataset.risk = risk || 'safe';
      const note = localized(option.anchorNote);
      impact.textContent = note + ' · ' + projected + '/' + AtlasStory.maxAnchors;
      const update = () => button.setAttribute('aria-pressed', String(progress.choices[decision.id] === choice));
      button.addEventListener('click', () => {
        progress.choices[decision.id] = choice;
        store();
        for (const [i, element] of choices.entries()) element.setAttribute('aria-pressed', String(i === choice));
        presentChoice();
        render();
      });
      update();
      return button;
    });
    get('decision-options').replaceChildren(...choices);
    presentChoice();
    decisionCard.showModal();
    updateScore();
  }

  function openMap() {
    get('map-progress').textContent = tr('{0}/{1} harbors · {2}/{3} letters · {4} endings',
      Object.keys(progress.best).length, levels.length, Object.keys(progress.letters).length,
      levels.filter((harbor) => harbor.mailFrom).length, Object.keys(progress.endings).length);
    get('harbor-list').replaceChildren(...levels.map((harbor, i) => {
      const button = document.createElement('button');
      const title = document.createElement('span');
      const score = document.createElement('small');
      if (harbor.par >= progress.best[i]) button.dataset.par = 'met';
      title.textContent = (i + 1) + '. ' + levelName(harbor) + (progress.letters[i] ? ' ✉' : '');
      score.textContent = progress.best[i] ? tr('Best {0}', progress.best[i]) : tr('Par {0}', harbor.par);
      button.className = 'map-item';
      button.type = 'button';
      if (progress.relics[i]) title.append(part(' ' + ATLAS_RELICS[i].sigil, 'map-evidence'));
      button.append(title, score);
      if (i === index) button.setAttribute('aria-current', 'true');
      button.addEventListener('click', () => {
        map.close();
        if (i !== index) setLevel(i);
      });
      return button;
    }));
    map.showModal();
  }

  function openSymbols() {
    get('symbol-harbor').textContent = levelName(level);
    const signs = AtlasSymbols.atHarbor(level).map((sign) => {
      const row = document.createElement('article');
      const content = document.createElement('div');
      const heading = document.createElement('h3');
      const rule = document.createElement('p');
      const lore = document.createElement('p');
      heading.textContent = localized(sign.name);
      rule.textContent = localized(sign.rule);
      lore.textContent = localized(sign.lore);
      lore.className = 'mark-lore';
      content.append(heading,rule,lore);
      row.append(part(sign.mark,'chart-mark'),content);
      return row;
    });
    get('symbol-list').replaceChildren(...signs);
    symbolBook.showModal();
  }

  function openInstructions() {
    const items = ruleLines.map((rule) => {
      const line = document.createElement('p');
      line.textContent = localized(rule);
      return line;
    });
    get('rules-content').replaceChildren(...items);
    instructions.showModal();
  }

  function openLetters() {
    const entries = levels.flatMap((harbor, i) => {
      if (!harbor.mailFrom) return [];
      const card = document.createElement('article');
      const title = document.createElement('h3');
      const text = document.createElement('p');
      const collected = progress.letters[i];
      title.textContent = collected ? localized([harbor.mailFrom, harbor.mailFromZh]) : levelName(harbor);
      text.textContent = collected ? localized([harbor.mailText, harbor.mailTextZh])
        : localized(['Unclaimed · send your echo to the envelope in this harbor.', '未领取 · 让回声去这个港口的信封处。']);
      card.append(title, text);
      if (collected) card.append(artifactButton(i,'letter',title.textContent,text.textContent));
      return [card];
    });
    get('letter-list').replaceChildren(...entries);
    letterBook.showModal();
  }

  function earnedSeals() {
    return new Set(AtlasArchive.seals(levels, progress).filter((seal) => seal.earned).map((seal) => seal.id));
  }

  function announceSeals(previous) {
    for (const seal of AtlasArchive.seals(levels, progress)) {
      if (seal.earned && !previous.has(seal.id)) archiveNotice.push({kind:'sealed', name:seal.name});
    }
  }

  function renderArchiveNotice() {
    const seals = AtlasArchive.seals(levels, progress);
    const total = seals.filter((seal) => seal.earned).length;
    get('archive-count').textContent = total ? String(total) : '';
    get('archive').setAttribute('aria-label', localized(archiveWords.archive) + ' · ' +
      total + '/' + seals.length);
    const archiveStatus = get('archive-notice');
    const status = archiveNotice.map(({kind, name}) => localized(archiveWords[kind]) + ' · ' + localized(name)).join(' / ');
    archiveStatus.hidden = !status;
    if (archiveStatus.textContent !== status) archiveStatus.textContent = status;
  }

  function archiveEntry(sigil, title, description, stamp, filed) {
    const card = document.createElement('article');
    const heading = document.createElement('h4');
    const copy = document.createElement('p');
    const number = document.createElement('small');
    card.dataset.filed = String(filed);
    heading.textContent = title;
    copy.textContent = description;
    number.textContent = stamp;
    const label = document.createElement('div');
    label.className = 'archive-entry-text';
    label.append(heading, copy);
    card.append(part(sigil, 'archive-stamp'), label, number);
    return card;
  }

  function archiveSection(selected) {
    for (const [button, list] of [['relic-title','relic-list'],['commission-title','commission-list'],['replay-title','replay-list']]) {
      get(button).setAttribute('aria-pressed',String(button === selected));
      get(list).hidden = button !== selected;
    }
    if (selected === 'replay-title') renderReplays();
    archiveBook.scrollTop = 0;
  }

  function artifactButton(harbor, kind, title, description, sigil, listing = false) {
    const button = document.createElement('button');
    button.type = 'button';
    button.className = listing ? 'map-item' : 'quiet artifact-replay';
    const prefix = localized(['▶ Replay','▶ 回放','▶ 重播']);
    button.textContent = listing ? title + ' ▶' : prefix;
    button.setAttribute('aria-label',prefix + ' · ' + title);
    const narration = kind === 'letter' ? levels[harbor].mailText : ATLAS_RELICS[harbor].story[0];
    button.addEventListener('click', () => openComic(AtlasReplay.artifact(harbor,kind,title,narration,sigil),
      harbor,title,description,'',tr('Close')));
    return button;
  }

  function renderReplays() {
    const entries = AtlasReplay.unlocked(progress);
    const options = entries.map((scene) => {
      const harbor = AtlasReplay.harborOf(scene,index);
      const finale = scene.id.startsWith('ending-') ?
        ATLAS_NARRATIVE.finales[scene.id.slice(7)] || ATLAS_NARRATIVE.fallback : null;
      const decision = ATLAS_NARRATIVE.decisions.find((d) => scene.id.startsWith('choice-' + d.id + '-'));
      const choice = decision?.options[Number(scene.id.at(-1))];
      const group = scene.group;
      const label = group === 'opening' ? localized(['Opening','开场','開場'])
        : group === 'closing' ? localized(['Closing','收尾','收尾'])
        : group === 'guide' ? localized(['Courier lesson','信使练习','信使練習'])
        : finale ? localized(['Ending','结局','結局']) : localized(['Decision','抉择','抉擇']);
      const lesson = group === 'guide' ? GUIDE_LEVELS.find((item) => scene.id.startsWith('guide-' + item.id + '-')) : null;
      const title = finale ? localized(finale.title) : choice ? localized(choice.label)
        : lesson ? localized(lesson.name) : levelName(levels[harbor]);
      const button = document.createElement('button');
      button.className = 'map-item';
      button.type = 'button';
      button.dataset.scene = scene.id;
      const heading = document.createElement('span');
      const category = document.createElement('small');
      heading.textContent = title;
      category.textContent = label + ' ▶';
      button.append(heading,category);
      button.addEventListener('click', () => openComic(scene.id,harbor,title,localized([scene.en,scene.zh]),
        finale?.consequence ? localized(finale.consequence) : '',tr('Close')));
      return button;
    });
    const objects = levels.flatMap((harbor, i) => {
      const relic = ATLAS_RELICS[i];
      const cards = [];
      if (progress.relics[i]) cards.push(artifactButton(i,'relic',localized(relic.name),localized(relic.story),relic.sigil,true));
      if (progress.letters[i] && harbor.mailFrom) cards.push(artifactButton(i,'letter',
        localized([harbor.mailFrom,harbor.mailFromZh]),localized([harbor.mailText,harbor.mailTextZh]),null,true));
      return cards;
    });
    const heading = document.createElement('h3');
    heading.className = 'replay-heading';
    heading.textContent = localized(['Collected evidence and letters','已收集的物证与死信','已收集的物證與死信']);
    get('replay-list').replaceChildren(...options, ...(objects.length ? [heading,...objects] : []));
  }

  function openArchive() {
    get('commission-list').replaceChildren(...AtlasArchive.seals(levels, progress).map((seal) =>
      archiveEntry(seal.sigil, localized(seal.name), localized(seal.goal),
        seal.current + '/' + seal.target, seal.earned)));
    const order = [index, ...levels.keys()].filter((i, at) => at === 0 || i !== index);
    get('relic-list').replaceChildren(...order.map((i) => {
      const relic = ATLAS_RELICS[i];
      const filed = Boolean(progress.relics[i]);
      const title = filed ? localized(relic.name) : levelName(levels[i]);
      const card = archiveEntry(relic.sigil, title, localized(filed ? relic.story : relic.clue),
        String(i + 1).padStart(2, '0'), filed);
      card.dataset.harbor = String(i);
      if (i === index) card.setAttribute('aria-current', 'location');
      if (filed) card.querySelector('.archive-entry-text').append(artifactButton(i,'relic',title,
        localized(relic.story),relic.sigil));
      return card;
    }));
    archiveBook.showModal();
    archiveSection('relic-title');
  }

  get('archive').addEventListener('click', openArchive);
  for (const id of ['relic-title','commission-title','replay-title']) {
    get(id).addEventListener('click', () => archiveSection(id));
  }
  get('close-archive').addEventListener('click', () => archiveBook.close());
  get('chart-key').addEventListener('click',openSymbols);
  get('close-symbols').addEventListener('click',() => symbolBook.close());
  get('help').addEventListener('click', openInstructions);
  get('close-help').addEventListener('click', () => instructions.close());
  get('open-privacy').addEventListener('click', (event) => {
    event.preventDefault();
    get('privacy-copy').replaceChildren(...[
      [
        'Siltmoth’s Lantern Atlas does not collect, transmit, or share your data. The game has no accounts, ads, analytics, or tracking.',
        '《汐蛾灯谱》不收集、传输或共享你的数据。游戏没有账号、广告、分析统计或追踪功能。',
        '《汐蛾燈譜》不收集、傳輸或分享你的資料。遊戲沒有帳號、廣告、分析統計或追蹤功能。',
      ],
      [
        'Your progress, discoveries, choices, and settings stay in the app’s local storage on your device. The game keeps them until you delete the app. If you play in a browser, clear the site data to remove them.',
        '进度、发现、剧情选择和设置保存在设备上的应用存储中，删除应用即可移除。若使用浏览器游玩，可清除站点数据。',
        '進度、發現、劇情選擇和設定保存在裝置上的應用程式儲存空間中，刪除應用程式即可移除。若使用瀏覽器遊玩，可清除網站資料。',
      ],
      [
        'English narration is bundled with the game. When system speech is used, the game passes prepared lines to the device’s speech synthesizer. The game never records audio.',
        '英文配音随游戏打包。使用系统语音时，游戏将预写台词交给设备的语音合成器。游戏不会录音。',
        '英文配音隨遊戲一併提供。使用系統語音時，遊戲將預先寫好的台詞交給裝置的語音合成器。遊戲不會錄音。',
      ],
    ].map((pair) => {
      const paragraph = document.createElement('p');
      paragraph.textContent = localized(pair);
      return paragraph;
    }));
    privacy.showModal();
  });
  get('close-privacy').addEventListener('click', () => privacy.close());
  get('letters').addEventListener('click', openLetters);
  get('close-letters').addEventListener('click', () => letterBook.close());
  get('toggle-voice').addEventListener('click', () => {
    progress.voice = !progress.voice;
    store();
    if (progress.voice) AtlasFeedback.say(localized(['The atlas is listening.','灯谱在听。','燈譜在聽。']),true);
    else AtlasFeedback.stopVoice();
    render();
  });
  get('toggle-guide').addEventListener('click', () => {
    progress.guide = !progress.guide;
    store();
    render();
  });

  get('first-step').addEventListener('click', () => {
    if (index === 0 && state.turn === 0 && guide()) {
      step(1);
      moveButtons.find((button) => button.dataset.move === '1')?.focus({preventScroll:true});
    }
  });
  moveButtons.forEach((button) => button.addEventListener('click', () => step(Number(button.dataset.move))));
  get('undo').addEventListener('click', undo);
  get('restart').addEventListener('click', () => setLevel(index, tr('Harbor reset.')));
  get('continue').addEventListener('click', () => {
    if (index + 1 === levels.length) {
      showComic();
    } else {
      setLevel(index + 1);
      showComic(true);
    }
  });
  get('watch').addEventListener('click', () => showComic());
  get('close-comic').addEventListener('click', () => comic.close());
  get('restart-comic').addEventListener('click',restartComic);
  get('comic-voice').addEventListener('click', () => {
    progress.sceneVoice = !progress.sceneVoice;
    store();
    restartComic();
  });
  comic.addEventListener('close',() => {
    if (!comic.open) {
      stopComic();
      AtlasFeedback.stopVoice();
      updateScore();
    }
  });
  decisionCard.addEventListener('close',() => {
    if (!decisionCard.open) {
      stopDecision();
      updateScore();
    }
  });
  get('story-choice').addEventListener('click', () => {
    if (index + 1 === levels.length) showComic(false, true);
    else openDecision();
  });
  get('close-decision').addEventListener('click', () => decisionCard.close());
  get('harbors').addEventListener('click', openMap);
  get('close-map').addEventListener('click', () => map.close());
  get('music').addEventListener('click', () => {
    progress.music = !progress.music;
    musicActivated = true;
    store();
    updateScore();
    render();
  });
  document.addEventListener('click', (event) => {
    if (!event.isTrusted || event.target.closest('#music')) return;
    musicActivated = true;
    updateScore();
  }, {capture:true});
  document.addEventListener('visibilitychange', () => {
    if (document.hidden) AtlasFeedback.stopVoice();
    updateScore();
  });
  get('sound').addEventListener('click', () => {
    progress.sound = !progress.sound;
    store();
    AtlasSound.setEnabled(progress.sound);
    void AtlasSound.play('toggle');
    render();
  });
  document.addEventListener('keydown', (event) => {
    if (modalOpen() || event.shiftKey || event.ctrlKey || event.metaKey || event.altKey || event.repeat) return;
    if (event.isTrusted && !musicActivated) {
      musicActivated = true;
      updateScore();
    }
    const key = event.key.toLowerCase();
    const action = {arrowup:0,w:0,arrowright:1,d:1,arrowdown:2,s:2,arrowleft:3,a:3}[key];
    if (action !== undefined || (key === ' ' && event.target.tagName !== 'BUTTON')) {
      event.preventDefault();
      step(action ?? 4);
    } else if (key === 'z') undo();
  });
  board.addEventListener('pointerdown', (event) => {
    if (!event.isPrimary || event.pointerType === 'mouse') return;
    swipe = { id:event.pointerId, x:event.clientX, y:event.clientY };
  });
  board.addEventListener('pointerup', (event) => {
    if (!swipe || event.pointerId !== swipe.id) return;
    const dx = event.clientX - swipe.x;
    const dy = event.clientY - swipe.y;
    swipe = null;
    if (Math.max(Math.abs(dx), Math.abs(dy)) < 24) return;
    ignoreClick = true;
    setTimeout(() => { ignoreClick = false; }, 250);
    step(Math.abs(dx) > Math.abs(dy) ? (dx > 0 ? 1 : 3) : (dy > 0 ? 2 : 0));
  });
  board.addEventListener('pointercancel', () => { swipe = null; });
  window.addEventListener('languagechange', () => {
    for (const dialog of dialogs) if (dialog.open) dialog.close();
    notice = '';
    prepareLanguage();
    render();
  });
  AtlasSound.setEnabled(progress.sound);
  prepareLanguage();
  setLevel(progress.current, '', progress.active);
})();
