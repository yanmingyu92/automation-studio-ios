globalThis.AtlasArchive = (() => {
  const words = {
    archive: ['Archive', '档案', '檔案'],
    title: ['Seal archive', '铜印档案', '銅印檔案'],
    commissions: ['Commission seals', '委托印章', '委託印章'],
    evidence: ['Harbor evidence', '港口物证', '港口物證'],
    sealed: ['Seal earned', '印章已盖', '印章已蓋'],
    recovered: ['Evidence filed', '物证已入档', '物證已入檔'],
  };
  const commissions = [
    {
      id:'relight', sigil:'✦',
      name:['Night Shift', '夜班签收', '夜班簽收'],
      goal:['Light the first harbor. Payroll still lists one human.', '点亮首港。工资表上还算着一个人。', '點亮首港。工資表上還算著一個人。'],
    },
    {
      id:'par', sigil:'⌑',
      name:['By the Copper Clock', '铜钟准点', '銅鐘準點'],
      goal:['Meet the turn target at every harbor.', '在九港都达到目标回合数。', '在九港都達到目標回合數。'],
    },
    {
      id:'mail', sigil:'✉',
      name:['Undeliverable to the Sea', '海不收信', '海不收信'],
      goal:['Carry every dead letter through a harbor gate.', '把所有死信带出港门。', '把所有死信帶出港門。'],
    },
    {
      id:'evidence', sigil:'⌘',
      name:['Chain of Custody', '物证移交', '物證移交'],
      goal:['File evidence from all nine harbors. Each clue is in this archive.', '归档九个港口的物证。线索都在这本档案里。', '歸檔九個港口的物證。線索都在這本檔案裡。'],
    },
    {
      id:'clear', sigil:'☼',
      name:['No Lamp Unaccounted', '灯灯有据', '燈燈有據'],
      goal:['Open all nine harbor gates.', '打开九座港门。', '打開九座港門。'],
    },
    {
      id:'endings', sigil:'◈',
      name:['Two Copies on File', '一案两份', '一案兩份'],
      goal:['Read two different endings. Revisit the ledger and the keeper to change the record.', '读到两个不同的结局。可回到港务簿和守桥人处重选。', '讀到兩個不同的結局。可回到港務簿和守橋人處重選。'],
    },
  ];

  function seals(levels, progress) {
    const count = levels.length;
    const tallies = {
      relight:[Number(Boolean(progress.best[0])), 1],
      par:[levels.filter((level, i) => progress.best[i] && progress.best[i] <= level.par).length, count],
      mail:[levels.filter((level, i) => level.mailFrom && progress.letters[i]).length,
        levels.filter((level) => level.mailFrom).length],
      evidence:[levels.filter((_, i) => progress.relics[i]).length, count],
      clear:[levels.filter((_, i) => progress.best[i]).length, count],
      endings:[Math.min(Object.values(progress.endings).filter(Boolean).length, 2), 2],
    };
    return commissions.map((seal) => {
      const [current, target] = tallies[seal.id];
      return {...seal, current, target, earned:current === target};
    });
  }

  function spot(relic, level, at) {
    const tile = {clear:'X', letter:'!', bell:'*'}[relic.action] || relic.tile;
    return at >= 0 && level.tiles[at] === tile &&
      (!relic.cell || at === relic.cell[0] + level.width * relic.cell[1]);
  }

  function matches(relic, level, before, after) {
    if (relic.action === 'clear') return after.won;
    if (relic.action === 'letter') return after.won && after.letter;
    if (relic.action === 'echo') return spot(relic, level, Tide.echo(level, after));
    const at = Tide.position(after);
    return at !== Tide.position(before) && spot(relic, level, at);
  }

  return {words, seals, spot, matches};
})();
