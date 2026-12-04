// Interactive Luck Test Mini-Map Canvas View
// Player taps tiles/objects -> Hero smoothly runs along path -> Pops up loot toast!

window.MapView = (function () {
  const MapGen = window.MapGenEngine;

  let canvas = null;
  let ctx = null;
  let mapState = null;
  let onLootCallback = null;
  let onPortalCallback = null;
  let onBlockedCallback = null;
  let layout = { tile: 40, originX: 0, originY: 0 };

  // Smooth hero walking animation state
  let walkPath = [];
  let heroPixel = { x: 0, y: 0 };
  let isWalking = false;
  let walkStart = 0;
  let walkFrom = null;
  let walkTo = null;
  let animId = null;
  let floats = [];

  function init(canvasEl) {
    canvas = canvasEl;
    ctx = canvas.getContext('2d');
    window.addEventListener('resize', resize);

    canvas.addEventListener('click', evt => {
      if (!mapState) return;
      const rect = canvas.getBoundingClientRect();
      const px = evt.clientX - rect.left;
      const py = evt.clientY - rect.top;
      const tx = Math.floor((px - layout.originX) / layout.tile);
      const ty = Math.floor((py - layout.originY) / layout.tile);
      if (tx < 0 || tx >= mapState.cols || ty < 0 || ty >= mapState.rows) return;
      moveToTile(tx, ty);
    });
  }

  function resize() {
    if (!canvas || !mapState) return;
    const rect = canvas.parentElement.getBoundingClientRect();
    const dpr = window.devicePixelRatio || 1;
    canvas.width = Math.max(300, Math.floor(rect.width * dpr));
    canvas.height = Math.max(220, Math.floor(rect.height * dpr));
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

    const tile = Math.max(22, Math.floor(Math.min(rect.width / mapState.cols, rect.height / mapState.rows)));
    layout = {
      tile,
      originX: Math.floor((rect.width - tile * mapState.cols) / 2),
      originY: Math.floor((rect.height - tile * mapState.rows) / 2)
    };

    if (!isWalking) {
      heroPixel = tileCenter(mapState.heroPos.x, mapState.heroPos.y);
    }
    draw();
  }

  function tileCenter(x, y) {
    return {
      x: layout.originX + (x + 0.5) * layout.tile,
      y: layout.originY + (y + 0.5) * layout.tile
    };
  }

  function loadMap(state, onLoot, onPortal, onBlocked) {
    mapState = state;
    onLootCallback = onLoot;
    onPortalCallback = onPortal;
    onBlockedCallback = onBlocked || null;
    walkPath = [];
    isWalking = false;
    floats = [];
    resize();
    heroPixel = tileCenter(state.heroPos.x, state.heroPos.y);
    draw();
  }

  function moveToTile(tx, ty) {
    if (!mapState) return;
    if (mapState.grid[ty][tx] === 'hill') {
      spawnFloat(tx, ty, '⛰️ Непрохідно', '#f87171');
      if (onBlockedCallback) onBlockedCallback('⛰️ Непрохідно! Обійди гору.');
      return;
    }
    const path = MapGen.findPath(mapState.grid, mapState.heroPos.x, mapState.heroPos.y, tx, ty);
    if (!path || path.length === 0) return;

    walkPath = path;
    if (!isWalking) {
      stepNext();
    }
  }

  function stepNext() {
    if (!walkPath.length) {
      isWalking = false;
      draw();
      return;
    }
    isWalking = true;
    walkFrom = tileCenter(mapState.heroPos.x, mapState.heroPos.y);
    const next = walkPath.shift();
    walkTo = tileCenter(next.x, next.y);
    walkStart = performance.now();
    const stepDuration = 105; // snappy movement!

    function tick(now) {
      const t = Math.min(1, (now - walkStart) / stepDuration);
      heroPixel.x = walkFrom.x + (walkTo.x - walkFrom.x) * t;
      heroPixel.y = walkFrom.y + (walkTo.y - walkFrom.y) * t;
      draw();

      if (t < 1) {
        animId = requestAnimationFrame(tick);
      } else {
        mapState.heroPos.x = next.x;
        mapState.heroPos.y = next.y;
        const stopWalk = checkTileInteraction(next.x, next.y);
        if (stopWalk) {
          walkPath = [];
          isWalking = false;
          draw();
        } else {
          stepNext();
        }
      }
    }
    animId = requestAnimationFrame(tick);
  }

  function spawnFloat(x, y, text, color) {
    const c = tileCenter(x, y);
    floats.push({ x: c.x, y: c.y - layout.tile * 0.35, text, color, start: performance.now(), duration: 1500 });
    animateFloats();
  }

  function animateFloats() {
    draw();
    if (floats.length > 0 && !isWalking) {
      requestAnimationFrame(animateFloats);
    }
  }

  function checkTileInteraction(x, y) {
    const obj = mapState.objects.find(o => o.x === x && o.y === y);
    if (!obj) return false;

    if (obj.type === 'portal') {
      if (onPortalCallback) onPortalCallback();
      return true;
    }

    if (obj.visited) return false;
    obj.visited = true;

    let msg = '';
    if (obj.type === 'lair') {
      const { unit, count } = obj.reward;
      mapState.collected.army.push({ unitId: unit.id, count, tier: unit.tier });
      mapState.collected.army.sort((a, b) => a.tier - b.tier);
      msg = `+${count}× ${unit.icon} ${unit.name} (T${unit.tier})`;
      spawnFloat(x, y, `+${count} ${unit.icon}`, '#fde047');
    } else if (obj.type === 'shrine') {
      const { spell } = obj.reward;
      if (!mapState.collected.spellIds.includes(spell.id)) {
        mapState.collected.spellIds.push(spell.id);
      }
      msg = `Закляття: ${spell.icon} ${spell.name}`;
      spawnFloat(x, y, `${spell.icon} ${spell.name}`, '#a78bfa');
    } else if (obj.type === 'artifact') {
      const { artifact } = obj.reward;
      mapState.collected.artifacts.push(artifact);
      msg = `Артефакт: ${artifact.icon} ${artifact.name} (${artifact.desc})`;
      spawnFloat(x, y, `${artifact.icon} ${artifact.desc}`, '#38bdf8');
    } else if (obj.type === 'talent') {
      const { talent } = obj.reward;
      if (!mapState.collected.talentIds.includes(talent.id)) {
        mapState.collected.talentIds.push(talent.id);
      }
      msg = `Талант: ${talent.icon} ${talent.name}`;
      spawnFloat(x, y, `${talent.icon} ${talent.name}`, '#4ade80');
    }

    if (onLootCallback) onLootCallback(obj, msg);
    return false;
  }

  // Auto-collect all remaining unvisited objects
  function collectAllRemaining() {
    if (!mapState) return;
    mapState.objects.forEach(obj => {
      if (obj.type !== 'portal' && !obj.visited) {
        checkTileInteraction(obj.x, obj.y);
      }
    });
    draw();
  }

  // Guarantee exactly 7 unique-tier stacks (T1-T7) when entering the Portal
  function fillMissingTiersToSeven(data) {
    if (!mapState) return;
    // Deduplicate existing army by tier first (keep first stack per tier)
    const byTier = new Map();
    mapState.collected.army.forEach(slot => {
      if (slot.tier >= 1 && slot.tier <= 7 && !byTier.has(slot.tier)) {
        byTier.set(slot.tier, slot);
      }
    });

    for (let tier = 1; tier <= 7; tier++) {
      if (byTier.has(tier)) continue;
      const lair = mapState.objects.find(o => o.type === 'lair' && o.tier === tier);
      if (lair && lair.reward) {
        lair.visited = true;
        byTier.set(tier, {
          unitId: lair.reward.unit.id,
          count: lair.reward.count,
          tier
        });
      } else {
        const tierUnits = data.units.filter(u => u.tier === tier);
        const u = tierUnits[Math.floor(Math.random() * tierUnits.length)];
        const count = Math.max(1, Math.round(u.baseStack * (0.9 + Math.random() * 0.25)));
        byTier.set(tier, { unitId: u.id, count, tier });
      }
    }

    mapState.collected.army = [1, 2, 3, 4, 5, 6, 7].map(t => byTier.get(t));
    draw();
  }

  function draw() {
    if (!canvas || !ctx || !mapState) return;
    const rect = canvas.parentElement.getBoundingClientRect();
    ctx.clearRect(0, 0, rect.width, rect.height);

    const { tile, originX, originY } = layout;

    // 1. Tiles + Hills
    for (let y = 0; y < mapState.rows; y++) {
      for (let x = 0; x < mapState.cols; x++) {
        const px = originX + x * tile;
        const py = originY + y * tile;
        const isHill = mapState.grid[y][x] === 'hill';

        ctx.fillStyle = isHill
          ? '#262d3d'
          : ((x + y) % 2 === 0 ? '#182622' : '#1b2b26');
        ctx.fillRect(px, py, tile, tile);

        ctx.strokeStyle = 'rgba(255,255,255,0.05)';
        ctx.lineWidth = 1;
        ctx.strokeRect(px, py, tile, tile);

        if (isHill) {
          ctx.font = `${Math.round(tile * 0.66)}px sans-serif`;
          ctx.textAlign = 'center';
          ctx.textBaseline = 'middle';
          ctx.fillText('⛰️', px + tile / 2, py + tile / 2);
        }
      }
    }

    // 2. Planned walk path dots
    if (walkPath.length > 0) {
      ctx.fillStyle = 'rgba(253, 224, 71, 0.7)';
      walkPath.forEach(step => {
        const c = tileCenter(step.x, step.y);
        ctx.beginPath();
        ctx.arc(c.x, c.y, Math.max(3, tile * 0.1), 0, Math.PI * 2);
        ctx.fill();
      });
    }

    // 3. Map Objects
    mapState.objects.forEach(obj => {
      const c = tileCenter(obj.x, obj.y);
      const isPortal = obj.type === 'portal';

      // Subtle glow for unvisited objects
      if (!obj.visited || isPortal) {
        ctx.beginPath();
        ctx.arc(c.x, c.y, tile * 0.42, 0, Math.PI * 2);
        ctx.fillStyle = isPortal
          ? 'rgba(139, 92, 246, 0.32)'
          : obj.type === 'lair'
            ? 'rgba(234, 179, 8, 0.2)'
            : obj.type === 'shrine'
              ? 'rgba(167, 139, 250, 0.22)'
              : obj.type === 'artifact'
                ? 'rgba(56, 189, 248, 0.22)'
                : 'rgba(74, 222, 128, 0.22)';
        ctx.fill();
      }

      ctx.save();
      if (obj.visited && !isPortal) ctx.globalAlpha = 0.28;
      ctx.font = `${Math.round(tile * 0.56)}px sans-serif`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(obj.icon, c.x, c.y - tile * 0.06);

      ctx.font = `800 ${Math.max(8, Math.round(tile * 0.22))}px sans-serif`;
      ctx.fillStyle = isPortal ? '#e9d5ff' : '#e2e8f0';
      const labelText = isPortal ? `Портал (${mapState.collected.army.length}/7)` : obj.label;
      ctx.fillText(labelText, c.x, c.y + tile * 0.34);
      ctx.restore();
    });

    // 4. Hero token
    ctx.beginPath();
    ctx.arc(heroPixel.x, heroPixel.y, tile * 0.4, 0, Math.PI * 2);
    ctx.fillStyle = '#1e293b';
    ctx.fill();
    ctx.lineWidth = 2.5;
    ctx.strokeStyle = '#fde047';
    ctx.stroke();

    ctx.font = `${Math.round(tile * 0.54)}px sans-serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(mapState.heroDef.icon, heroPixel.x, heroPixel.y);

    // 5. Floating pickup texts
    const now = performance.now();
    floats = floats.filter(f => now - f.start < f.duration);
    floats.forEach(f => {
      const p = (now - f.start) / f.duration;
      ctx.save();
      ctx.globalAlpha = 1 - p;
      ctx.font = `800 ${Math.max(11, Math.round(tile * 0.32))}px sans-serif`;
      ctx.textAlign = 'center';
      ctx.strokeStyle = '#000';
      ctx.lineWidth = 3;
      ctx.strokeText(f.text, f.x, f.y - p * 28);
      ctx.fillStyle = f.color;
      ctx.fillText(f.text, f.x, f.y - p * 28);
      ctx.restore();
    });
  }

  return {
    init,
    resize,
    loadMap,
    collectAllRemaining,
    fillMissingTiersToSeven,
    draw
  };
})();
