globalThis.AtlasSymbols = (() => {
  const chart = [
    {
      tiles:'S', mark:'✦', name:['The courier','汐蛾信使','汐蛾信使'],
      rule:['Take one step or Hold. Either action spends one turn.','走一格，或原地等待。两者都消耗一回合。','走一格，或原地等待。兩者都消耗一回合。'],
      lore:['Riane traded her human body for a shape light enough to carry a lamp off the chart.','芮安用人的身体换来这副轻些的翅膀，好把灯提到海图边缘以外。','芮安用人的身體換來這副輕些的翅膀，好把燈提到海圖邊緣以外。'],
    }, {
      tiles:'S', mark:'◇', name:['The old footsteps','从前的脚步','從前的腳步'],
      rule:['Your echo follows your earlier steps. The dotted ring forecasts its next landing.','回声重复你走过的路。虚线圈预告它下回合落在哪一格。','回聲重複你走過的路。虛線圈預告它下回合落在哪一格。'],
      lore:['The body the sea took still walks behind her. You can recognise it by its loose shoe nail.','海拿走的那副身子还在她身后走。听那颗松了的鞋钉，就知道是谁。','海拿走的那副身子還在她身後走。聽那顆鬆了的鞋釘，就知道是誰。'],
    }, {
      tiles:'aA', mark:'○', name:['Sighted seal','目认铜印','目認銅印'],
      rule:['Land on the circle lamp while your echo is on the matching circle seal.','回声踩上圆形铜印的那一拍，让芮安踏上圆形灯。','回聲踩上圓形銅印的那一拍，讓芮安踏上圓形燈。'],
      lore:['Clerks stamped a circle when a boat was actually seen. A circle in ink once passed for an eyewitness.','亲眼看见船时，书记员会盖圆印。后来，账上的一个圆圈也被当成了人证。','親眼看見船時，書記員會蓋圓印。後來，帳上的一個圓圈也被當成了人證。'],
    }, {
      tiles:'bB', mark:'△', name:['Return seal','返程铜印','返程銅印'],
      rule:['Pair the triangle lamp with the triangle seal on the same turn.','同一回合配对三角灯与三角铜印。','同一回合配對三角燈與三角銅印。'],
      lore:['Ivo folds his return tickets to a point. A boat owed a return passage gets the same mark.','艾沃把返程票折出一个尖角。被欠了一程归路的船，账上也盖同样的印。','艾沃把返程票摺出一個尖角。被欠了一程歸路的船，帳上也蓋同樣的印。'],
    }, {
      tiles:'cC', mark:'□', name:['Berth seal','泊位铜印','泊位銅印'],
      rule:['Pair the square lamp with the square seal. A lit lamp stays lit.','配对方形灯与方形铜印。灯一旦点亮就会保持。','配對方形燈與方形銅印。燈一旦點亮就會保持。'],
      lore:['The square is a berth box in the ledger. The third bell has to fit on the page too.','方印来自泊位簿的格子。第三声铃响过，也得在纸上留一格。','方印來自泊位簿的格子。第三聲鈴響過，也得在紙上留一格。'],
    }, {
      tiles:'X', mark:'▥', name:['The harbor gate','港门','港門'],
      rule:['Light all the lamps, then cross the gate.','点亮本关所有灯，再穿过港门。','點亮本關所有燈，再穿過港門。'],
      lore:['The office can close a case only after every light on its chart has answered.','图上每一盏灯都有了回音，港务处才准把卷宗合上。','圖上每一盞燈都有了回音，港務處才准把卷宗合上。'],
    }, {
      tiles:'~', mark:'≈', name:['Exposed sandbar','退潮沙脊','退潮沙脊'],
      rule:['Enter only if the landing turn is low tide.','只在落脚那一回合是低潮时踏入。','只在落腳那一回合是低潮時踏入。'],
      lore:['Ivo marks bars that can bear your weight once the water pulls away.','艾沃在图上划出退潮后能承重的沙脊。','艾沃在圖上劃出退潮後能承重的沙脊。'],
    }, {
      tiles:'=', mark:'∿', name:['Floating crossing','浮板渡口','浮板渡口'],
      rule:['Enter only if the landing turn is high tide.','只在落脚那一回合是高潮时踏入。','只在落腳那一回合是高潮時踏入。'],
      lore:['These boards hang on a chain. At high water they float level with the quay.','踏板是用铁链拴住的。涨潮时，它们才浮得和岸沿齐平。','踏板是用鐵鏈拴住的。漲潮時，它們才浮得和岸沿齊平。'],
    }, {
      tiles:'!', mark:'✉', name:['The dead letter','死信','死信'],
      rule:['Send the echo over the envelope, then carry the letter out through the gate.','让回声踩过信封，再把信从港门带出去。','讓回聲踩過信封，再把信從港門帶出去。'],
      lore:['The old harbor has returned these letters. It still recognises the signature of the human courier.','这些信被旧港退了回来。它仍认得那个做人时的信使留下的签名。','這些信被舊港退了回來。它仍認得那個做人時的信使留下的簽名。'],
    }, {
      tiles:'o', mark:'⊕', name:['Ribbon anchor','红丝带锚环','紅絲帶錨環'],
      rule:['The bridge responds to the echo landing on this ring.','让回声落在锚环上，桥才会回应。','讓回聲落在錨環上，橋才會回應。'],
      lore:['Tamsin tied a red ribbon where the vanished bridge used to take weight.','棠在消失的桥曾经承重的地方系了一条红丝带。','棠在消失的橋曾經承重的地方繫了一條紅絲帶。'],
    }, {
      tiles:'+', mark:'╫', name:['Remembered bridge','记忆桥板','記憶橋板'],
      rule:['Step onto the bridge on the same turn your echo lands on an anchor.','回声踏上锚环的同一回合，芮安才可以踏上桥。','回聲踏上錨環的同一回合，芮安才可以踏上橋。'],
      lore:['The missing planks remember two sets of feet. One has to steady the other.','失踪的桥板记得两串脚步。一串得先托住另一串。','失蹤的橋板記得兩串腳步。一串得先托住另一串。'],
    }, {
      tiles:'*', mark:'♧', name:['The keeper’s bell','守夜潮钟','守夜潮鐘'],
      rule:['Step onto the bell to hold the tide in place for that turn. Waiting on it lets the tide change.','踏上潮钟时潮位停一拍。在钟上原地等待，潮位照常切换。','踏上潮鐘時潮位停一拍。在鐘上原地等待，潮位照常切換。'],
      lore:['Tamsin always left a beat between bells so whoever was out there had time to answer.','棠敲两声铃之间总会留一拍，让雾里的人来得及回一声。','棠敲兩聲鈴之間總會留一拍，讓霧裡的人來得及回一聲。'],
    }, {
      tiles:'%', mark:'◉', name:['The eye under the tide','潮下之眼','潮下之眼'],
      rule:['Cross only if the echo will be more than two tiles away when you land.','只有落脚时回声会离眼睛超过两格，才能穿过。','只有落腳時回聲會離眼睛超過兩格，才能穿過。'],
      lore:['The eye remembers Riane’s old footsteps. She can pass where those footsteps are still far away.','眼睛认得芮安从前的脚步。那串脚步还远着时，她才溜得过去。','眼睛認得芮安從前的腳步。那串腳步還遠著時，她才溜得過去。'],
    },
  ];
  return {
    atHarbor: (level) => chart.filter((sign) => [...sign.tiles].some((tile) => level.tiles.includes(tile))),
    lamp: (tile) => chart.find((sign) => ['aA','bB','cC'].includes(sign.tiles) && sign.tiles.includes(tile)),
  };
})();
