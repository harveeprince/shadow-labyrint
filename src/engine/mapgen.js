// Interactive Luck Test Mini-Map Generator (HoMM3 Luck Test vibe)
// Random hills/obstacles, hero walking around visiting Lairs, Shrines, Artifacts, Obelisks, and the Arena Portal.

window.MapGenEngine = (function () {
  const COLS = 13;
  const ROWS = 9;

  function key(x, y) {
    return x + ',' + y;
  }

  function inBounds(x, y) {
    return x >= 0 && x < COLS && y >= 0 && y < ROWS;
  }

  function shuffle(arr) {
    const a = arr.slice();
    for (let i = a.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      const tmp = a[i];
      a[i] = a[j];
      a[j] = tmp;
    }
    return a;
  }

  // 4-directional BFS to check connectivity and find shortest walking path
  function findPath(grid, startX, startY, goalX, goalY) {
    if (!inBounds(goalX, goalY) || grid[goalY][goalX] === 'hill') return null;
    if (startX === goalX && startY === goalY) return [];

    const dirs = [
      [1, 0], [-1, 0], [0, 1], [0, -1],
      [1, 1], [-1, -1], [1, -1], [-1, 1]
    ];
    const queue = [{ x: startX, y: startY }];
    const parent = new Map();
    const startK = key(startX, startY);
    parent.set(startK, null);

    while (queue.length > 0) {
      const cur = queue.shift();
      for (let i = 0; i < dirs.length; i++) {
        const nx = cur.x + dirs[i][0];
        const ny = cur.y + dirs[i][1];
        if (!inBounds(nx, ny)) continue;
        if (grid[ny][nx] === 'hill') continue;
        const nk = key(nx, ny);
        if (parent.has(nk)) continue;
        parent.set(nk, cur);
        if (nx === goalX && ny === goalY) {
          const path = [];
          let step = { x: nx, y: ny };
          while (step && !(step.x === startX && step.y === startY)) {
            path.push(step);
            step = parent.get(key(step.x, step.y));
          }
          path.reverse();
          return path;
        }
        queue.push({ x: nx, y: ny });
      }
    }
    return null;
  }

  function createLuckTestMap(data, heroDef) {
    // Initialize grass grid
    const grid = [];
    for (let y = 0; y < ROWS; y++) {
      const row = [];
      for (let x = 0; x < COLS; x++) {
        row.push('grass');
      }
      grid.push(row);
    }

    // Hero starts bottom-left
    const heroPos = { x: 1, y: ROWS - 2 };
    // Arena Portal sits top-right
    const portalPos = { x: COLS - 2, y: 1 };

    // Place random hills/mountains (16–22 tiles) ensuring full connectivity
    const hillCount = 18;
    let placedHills = 0;
    let attempts = 0;
    while (placedHills < hillCount && attempts < 140) {
      attempts++;
      const hx = Math.floor(Math.random() * COLS);
      const hy = Math.floor(Math.random() * ROWS);
      if ((hx === heroPos.x && hy === heroPos.y) || (hx === portalPos.x && hy === portalPos.y)) continue;
      if (grid[hy][hx] !== 'grass') continue;

      grid[hy][hx] = 'hill';
      // Verify portal is still reachable
      if (!findPath(grid, heroPos.x, heroPos.y, portalPos.x, portalPos.y)) {
        grid[hy][hx] = 'grass';
      } else {
        placedHills++;
      }
    }

    // Collect all reachable free tiles
    const freeTiles = [];
    for (let y = 0; y < ROWS; y++) {
      for (let x = 0; x < COLS; x++) {
        if (grid[y][x] !== 'grass') continue;
        if (x === heroPos.x && y === heroPos.y) continue;
        if (x === portalPos.x && y === portalPos.y) continue;
        if (findPath(grid, heroPos.x, heroPos.y, x, y)) {
          freeTiles.push({ x, y });
        }
      }
    }

    const spots = shuffle(freeTiles);
    const objects = [];
    let spotIdx = 0;

    // 1. Arena Portal
    objects.push({
      id: 'portal',
      type: 'portal',
      x: portalPos.x,
      y: portalPos.y,
      icon: '🌀',
      label: 'Арена',
      visited: false
    });

    // 2. 7 Creature Lairs (T1–T7) — each gives a random unit of that tier!
    for (let tier = 1; tier <= 7; tier++) {
      if (spotIdx >= spots.length) break;
      const pos = spots[spotIdx++];
      const tierUnits = data.units.filter(u => u.tier === tier);
      const rolledUnit = tierUnits[Math.floor(Math.random() * tierUnits.length)];
      const mult = 0.85 + Math.random() * 0.35; // Luck Test variance!
      const count = Math.max(1, Math.round(rolledUnit.baseStack * mult));

      objects.push({
        id: 'lair_' + tier,
        type: 'lair',
        tier,
        x: pos.x,
        y: pos.y,
        icon: tier >= 6 ? '🏰' : tier >= 4 ? '⛺' : '🛖',
        label: 'T' + tier,
        visited: false,
        reward: { unit: rolledUnit, count }
      });
    }

    // 3. 3 Magic Shrines (each gives 1 random spell)
    const spellPool = shuffle(data.spells.filter(s => s.id !== heroDef.signatureSpell));
    for (let i = 0; i < 3; i++) {
      if (spotIdx >= spots.length || !spellPool[i]) break;
      const pos = spots[spotIdx++];
      objects.push({
        id: 'shrine_' + i,
        type: 'shrine',
        x: pos.x,
        y: pos.y,
        icon: '🔮',
        label: 'Магія',
        visited: false,
        reward: { spell: spellPool[i] }
      });
    }

    // 4. 3 Artifact Chests (each gives 1 random artifact bonus!)
    const artifactPool = shuffle([
      { name: 'Титанів Шолом', icon: '⛑️', desc: '+3 Attack', bonuses: { attack: 3 } },
      { name: 'Броня Титана', icon: '🛡️', desc: '+4 Defense', bonuses: { defense: 4 } },
      { name: 'Кільце Магів', icon: '💍', desc: '+4 Spell Power', bonuses: { spellPower: 4 } },
      { name: 'Корона Знань', icon: '👑', desc: '+4 Knowledge (+40 мани)', bonuses: { knowledge: 4 } },
      { name: 'Чоботи Вітру', icon: '🥾', desc: '+1 Speed всім', bonuses: { speed: 1 } },
      { name: 'Конюшина Удачі', icon: '🍀', desc: '+20% Удача', bonuses: { luck: 20 } },
      { name: 'Плащ Королів', icon: '🧥', desc: '+20% Опір магії', bonuses: { magicResist: 20 } },
      { name: 'Амулет Богів', icon: '📿', desc: '+2 до всіх статів', bonuses: { attack: 2, defense: 2, spellPower: 2, knowledge: 2 } }
    ]);
    for (let i = 0; i < 3; i++) {
      if (spotIdx >= spots.length || !artifactPool[i]) break;
      const pos = spots[spotIdx++];
      objects.push({
        id: 'art_' + i,
        type: 'artifact',
        x: pos.x,
        y: pos.y,
        icon: '🧰',
        label: 'Арт',
        visited: false,
        reward: { artifact: artifactPool[i] }
      });
    }

    // 5. 2 Talent Obelisks
    const talentPool = shuffle(data.talents);
    for (let i = 0; i < 2; i++) {
      if (spotIdx >= spots.length || !talentPool[i]) break;
      const pos = spots[spotIdx++];
      objects.push({
        id: 'obelisk_' + i,
        type: 'talent',
        x: pos.x,
        y: pos.y,
        icon: '🗿',
        label: 'Талант',
        visited: false,
        reward: { talent: talentPool[i] }
      });
    }

    return {
      cols: COLS,
      rows: ROWS,
      grid,
      heroPos,
      heroDef,
      objects,
      collected: {
        army: [],
        spellIds: heroDef.signatureSpell ? [heroDef.signatureSpell] : [],
        artifacts: [],
        talentIds: []
      }
    };
  }

  return {
    COLS,
    ROWS,
    findPath,
    createLuckTestMap
  };
})();
