// 2D Hex Grid Canvas Renderer with Paced Action Queue, Corpses, Pre-Death Anim, Damage Preview Tooltip & Audio

window.ArenaRenderer = (function () {
  const Hex = window.HexEngine;
  const Combat = window.CombatEngine;

  // П4 / A1: Dynamic ANIM_PAUSE controllable via window.ANIM_PAUSE (300 / 500 / 800)
  window.ANIM_PAUSE = window.ANIM_PAUSE || 500;
  const FLOAT_DURATION = 800;

  let canvas = null;
  let ctx = null;
  let layout = { size: 30, originX: 40, originY: 40 };

  // Unit portrait sprite cache (loads assets/units/<id>.png with emoji fallback)
  const spriteCache = {};
  function getUnitSprite(unitId) {
    if (!unitId) return null;
    if (spriteCache[unitId] !== undefined) {
      return spriteCache[unitId] && spriteCache[unitId].complete && spriteCache[unitId].naturalWidth > 0
        ? spriteCache[unitId]
        : null;
    }
    const img = new Image();
    img.src = `assets/units/${unitId}.png`;
    img.onerror = () => { spriteCache[unitId] = false; };
    spriteCache[unitId] = img;
    return null;
  }

  let activeFloats = [];
  let pendingAnims = [];
  let currentAnim = null;
  let animDoneCallback = null;
  let lastState = null;
  let lastUIState = null;
  let loopRunning = false;

  function getAnimPause() {
    return window.ANIM_PAUSE || 500;
  }

  function init(canvasEl) {
    canvas = canvasEl;
    ctx = canvas.getContext('2d');
    resize();
    window.addEventListener('resize', resize);
  }

  function resize() {
    if (!canvas) return;
    const rect = canvas.parentElement.getBoundingClientRect();
    const dpr = window.devicePixelRatio || 1;
    canvas.width = Math.max(300, Math.floor(rect.width * dpr));
    canvas.height = Math.max(220, Math.floor(rect.height * dpr));
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

    const w = rect.width;
    const h = rect.height;

    const maxHexW = w / (Hex.COLS + 0.7) / Math.sqrt(3);
    const maxHexH = h / (Hex.ROWS * 1.5 + 0.7);
    const size = Math.max(14, Math.min(maxHexW, maxHexH));

    const totalW = Math.sqrt(3) * size * (Hex.COLS + 0.5);
    const totalH = size * (1.5 * Hex.ROWS + 0.5);

    layout = {
      size,
      originX: (w - totalW) / 2 + (Math.sqrt(3) * size) / 2,
      originY: (h - totalH) / 2 + size
    };
  }

  function getLayout() {
    return layout;
  }

  function isAnimating() {
    return currentAnim !== null || pendingAnims.length > 0;
  }

  function drawHexPath(cx, cy, size) {
    ctx.beginPath();
    for (let i = 0; i < 6; i++) {
      const angle = (Math.PI / 180) * (60 * i - 30);
      const x = cx + size * Math.cos(angle);
      const y = cy + size * Math.sin(angle);
      if (i === 0) ctx.moveTo(x, y);
      else ctx.lineTo(x, y);
    }
    ctx.closePath();
  }

  function drawArrow(x1, y1, x2, y2, color, width) {
    const angle = Math.atan2(y2 - y1, x2 - x1);
    const headLen = 13;
    ctx.save();
    ctx.strokeStyle = color;
    ctx.fillStyle = color;
    ctx.lineWidth = width;
    ctx.lineCap = 'round';

    ctx.beginPath();
    ctx.moveTo(x1, y1);
    ctx.lineTo(x2, y2);
    ctx.stroke();

    ctx.beginPath();
    ctx.moveTo(x2, y2);
    ctx.lineTo(x2 - headLen * Math.cos(angle - Math.PI / 6), y2 - headLen * Math.sin(angle - Math.PI / 6));
    ctx.lineTo(x2 - headLen * Math.cos(angle + Math.PI / 6), y2 - headLen * Math.sin(angle + Math.PI / 6));
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }

  function spawnFloatForEvent(evt, now) {
    const SFX = window.SoundFX;

    // Simultaneous AoE spell (Fireball, Frost Ring, Meteor Shower, Armageddon)
    if (evt.type === 'aoe_spell' && Array.isArray(evt.hits)) {
      let anyKilled = false;
      evt.hits.forEach(h => {
        const pos = Hex.hexToPixel(h.col, h.row, layout.size, layout.originX, layout.originY);
        const label = `-${h.dmg}` + (h.killed > 0 ? ` (☠${h.killed})` : '');
        if (h.destroyed) anyKilled = true;
        activeFloats.push({
          x: pos.x,
          y: pos.y - layout.size * 0.35,
          text: label,
          color: '#fb923c',
          big: false,
          start: now,
          duration: FLOAT_DURATION
        });
      });
      if (SFX) {
        SFX.playSpell();
        if (anyKilled) SFX.playDeath();
      }
      return;
    }

    if (!evt.to) return;
    const pos = Hex.hexToPixel(evt.to.col, evt.to.row, layout.size, layout.originX, layout.originY);

    if (evt.dmg !== undefined) {
      const label = `-${evt.dmg}` + (evt.killed > 0 ? ` (☠${evt.killed})` : '');
      const color = evt.type === 'retaliate' ? '#fb923c' : '#ff4d4d';
      activeFloats.push({
        x: pos.x,
        y: pos.y - layout.size * 0.35,
        text: label,
        color,
        big: false,
        start: now,
        duration: FLOAT_DURATION
      });

      // A7: Separate large "🍀 УДАЧА!" popup above stack!
      if (evt.lucky) {
        activeFloats.push({
          x: pos.x,
          y: pos.y - layout.size * 1.05,
          text: '🍀 УДАЧА!',
          color: '#fde047',
          big: true,
          start: now,
          duration: FLOAT_DURATION + 350
        });
        if (SFX) SFX.playLuckOrMorale();
      }

      if (SFX) {
        if (evt.destroyed) SFX.playDeath();
        else if (evt.type === 'ranged') SFX.playShoot();
        else if (evt.type === 'spell') SFX.playSpell();
        else SFX.playHit();
      }
    } else if (evt.label) {
      activeFloats.push({
        x: pos.x,
        y: pos.y - layout.size * 0.55,
        text: evt.label,
        color: evt.labelColor || '#fde047',
        big: evt.type === 'morale',
        start: now,
        duration: evt.type === 'morale' ? FLOAT_DURATION + 400 : FLOAT_DURATION
      });
      if (SFX) {
        if (evt.type === 'morale') SFX.playLuckOrMorale();
        else SFX.playSpell();
      }
    }
  }

  function absorbEvents(state) {
    if (state.animQueue && state.animQueue.length > 0) {
      while (state.animQueue.length > 0) {
        pendingAnims.push(state.animQueue.shift());
      }
    }
  }

  function startNextAnim(now) {
    if (pendingAnims.length === 0) {
      currentAnim = null;
      if (animDoneCallback) {
        const cb = animDoneCallback;
        animDoneCallback = null;
        cb();
      }
      return;
    }
    const evt = pendingAnims.shift();
    if (evt.type === 'move' && window.SoundFX) window.SoundFX.playMove();

    const duration =
      evt.type === 'move' ? 280 :
      evt.type === 'ranged' ? 380 :
      evt.type === 'morale' ? 420 :
      evt.type === 'spell' ? 420 : 380;

    const pauseAfter = evt.type === 'move' ? Math.round(getAnimPause() * 0.45) : getAnimPause();
    currentAnim = {
      evt,
      start: now,
      duration,
      totalDuration: duration + pauseAfter,
      floatSpawned: false
    };
  }

  function render(state, uiState, onAnimDone) {
    lastState = state;
    lastUIState = uiState;
    if (onAnimDone) animDoneCallback = onAnimDone;
    if (state) absorbEvents(state);

    if (!loopRunning) {
      loopRunning = true;
      requestAnimationFrame(loop);
    } else if (!isAnimating() && animDoneCallback) {
      const cb = animDoneCallback;
      animDoneCallback = null;
      cb();
    }
  }

  function stopLoop() {
    loopRunning = false;
    pendingAnims = [];
    currentAnim = null;
    activeFloats = [];
    animDoneCallback = null;
  }

  function loop(now) {
    if (!loopRunning || !lastState) {
      loopRunning = false;
      return;
    }

    if (!currentAnim && pendingAnims.length > 0) {
      startNextAnim(now);
    } else if (currentAnim && now - currentAnim.start >= currentAnim.totalDuration) {
      startNextAnim(now);
    } else if (!currentAnim && pendingAnims.length === 0 && animDoneCallback) {
      const cb = animDoneCallback;
      animDoneCallback = null;
      cb();
    }

    if (currentAnim && !currentAnim.floatSpawned) {
      const p = (now - currentAnim.start) / currentAnim.duration;
      if (p >= 0.35) {
        currentAnim.floatSpawned = true;
        spawnFloatForEvent(currentAnim.evt, now);
      }
    }

    drawFrame(lastState, lastUIState || {}, now);
    requestAnimationFrame(loop);
  }

  // Pick which adjacent hex around `enemy` the active unit will attack from, based on cursor position (HoMM3 style!)
  function getBestAttackFromHex(state, active, enemy, reachable, hoverPx) {
    if (!active || !enemy) return null;
    const candidates = [];
    const neighbors = Hex.getNeighbors(enemy.col, enemy.row);
    neighbors.forEach(n => {
      const isCurrent = (n.col === active.col && n.row === active.row);
      if (isCurrent || reachable.has(Hex.key(n.col, n.row))) {
        candidates.push({ col: n.col, row: n.row, isCurrent });
      }
    });
    if (candidates.length === 0) return null;
    if (!hoverPx) {
      const cur = candidates.find(c => c.isCurrent);
      return cur || candidates[0];
    }

    let best = candidates[0];
    let bestDist = Infinity;
    candidates.forEach(c => {
      const center = Hex.hexToPixel(c.col, c.row, layout.size, layout.originX, layout.originY);
      const d = Math.hypot(hoverPx.x - center.x, hoverPx.y - center.y);
      if (d < bestDist) {
        bestDist = d;
        best = c;
      }
    });
    return best;
  }

  // Draw floating hover tooltip near unit with HP/ATK/DEF + Damage/Kill + Retaliation Preview (B3)
  function drawHoverTooltip(state, stack, attackMode, active, cx, cy, canvasW, canvasH) {
    const atk = Combat.getEffectiveAttack(state, stack, true);
    const def = Combat.getEffectiveDefense(state, stack);
    const spd = Combat.getEffectiveSpeed(state, stack);
    const ammoStr = stack.def.isRanged ? `  🏹${stack.ammo}` : '';

    const lines = [
      { text: `${stack.def.icon} T${stack.def.tier} ${stack.def.name} (×${stack.count})`, color: '#fef08a' },
      { text: `❤️ ${stack.topHp}/${stack.def.hp}  ⚔️${atk}  🛡️${def}  ⚡${spd}${ammoStr}`, color: '#cbd5e1' }
    ];

    let hasAttack = false;
    if (attackMode && active && stack.side !== active.side) {
      hasAttack = true;
      const isR = attackMode === 'ranged';
      const est = Combat.estimateAttack(state, active, stack, isR);
      const killsStr = est.minKills === est.maxKills ? `${est.minKills}` : `${est.minKills}–${est.maxKills}`;
      const rangeTag = isR ? (est.isHalfRange ? '🏹½ (50%)' : '🏹 (100%)') : '⚔️';
      lines.push({
        text: `${rangeTag} Урон: ${est.minDmg}–${est.maxDmg} (вб'є ${killsStr})`,
        color: '#fca5a5'
      });
      lines.push({
        text: est.retaliates ? '↩️ ВОРОГ ДАСТЬ ВІДПОВІДЬ!' : '✅ Без зворотної атаки',
        color: est.retaliates ? '#fb923c' : '#4ade80'
      });
    }

    ctx.save();
    ctx.font = '700 11px -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif';
    let maxW = 0;
    lines.forEach(l => { maxW = Math.max(maxW, ctx.measureText(l.text).width); });

    const padX = 10;
    const padY = 7;
    const lineH = 16;
    const boxW = maxW + padX * 2;
    const boxH = lines.length * lineH + padY * 2;

    let bx = cx - boxW / 2;
    let by = cy - layout.size - boxH - 10;
    if (by < 6) by = cy + layout.size + 10;
    if (bx < 6) bx = 6;
    if (bx + boxW > canvasW - 6) bx = canvasW - boxW - 6;

    ctx.fillStyle = 'rgba(11, 14, 22, 0.95)';
    ctx.strokeStyle = hasAttack ? '#f87171' : '#eab308';
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.roundRect(bx, by, boxW, boxH, 8);
    ctx.fill();
    ctx.stroke();

    ctx.textAlign = 'left';
    ctx.textBaseline = 'top';
    lines.forEach((l, i) => {
      ctx.fillStyle = l.color;
      ctx.fillText(l.text, bx + padX, by + padY + i * lineH);
    });
    ctx.restore();
  }

  function drawFrame(state, uiState, now) {
    if (!canvas || !ctx || !state) return;

    const rect = canvas.parentElement.getBoundingClientRect();
    ctx.clearRect(0, 0, rect.width, rect.height);

    const { size, originX, originY } = layout;
    const isTactics = state.phase === 'tactics';
    const active = isTactics ? null : Combat.getActiveStack(state);
    const animPlaying = isAnimating();
    const reachable = (isTactics || uiState.pendingSpell || animPlaying) ? new Map() : Combat.getReachableForActive(state);

    const attackableMap = new Map();
    if (active && !uiState.pendingSpell && !animPlaying) {
      const enemies = Combat.getAliveStacks(state, 1 - active.side);
      enemies.forEach(e => {
        if (Combat.canShootTarget(state, active, e)) {
          attackableMap.set(e.id, 'ranged');
        } else {
          const dist = Hex.distance(active.col, active.row, e.col, e.row);
          if (dist === 1) {
            attackableMap.set(e.id, 'melee');
          } else {
            const ns = Hex.getNeighbors(e.col, e.row);
            if (ns.some(n => reachable.has(Hex.key(n.col, n.row)))) {
              attackableMap.set(e.id, 'melee');
            }
          }
        }
      });
    }

    const aoeSet = new Set();
    if (uiState.pendingSpell && uiState.pendingSpell.type === 'aoe_damage' && uiState.hoverHex) {
      Hex.getHexesInRadius(uiState.hoverHex.col, uiState.hoverHex.row, uiState.pendingSpell.radius || 1)
        .forEach(h => aoeSet.add(Hex.key(h.col, h.row)));
    }

    // 1. Draw hex tiles
    for (let r = 0; r < Hex.ROWS; r++) {
      for (let c = 0; c < Hex.COLS; c++) {
        const k = Hex.key(c, r);
        const { x, y } = Hex.hexToPixel(c, r, size, originX, originY);
        const isObstacle = state.obstacles.has(k);
        const isTacticsZone = isTactics && Combat.isValidTacticsHex(state, state.tacticsSide, c, r);
        const isReach = reachable.has(k);
        const isHover = uiState.hoverHex && uiState.hoverHex.col === c && uiState.hoverHex.row === r;
        const isAoe = aoeSet.has(k);

        drawHexPath(x, y, size * 0.96);

        if (isObstacle) {
          ctx.fillStyle = '#252a38';
        } else if (isTacticsZone) {
          ctx.fillStyle = isHover ? 'rgba(234, 179, 8, 0.36)' : 'rgba(20, 184, 166, 0.22)';
        } else if (isAoe) {
          ctx.fillStyle = 'rgba(249, 115, 22, 0.38)';
        } else if (isReach) {
          ctx.fillStyle = isHover ? 'rgba(45, 212, 191, 0.45)' : 'rgba(20, 184, 166, 0.22)';
        } else {
          ctx.fillStyle = ((c + r) % 2 === 0) ? '#141a29' : '#182032';
        }
        ctx.fill();

        ctx.lineWidth = isHover ? 2.2 : (isReach || isTacticsZone) ? 1.5 : 1;
        ctx.strokeStyle = isTacticsZone
          ? (isHover ? '#fde047' : 'rgba(45, 212, 191, 0.7)')
          : isAoe
            ? '#fb923c'
            : isReach
              ? (isHover ? '#5eead4' : 'rgba(45, 212, 191, 0.65)')
              : 'rgba(148, 163, 184, 0.16)';
        ctx.stroke();

        if (isObstacle) {
          ctx.font = `${Math.round(size * 0.85)}px sans-serif`;
          ctx.textAlign = 'center';
          ctx.textBaseline = 'middle';
          ctx.fillText('🪨', x, y);
        }
      }
    }

    const pulse = 0.5 + 0.5 * Math.sin(now / 220);
    const animP = currentAnim ? (now - currentAnim.start) / currentAnim.duration : 0;
    const animEvt = currentAnim ? currentAnim.evt : null;

    // Identify stacks that are still "visually alive" before their killing hit lands in the queue!
    const preDeathCounts = new Map();
    const recordPreDeath = (evt) => {
      if (evt.type === 'aoe_spell' && Array.isArray(evt.hits)) {
        evt.hits.forEach(h => {
          if (h.destroyed && h.defenderId && !preDeathCounts.has(h.defenderId)) {
            preDeathCounts.set(h.defenderId, h.preCount || 1);
          }
        });
      } else if (evt.destroyed && evt.defenderId && !preDeathCounts.has(evt.defenderId)) {
        preDeathCounts.set(evt.defenderId, evt.preCount || 1);
      }
    };
    if (animEvt && animP < 0.45) recordPreDeath(animEvt);
    pendingAnims.forEach(recordPreDeath);

    // 2. Draw CORPSES (dead stacks with count === 0, visible for Resurrection!)
    const isResurrectMode = uiState.pendingSpell && uiState.pendingSpell.type === 'resurrect';
    state.stacks.forEach(stack => {
      if (stack.count > 0 || preDeathCounts.has(stack.id)) return;
      // Only draw corpse if no living stack stands on top of it
      if (Combat.getStackAt(state, stack.col, stack.row)) return;
      const { x, y } = Hex.hexToPixel(stack.col, stack.row, size, originX, originY);

      ctx.save();
      if (isResurrectMode && active && stack.side === active.side) {
        drawHexPath(x, y, size * 0.92);
        ctx.fillStyle = `rgba(74, 222, 128, ${0.18 + pulse * 0.18})`;
        ctx.fill();
        ctx.strokeStyle = '#4ade80';
        ctx.lineWidth = 2;
        ctx.stroke();
      }
      ctx.globalAlpha = 0.48;
      ctx.beginPath();
      ctx.arc(x, y, size * 0.48, 0, Math.PI * 2);
      ctx.fillStyle = '#0f131d';
      ctx.fill();
      ctx.lineWidth = 1.5;
      ctx.strokeStyle = stack.side === 0 ? '#a16207' : '#991b1b';
      ctx.stroke();

      ctx.font = `${Math.round(size * 0.56)}px sans-serif`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(stack.def.icon, x, y);
      ctx.globalAlpha = 0.9;
      ctx.font = `${Math.round(size * 0.4)}px sans-serif`;
      ctx.fillText('☠️', x + size * 0.3, y + size * 0.28);
      ctx.restore();
    });

    // 3. Draw LIVING (and pre-death animated) unit stacks
    let hoveredStackForTooltip = null;
    let hoveredStackPos = null;

    state.stacks.forEach(stack => {
      const displayCount = stack.count > 0 ? stack.count : (preDeathCounts.get(stack.id) || 0);
      if (displayCount <= 0) return;

      let { x, y } = Hex.hexToPixel(stack.col, stack.row, size, originX, originY);
      let flashColor = null;

      if (animEvt && animP <= 1.25) {
        const clampedP = Math.min(1, animP);
        if (animEvt.type === 'move' && animEvt.attackerId === stack.id && animP <= 1) {
          const fromPx = Hex.hexToPixel(animEvt.from.col, animEvt.from.row, size, originX, originY);
          const toPx = Hex.hexToPixel(animEvt.to.col, animEvt.to.row, size, originX, originY);
          const ease = 1 - Math.pow(1 - clampedP, 2);
          x = fromPx.x + (toPx.x - fromPx.x) * ease;
          y = fromPx.y + (toPx.y - fromPx.y) * ease;
        } else if ((animEvt.type === 'melee' || animEvt.type === 'retaliate' || animEvt.type === 'ranged') && animEvt.attackerId === stack.id) {
          flashColor = 'rgba(250, 204, 21, 0.72)';
          if (animEvt.type !== 'ranged' && animP <= 1) {
            const toPx = Hex.hexToPixel(animEvt.to.col, animEvt.to.row, size, originX, originY);
            const lunge = Math.sin(clampedP * Math.PI) * 0.45;
            x += (toPx.x - x) * lunge;
            y += (toPx.y - y) * lunge;
          }
        } else if (animEvt.type === 'aoe_spell' && Array.isArray(animEvt.hits) && animEvt.hits.some(h => h.defenderId === stack.id)) {
          if (animP >= 0.2) {
            flashColor = 'rgba(249, 115, 22, 0.8)';
            if (animP <= 1) x += Math.sin(clampedP * Math.PI * 6) * 5 * (1 - clampedP);
          }
        } else if ((animEvt.type === 'melee' || animEvt.type === 'retaliate' || animEvt.type === 'ranged' || animEvt.type === 'spell') && animEvt.defenderId === stack.id) {
          if (animP >= 0.25) {
            flashColor = 'rgba(239, 68, 68, 0.78)';
            if (animP <= 1) {
              x += Math.sin(clampedP * Math.PI * 6) * 5 * (1 - clampedP);
            }
          }
        }
      }

      const isTacticsSelected = isTactics && uiState.tacticsSelectedId === stack.id;
      const isActive = (active && active.id === stack.id && !animPlaying) || isTacticsSelected;
      const attackMode = attackableMap.get(stack.id);
      const isHovered = uiState.hoverHex && uiState.hoverHex.col === stack.col && uiState.hoverHex.row === stack.row;

      if (isHovered && stack.count > 0) {
        hoveredStackForTooltip = stack;
        hoveredStackPos = { x, y };
      }

      if (isActive) {
        drawHexPath(x, y, size * (0.94 + pulse * 0.06));
        ctx.fillStyle = stack.side === 0
          ? `rgba(250, 204, 21, ${0.24 + pulse * 0.18})`
          : `rgba(248, 113, 113, ${0.24 + pulse * 0.18})`;
        ctx.fill();
        ctx.lineWidth = 3.2;
        ctx.strokeStyle = stack.side === 0 ? '#fef08a' : '#fca5a5';
        ctx.stroke();
      } else if (attackMode) {
        drawHexPath(x, y, size * 0.94);
        ctx.fillStyle = isHovered ? 'rgba(239, 68, 68, 0.45)' : 'rgba(239, 68, 68, 0.22)';
        ctx.fill();
        ctx.lineWidth = isHovered ? 3 : 2;
        ctx.strokeStyle = isHovered ? '#fecaca' : '#f87171';
        ctx.stroke();
      }

      if (flashColor) {
        drawHexPath(x, y, size * 0.96);
        ctx.fillStyle = flashColor;
        ctx.fill();
      }

      const rToken = size * 0.68;
      const sprite = getUnitSprite(stack.def.id);
      if (sprite) {
        ctx.save();
        ctx.beginPath();
        ctx.arc(x, y - size * 0.05, rToken, 0, Math.PI * 2);
        ctx.clip();
        ctx.drawImage(sprite, x - rToken, y - size * 0.05 - rToken, rToken * 2, rToken * 2);
        ctx.restore();
        ctx.beginPath();
        ctx.arc(x, y - size * 0.05, rToken, 0, Math.PI * 2);
        ctx.lineWidth = isActive ? 3.2 : 2.2;
        ctx.strokeStyle = isActive
          ? '#ffffff'
          : stack.side === 0 ? '#eab308' : '#ef4444';
        ctx.stroke();
      } else {
        ctx.beginPath();
        ctx.arc(x, y - size * 0.06, rToken, 0, Math.PI * 2);
        ctx.fillStyle = stack.side === 0 ? '#1e293b' : '#2d151b';
        ctx.fill();
        ctx.lineWidth = isActive ? 3.2 : 2.2;
        ctx.strokeStyle = isActive
          ? '#ffffff'
          : stack.side === 0 ? '#eab308' : '#ef4444';
        ctx.stroke();

        ctx.font = `${Math.round(size * 0.78)}px sans-serif`;
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText(stack.def.icon, x, y - size * 0.06);
      }

      const buffKeys = Object.keys(stack.buffs);
      if (buffKeys.length > 0) {
        ctx.font = `${Math.max(10, Math.round(size * 0.38))}px sans-serif`;
        const bIcon = stack.buffs.blind ? '🙈' : stack.buffs.haste ? '💨' : stack.buffs.slow || stack.buffs.chill ? '❄️' : stack.buffs.stone_skin ? '🪨' : stack.buffs.curse ? '☠️' : '✨';
        ctx.fillText(bIcon, x - size * 0.45, y - size * 0.45);
      }

      // Ammo badge top-right for ranged units
      if (stack.def.isRanged && stack.count > 0) {
        ctx.font = `800 ${Math.max(9, Math.round(size * 0.3))}px sans-serif`;
        ctx.fillStyle = stack.ammo > 0 ? '#bae6fd' : '#f87171';
        ctx.strokeStyle = '#000';
        ctx.lineWidth = 2.5;
        const aTxt = `🏹${stack.ammo}`;
        ctx.strokeText(aTxt, x + size * 0.42, y - size * 0.48);
        ctx.fillText(aTxt, x + size * 0.42, y - size * 0.48);
      }

      const hpPct = stack.count > 0 ? (stack.topHp / stack.def.hp) : 1;
      const barW = size * 1.1;
      const barH = Math.max(3, size * 0.12);
      ctx.fillStyle = 'rgba(0,0,0,0.75)';
      ctx.fillRect(x - barW / 2, y + size * 0.46, barW, barH);
      ctx.fillStyle = stack.side === 0 ? '#4ade80' : '#f87171';
      ctx.fillRect(x - barW / 2, y + size * 0.46, barW * hpPct, barH);

      const pillW = Math.max(22, size * 0.72);
      const pillH = Math.max(13, size * 0.42);
      const px = x + size * 0.22;
      const py = y + size * 0.14;
      ctx.fillStyle = stack.side === 0 ? '#ca8a04' : '#b91c1c';
      ctx.beginPath();
      ctx.roundRect(px - pillW / 2, py - pillH / 2, pillW, pillH, 4);
      ctx.fill();
      ctx.fillStyle = '#ffffff';
      ctx.font = `800 ${Math.max(9, Math.round(size * 0.34))}px sans-serif`;
      ctx.fillText(String(displayCount), px, py + 0.5);

      if (isActive) {
        const bob = Math.sin(now / 180) * 4;
        const my = y - size * 0.92 + bob;
        ctx.font = `900 ${Math.max(10, Math.round(size * 0.34))}px sans-serif`;
        ctx.strokeStyle = '#000';
        ctx.lineWidth = 3;
        const markerTxt = isTactics ? '▼ ОБРАНО' : '▼ ХІД';
        ctx.strokeText(markerTxt, x, my);
        ctx.fillStyle = '#fef08a';
        ctx.fillText(markerTxt, x, my);
      }

      if (attackMode && isHovered) {
        ctx.font = `${Math.round(size * 0.55)}px sans-serif`;
        ctx.fillText(attackMode === 'ranged' ? '🏹' : '⚔️', x, y - size * 0.78);
      }
    });

    // 4. Attack arrow / projectile / spell ring overlay
    if (animEvt && animP <= 1.25) {
      const clampedP = Math.min(1, animP);
      const fade = animP > 1 ? Math.max(0, 1 - (animP - 1) / 0.25) : 1;

      if (animEvt.type === 'melee' || animEvt.type === 'retaliate') {
        const fromPx = Hex.hexToPixel(animEvt.from.col, animEvt.from.row, size, originX, originY);
        const toPx = Hex.hexToPixel(animEvt.to.col, animEvt.to.row, size, originX, originY);
        const color = animEvt.type === 'retaliate' ? '#fb923c' : animEvt.lucky ? '#fde047' : '#ef4444';

        ctx.save();
        ctx.globalAlpha = fade;
        drawArrow(fromPx.x, fromPx.y, toPx.x, toPx.y, color, 4);
        if (clampedP >= 0.3) {
          ctx.font = `${Math.round(size * 0.85)}px sans-serif`;
          ctx.textAlign = 'center';
          ctx.textBaseline = 'middle';
          ctx.fillText(animEvt.type === 'retaliate' ? '↩️' : '💥', toPx.x, toPx.y);
        }
        ctx.restore();
      } else if (animEvt.type === 'ranged') {
        const fromPx = Hex.hexToPixel(animEvt.from.col, animEvt.from.row, size, originX, originY);
        const toPx = Hex.hexToPixel(animEvt.to.col, animEvt.to.row, size, originX, originY);
        const bx = fromPx.x + (toPx.x - fromPx.x) * clampedP;
        const by = fromPx.y + (toPx.y - fromPx.y) * clampedP;

        ctx.save();
        ctx.globalAlpha = fade;
        drawArrow(fromPx.x, fromPx.y, bx, by, '#fde047', 3);
        if (clampedP >= 0.8) {
          ctx.font = `${Math.round(size * 0.8)}px sans-serif`;
          ctx.textAlign = 'center';
          ctx.textBaseline = 'middle';
          ctx.fillText('💥', toPx.x, toPx.y);
        }
        ctx.restore();
      } else if (animEvt.type === 'aoe_spell') {
        ctx.save();
        ctx.globalAlpha = fade * (1 - clampedP * 0.35);
        const colColor = animEvt.school === 'fire' ? '#fb923c' : animEvt.school === 'water' ? '#38bdf8' : '#fde047';
        if (animEvt.isGlobal) {
          ctx.fillStyle = `rgba(239, 68, 68, ${0.28 * (1 - clampedP)})`;
          ctx.fillRect(0, 0, rect.width, rect.height);
        } else if (animEvt.center) {
          const cp = Hex.hexToPixel(animEvt.center.col, animEvt.center.row, size, originX, originY);
          ctx.beginPath();
          ctx.arc(cp.x, cp.y, size * (0.6 + clampedP * 2.1), 0, Math.PI * 2);
          ctx.fillStyle = animEvt.school === 'water' ? 'rgba(56, 189, 248, 0.25)' : 'rgba(249, 115, 22, 0.28)';
          ctx.fill();
          ctx.strokeStyle = colColor;
          ctx.lineWidth = 4;
          ctx.stroke();
        }
        (animEvt.hits || []).forEach(h => {
          const hp = Hex.hexToPixel(h.col, h.row, size, originX, originY);
          ctx.font = `${Math.round(size * 0.9)}px sans-serif`;
          ctx.textAlign = 'center';
          ctx.textBaseline = 'middle';
          ctx.fillText(animEvt.icon, hp.x, hp.y);
        });
        ctx.restore();
      } else if (animEvt.type === 'spell' || animEvt.type === 'morale') {
        const toPx = Hex.hexToPixel(animEvt.to.col, animEvt.to.row, size, originX, originY);
        ctx.save();
        ctx.globalAlpha = fade * (1 - clampedP * 0.4);
        ctx.beginPath();
        ctx.arc(toPx.x, toPx.y, size * (0.4 + clampedP * 1.25), 0, Math.PI * 2);
        ctx.strokeStyle = animEvt.type === 'morale' ? '#fde047' : animEvt.school === 'fire' ? '#fb923c' : animEvt.school === 'water' ? '#38bdf8' : animEvt.school === 'air' ? '#fde047' : '#a78bfa';
        ctx.lineWidth = 4;
        ctx.stroke();
        ctx.font = `${Math.round(size * 1.0)}px sans-serif`;
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText(animEvt.icon, toPx.x, toPx.y);
        ctx.restore();
      }
    }

    // 5. Floating damage / Luck / Morale texts
    activeFloats = activeFloats.filter(ft => now - ft.start < ft.duration);
    activeFloats.forEach(ft => {
      const progress = (now - ft.start) / ft.duration;
      const yOffset = progress * 38;
      ctx.save();
      ctx.globalAlpha = 1 - progress;
      const fSize = ft.big ? Math.max(15, Math.round(size * 0.62)) : Math.max(13, Math.round(size * 0.5));
      ctx.font = `900 ${fSize}px sans-serif`;
      ctx.textAlign = 'center';
      ctx.strokeStyle = '#000';
      ctx.lineWidth = 4;
      ctx.strokeText(ft.text, ft.x, ft.y - yOffset);
      ctx.fillStyle = ft.color;
      ctx.fillText(ft.text, ft.x, ft.y - yOffset);
      ctx.restore();
    });

    // 6. Directional Melee Attack Preview + Retaliation Arrow + Ranged Sightline + Hover Tooltip!
    if (hoveredStackForTooltip && hoveredStackPos && !animPlaying) {
      const hMode = attackableMap.get(hoveredStackForTooltip.id);
      if (hMode && active && hoveredStackForTooltip.side !== active.side) {
        const est = Combat.estimateAttack(state, active, hoveredStackForTooltip, hMode === 'ranged');

        if (hMode === 'melee') {
          const fromHex = getBestAttackFromHex(state, active, hoveredStackForTooltip, reachable, uiState.hoverPx);
          if (fromHex) {
            const fp = Hex.hexToPixel(fromHex.col, fromHex.row, size, originX, originY);
            const tp = hoveredStackPos;

            // Highlight chosen attack-from hex!
            drawHexPath(fp.x, fp.y, size * 0.92);
            ctx.fillStyle = est.retaliates ? 'rgba(251, 146, 60, 0.32)' : 'rgba(74, 222, 128, 0.28)';
            ctx.fill();
            ctx.lineWidth = 3;
            ctx.strokeStyle = est.retaliates ? '#fb923c' : '#4ade80';
            ctx.stroke();

            // Directional attack arrow from chosen side -> enemy
            const arrowColor = est.retaliates ? '#fb923c' : '#4ade80';
            drawArrow(fp.x, fp.y, tp.x, tp.y, arrowColor, 4);

            // If enemy WILL retaliate, draw reverse warning badge/arrow!
            if (est.retaliates) {
              ctx.save();
              ctx.font = `900 ${Math.max(10, Math.round(size * 0.34))}px sans-serif`;
              ctx.textAlign = 'center';
              ctx.strokeStyle = '#000';
              ctx.lineWidth = 3;
              const mx = (fp.x + tp.x) / 2;
              const my = (fp.y + tp.y) / 2 - 10;
              ctx.strokeText('↩️ ВІДПОВІДЬ', mx, my);
              ctx.fillStyle = '#fb923c';
              ctx.fillText('↩️ ВІДПОВІДЬ', mx, my);
              ctx.restore();
            }
          }
        } else if (hMode === 'ranged') {
          const ap = Hex.hexToPixel(active.col, active.row, size, originX, originY);
          const tp = hoveredStackPos;
          ctx.save();
          ctx.setLineDash([7, 5]);
          ctx.strokeStyle = est.isHalfRange ? '#facc15' : '#4ade80';
          ctx.lineWidth = 2.5;
          ctx.beginPath();
          ctx.moveTo(ap.x, ap.y);
          ctx.lineTo(tp.x, tp.y);
          ctx.stroke();
          ctx.restore();
        }
      }

      drawHoverTooltip(
        state,
        hoveredStackForTooltip,
        hMode,
        active,
        hoveredStackPos.x,
        hoveredStackPos.y,
        rect.width,
        rect.height
      );
    }
  }

  return {
    getAnimPause,
    getBestAttackFromHex,
    init,
    resize,
    getLayout,
    isAnimating,
    render,
    stopLoop
  };
})();
