globalThis.AtlasStory = (() => {
  const narrative = ATLAS_NARRATIVE;
  const decisionAt = (harbor) => narrative.decisions?.find((decision) => decision.harbor === harbor);
  function passage(harbor, ending, choices) {
    const chapter = narrative.chapters?.[harbor];
    if (!chapter) return null;
    if (!ending) return chapter.story;
    const variant = narrative.variants?.find((item) => item.harbor === harbor);
    return variant?.lines[choices[variant.decision]] || chapter.ending;
  }
  const maxAnchors = 4;
  function anchors(choices) {
    return maxAnchors - narrative.decisions.reduce((cost, decision) =>
      cost + (decision.options[choices[decision.id]]?.anchorCost || 0), 0);
  }
  function consequence(choices) {
    const count = anchors(choices);
    return count === 0 ? 'bound' : count === 1 ? 'unreturned' : null;
  }
  function finaleId(choices) {
    const cost = consequence(choices);
    if (cost) return cost;
    const id = String(choices.record ?? 'x') + String(choices.keeper ?? 'x');
    return narrative.finales?.[id] ? id : 'xx';
  }
  function finale(choices) {
    return narrative.finales?.[finaleId(choices)] || narrative.fallback;
  }
  return { decisionAt, passage, finale, finaleId, anchors, consequence, maxAnchors };
})();
