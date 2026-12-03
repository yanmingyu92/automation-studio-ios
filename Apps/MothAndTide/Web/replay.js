globalThis.AtlasReplay = (() => {
  const key = 'moth-and-tide.screening.v1';
  const scenes = new Map(ATLAS_CUTSCENES.map((entry) => [entry.id,entry]));
  const relicWorlds = ['office','dock','water','office','bell','uncounted','bridge','bell','uncounted'];
  const known = new Set();
  try {
    for (const id of JSON.parse(localStorage.getItem(key)) || []) if (scenes.has(id)) known.add(id);
  } catch { /* Reveals still work in this session. */ }

  function remember(id) {
    if (!scenes.has(id) || known.has(id)) return;
    known.add(id);
    try { localStorage.setItem(key,JSON.stringify([...known])); }
    catch { /* Reveals still work in this session. */ }
  }

  function unlocked(progress) {
    const ids = new Set(known);
    for (const i of HARBORS.keys()) {
      const number = String(i+1).padStart(2,'0');
      if (progress.best[i] || i === progress.current) ids.add('opening-' + number);
      if (progress.best[i]) ids.add('closing-' + number);
    }
    for (const [key, choice] of Object.entries(progress.choices)) ids.add('choice-' + key + '-' + choice);
    for (const id of Object.keys(progress.endings)) if (progress.endings[id]) ids.add('ending-' + id);
    return [...scenes.values()].filter((scene) => ids.has(scene.id));
  }

  function harborOf(scene, fallback) {
    if (scene.id.startsWith('ending-')) return HARBORS.length - 1;
    if (['opening','closing'].includes(scene.group)) return Number(scene.id.slice(-2)) - 1;
    if (scene.id.startsWith('choice-')) return ATLAS_NARRATIVE.decisions.find((d) => scene.id.startsWith('choice-' + d.id + '-'))?.harbor ?? fallback;
    return fallback;
  }

  function artifact(index, kind, title, text, sigil) {
    const shot = {scene:relicWorlds[index] || 'dock', characters:[], shot:'detail', en:text, zh:text, zhHant:text,
      ...(kind === 'letter' ? {focus:'letter'} : {sigil})};
    return {id:kind + '-' + index, group:'artifact', title, shots:[shot]};
  }

  return {remember, unlocked, harborOf, artifact};
})();
