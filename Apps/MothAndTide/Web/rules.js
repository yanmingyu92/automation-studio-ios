globalThis.Tide = (() => {
  const actions = [[0,-1], [1,0], [0,1], [-1,0], [0,0]];
  const bit = (glyph) => ['A','B','C'].includes(glyph) ? 1 << (glyph.charCodeAt(0) - 65) : 0;
  const prepare = (level) => {
    const width = level.rows[0].length;
    const tiles = level.rows.join('');
    return { ...level, width, tiles, start: tiles.indexOf('S'),
      target: [...tiles].reduce((mask, glyph) => mask | bit(glyph), 0) };
  };
  const initial = (level) => ({ trail: [level.start], turn: 0, high: false, lights: 0, letter: false, won: false });
  const position = (state) => state.trail[state.trail.length - 1];
  const echo = (level, state, advance = 0) => state.trail[state.trail.length - 1 - level.lag + advance] ?? -1;
  const open = (glyph, high) => glyph !== '#' && (glyph !== '~' || !high) && (glyph !== '=' || high);
  function gaze(level, tile, shadow) {
    return shadow >= 0 &&
      Math.abs(tile % level.width - shadow % level.width) +
      Math.abs(Math.floor(tile / level.width) - Math.floor(shadow / level.width)) <= 2;
  }
  function advance(level, state, action) {
    if (state.won || !actions[action]) return { reason: 'finished' };
    const [dx, dy] = actions[action];
    const current = position(state);
    const x = current % level.width + dx;
    const y = Math.floor(current / level.width) + dy;
    if (x < 0 || x >= level.width || y < 0 || y >= level.rows.length) return { reason: 'wall' };
    const destination = x + y * level.width;
    const tile = level.tiles[destination];
    if (tile === '#') return { reason: 'wall' };
    const turn = state.turn + 1;
    const high = tile === '*' && action !== 4 ? state.high : !state.high;
    const shadow = echo(level, state, 1);
    if (!open(tile, high)) return { reason: 'water' };
    if (tile === '%' && gaze(level, destination, shadow)) return { reason: 'gaze' };
    if (tile === '+' && level.tiles[shadow] !== 'o') return { reason: 'bridge' };
    if (tile === 'X' && state.lights !== level.target) return { reason: 'gate' };
    const lamp = bit(tile);
    const lights = lamp && level.tiles[shadow] === tile.toLowerCase() ? state.lights | lamp : state.lights;
    const letter = state.letter || level.tiles[shadow] === '!';
    return { state: { trail: [...state.trail.slice(-level.lag), destination], turn, high, lights, letter, won: tile === 'X' } };
  }
  const saveKey = (level) => JSON.stringify([level.id, level.width, level.tiles, level.lag]);
  function restore(level, moves) {
    if (typeof moves !== 'string' || /[^0-4]/.test(moves)) return null;
    let state = initial(level);
    const timeline = [];
    for (const move of moves) {
      const next = advance(level, state, Number(move)).state;
      if (!next) return null;
      timeline.push(state);
      state = next;
    }
    return {state, timeline};
  }
  return { actions, prepare, initial, position, echo, open, bit, gaze, advance, saveKey, restore };
})();
