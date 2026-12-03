globalThis.AtlasLocale = (() => {
  const zh = {
    'Harbors':'港口', '▶ Scene':'▶ 分镜', 'Rules':'规则', 'How to play':'如何游玩', 'Play guide →':'游玩导览 →', 'Harbor board':'港口棋盘',
    'Harbor {0} / {1}':'港口 {0} / {1}', 'Tide':'潮位', 'Echo':'回声', 'Courier':'信使',
    'Movement controls':'移动操作', 'Move left':'向左移动', 'Move up':'向上移动', 'Move down':'向下移动',
    'Privacy policy':'隐私政策',
    'Move right':'向右移动', 'Wait one turn':'原地等待一回合', '◌ Hold':'◌ 等待', '↶ Undo':'↶ 撤销',
    '↺ Restart':'↺ 重开', 'Letters':'信簿', 'Dead letters':'死信簿', 'Close':'关闭',
    'Music on':'音乐开', 'Music off':'音乐关', 'Sound on':'音效开', 'Sound off':'音效关',
    'High':'高潮', 'Low':'低潮', '{0} turns':'{0} 回合', '· Par {0}':'· 目标 {0}',
    'Best {0}':'最佳 {0}', 'Par {0}':'目标 {0}', '{0} of {1} lanterns lit':'已点亮 {0} / {1} 盏灯',
    'Next harbor →':'下一港 →', 'Ending →':'结局分镜 →', 'Enter harbor →':'进入港口 →',
    'Return to harbor →':'返回港口 →', 'Harbor reset.':'已重开关卡。',
    'One turn rewound.':'已撤销一回合。', 'Lantern lit. The echo held its seal.':'灯已点亮，回声踩中了铜印。',
    'Tide bell rang. The water holds for one turn.':'潮钟鸣响，水位保持一拍。',
    'That crossing will be flooded. Try holding on dry ground.':'渡口下一步会被淹没。可在干燥处等待。',
    'The eye sees your echo. Keep it at least three steps away.':'眼睛看见了回声。让回声离它至少三格。',
    'The echo must reach the anchor as you step onto the bridge.':'踏上桥的同时，回声必须抵达回声锚。',
    'Light every lantern to open the harbor gate.':'点亮所有灯笼才能打开港门。',
    'A wall blocks the way.':'前面是墙。', 'All {0} harbors are lit.':'{0} 座港口全部点亮。',
    'Harbor lit in {0} turns.':'用了 {0} 回合点亮港口。', 'Harbor lit in {0} turns · Par achieved.':'用了 {0} 回合点亮港口，达成目标步数。',
    'Low tide crossing':'低潮渡口', 'High tide crossing':'高潮渡口', 'open next turn':'下回合可通行',
    'flooded next turn':'下回合淹没', 'Echo anchor':'回声锚', 'Echo bridge, open next turn':'回声桥，下回合可通行',
    'Echo bridge, needs the echo at an anchor':'回声桥，需要回声踩锚',
    'Watchful water, the echo is too close to cross':'凝视水域，回声太近，无法通过',
    'Watchful water, open next turn':'凝视水域，下回合可通行',
    'Dead letter collected':'死信已拾取', 'Dead letter, only the echo can pick it up':'死信，只有回声能拾取',
    'Tide bell, landing holds the current tide':'潮钟，踏上后潮位保持一拍',
    'Echo lands here next turn':'回声下回合抵达此处',
    'circle':'圆形', 'triangle':'三角形', 'square':'方形', '{0} seal':'{0}铜印',
    '{0} lantern':'{0}灯笼', '{0} lantern, lit':'{0}灯笼，已点亮', 'Open exit':'港门已开',
    'Locked exit':'港门未开', 'Suggested next move':'建议的下一步', 'Courier, hold one turn':'信使，可原地等待一回合',
    'Row {0}, column {1}':'第 {0} 行，第 {1} 列', 'walkway':'通道', 'Decision':'抉择',
    'Story decision':'剧情抉择', 'Change decision':'重选抉择', 'Read ending':'阅读结局', 'Continue →':'继续 →',
    '{0}/{1} harbors · {2}/{3} letters · {4} endings':'港口 {0}/{1} · 死信 {2}/{3} · 已见结局 {4}',
    'Siltmoth’s Lantern Atlas':'汐蛾灯谱'
  };
  function language() {
    const system = globalThis.TIDE_SYSTEM_LANGUAGE || navigator.language || 'en';
    if (!/^zh(?:-|$)/i.test(system)) return 'en';
    return /(?:Hant|TW|HK|MO)(?:-|$)/i.test(system) ? 'zh-Hant' : 'zh-Hans';
  }
  function choose(pair) {
    if (language() === 'en') return pair[0];
    const simplified = pair[1] || pair[0];
    return language() === 'zh-Hant' ? (pair[2] || globalThis.TIDE_HANT?.[simplified] || simplified) : simplified;
  }
  function text(key, ...args) {
    return choose([key, zh[key]]).replace(/\{(\d+)\}/g, (_, n) => String(args[n]));
  }
  return {language, choose, text};
})();
