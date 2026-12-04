// Core Heroes 3 / Luck Test Turn-Based Hex Combat Engine
// Pure logic, zero DOM dependencies — ready to port to Unity C#.

window.CombatEngine = (function () {
  const Hex = window.HexEngine;
  const FULL_RANGED_DIST = 5; // <= half battlefield (5 hexes) = 100% dmg; > 5 hexes = 50% dmg (full map range!)
  const MAX_RANGED_DIST = 99;

  function clamp(val, min, max) {
    return Math.max(min, Math.min(max, val));
  }

  function randInt(min, max) {
    return Math.floor(Math.random() * (max - min + 1)) + min;
  }

  function factionEmoji(faction) {
    if (faction === 'humans') return '☀️';
    if (faction === 'tieflings') return '🔥';
    if (faction === 'elves') return '🌿';
    if (faction === 'dwarves') return '⛏️';
    return '🗿';
  }

  function pushHistory(state, entry) {
    state.history.push(Object.assign({
      id: state.history.length + 1,
      round: state.round
    }, entry));
  }

  function buildHeroState(data, build, side) {
    const heroDef = data.heroes.find(h => h.id === build.heroId);
    const artSet = build.artifactSetId ? data.artifactSets.find(a => a.id === build.artifactSetId) : null;
    const customArtifacts = build.customArtifacts || [];
    const talents = build.talentIds.map(id => data.talents.find(t => t.id === id)).filter(Boolean);

    const stats = {
      attack: heroDef.stats.attack + (artSet ? artSet.bonuses.attack : 0),
      defense: heroDef.stats.defense + (artSet ? artSet.bonuses.defense : 0),
      spellPower: heroDef.stats.spellPower + (artSet ? artSet.bonuses.spellPower : 0),
      knowledge: heroDef.stats.knowledge + (artSet ? artSet.bonuses.knowledge : 0),
      speedBonus: (artSet ? artSet.bonuses.speed : 0),
      luck: (artSet ? artSet.bonuses.luck : 0),
      magicResist: (artSet ? artSet.bonuses.magicResist : 0),
      meleeDmgPct: 0,
      rangedDmgPct: 0,
      dmgTakenPct: 0,
      spellDmgPct: 0,
      bonusMana: 0
    };

    customArtifacts.forEach(art => {
      const b = art.bonuses || {};
      if (b.attack) stats.attack += b.attack;
      if (b.defense) stats.defense += b.defense;
      if (b.spellPower) stats.spellPower += b.spellPower;
      if (b.knowledge) stats.knowledge += b.knowledge;
      if (b.speed) stats.speedBonus += b.speed;
      if (b.luck) stats.luck += b.luck;
      if (b.magicResist) stats.magicResist += b.magicResist;
    });

    if (heroDef.id === 'xavian') stats.defense += 2;
    if (heroDef.id === 'torgar') stats.magicResist += 15;
    if (heroDef.id === 'ragnar') stats.meleeDmgPct += 10;
    if (heroDef.id === 'zarok') stats.attack += 2;
    if (heroDef.id === 'vira') stats.luck += 15;
    if (heroDef.id === 'draken') stats.speedBonus += 1;
    // Elves & Dwarves hero passives
    if (heroDef.id === 'eldrin') stats.rangedDmgPct += 20;
    if (heroDef.id === 'celesta') stats.speedBonus += 1;
    if (heroDef.id === 'talorin') stats.luck += 15;
    if (heroDef.id === 'virian') stats.meleeDmgPct += 10;
    if (heroDef.id === 'brinn') stats.defense += 2;
    if (heroDef.id === 'flori') stats.magicResist += 15;
    if (heroDef.id === 'krag') stats.meleeDmgPct += 12;
    if (heroDef.id === 'zinda') stats.dmgTakenPct -= 10;

    talents.forEach(t => {
      if (t.bonus.meleeDmgPct) stats.meleeDmgPct += t.bonus.meleeDmgPct;
      if (t.bonus.dmgTakenPct) stats.dmgTakenPct += t.bonus.dmgTakenPct;
      if (t.bonus.rangedDmgPct) stats.rangedDmgPct += t.bonus.rangedDmgPct;
      if (t.bonus.speed) stats.speedBonus += t.bonus.speed;
      if (t.bonus.luck) stats.luck += t.bonus.luck;
      if (t.bonus.magicResist) stats.magicResist += t.bonus.magicResist;
      if (t.bonus.spellDmgPct) stats.spellDmgPct += t.bonus.spellDmgPct;
      if (t.bonus.bonusMana) stats.bonusMana += t.bonus.bonusMana;
    });

    // Cap total hero speed bonus at +2 so neither side sweeps round 1 uncontested
    stats.speedBonus = Math.min(2, stats.speedBonus);

    const maxMana = 50 + stats.knowledge * 10 + stats.bonusMana;
    const spells = build.spellIds.map(id => data.spells.find(s => s.id === id)).filter(Boolean);

    return {
      side,
      def: heroDef,
      artifactSet: artSet,
      customArtifacts,
      talents,
      stats,
      mana: maxMana,
      maxMana,
      spells,
      castThisRound: false
    };
  }

  function createBattle(data, buildP1, buildP2, mode) {
    const heroes = [
      buildHeroState(data, buildP1, 0),
      buildHeroState(data, buildP2, 1)
    ];

    const stacks = [];
    let nextId = 1;
    const startRows = [1, 2, 3, 4, 5, 6, 7];

    [buildP1, buildP2].forEach((build, side) => {
      const col = side === 0 ? 0 : Hex.COLS - 1;
      build.army.forEach((slot, idx) => {
        const unitDef = data.units.find(u => u.id === slot.unitId);
        if (!unitDef || slot.count <= 0) return;
        stacks.push({
          id: nextId++,
          side,
          def: unitDef,
          col,
          row: startRows[idx % startRows.length],
          count: slot.count,
          initialCount: slot.count,
          topHp: unitDef.hp,
          ammo: unitDef.ammo || 0,
          retaliatedThisRound: false,
          defending: false,
          shieldUsedThisRound: false,
          moraleUsedThisRound: false,
          acted: false,
          waited: false,
          buffs: {}
        });
      });
    });

    const obstacles = new Set();
    let tries = 0;
    while (obstacles.size < 4 && tries < 40) {
      tries++;
      const c = randInt(3, 7);
      const r = randInt(1, 7);
      obstacles.add(Hex.key(c, r));
    }

    const state = {
      data,
      mode,
      phase: 'tactics',   // 'tactics' (pre-battle positioning) -> 'battle'
      tacticsSide: 0,     // 0 = P1 places in cols 0..1; in hotseat then 1 = P2 places in cols 9..10
      round: 1,
      heroes,
      stacks,
      obstacles,
      turnQueue: [],
      activeStackId: null,
      winner: null,
      surrenderedSide: null,
      history: [],
      animQueue: [],
      stats: {
        totalDamage: [0, 0],
        unitsLost: [0, 0],
        biggestHit: [0, 0],
        spellsCast: [0, 0]
      }
    };

    pushHistory(state, {
      type: 'system',
      side: -1,
      text: '🧭 Фаза тактики: розстав свої війська перед боєм!'
    });

    return state;
  }

  function isValidTacticsHex(state, side, col, row) {
    if (!Hex.inBounds(col, row)) return false;
    if (state.obstacles.has(Hex.key(col, row))) return false;
    return side === 0 ? (col === 0 || col === 1) : (col === Hex.COLS - 2 || col === Hex.COLS - 1);
  }

  function placeOrSwapTactics(state, stackId, col, row) {
    if (state.phase !== 'tactics') return false;
    const stack = getStackById(state, stackId);
    if (!stack || stack.side !== state.tacticsSide) return false;
    if (!isValidTacticsHex(state, state.tacticsSide, col, row)) return false;

    const existing = getStackAt(state, col, row);
    if (existing && existing.id !== stack.id) {
      if (existing.side !== stack.side) return false;
      const oldCol = stack.col;
      const oldRow = stack.row;
      stack.col = col;
      stack.row = row;
      existing.col = oldCol;
      existing.row = oldRow;
      return true;
    }

    stack.col = col;
    stack.row = row;
    return true;
  }

  function finishTactics(state) {
    if (state.phase !== 'tactics') return;
    if (state.mode === 'hotseat' && state.tacticsSide === 0) {
      state.tacticsSide = 1;
      return;
    }
    state.phase = 'battle';
    pushHistory(state, {
      type: 'system',
      side: -1,
      text: '⚔️ Бій розпочато! Раунд 1.'
    });
    startNewRound(state, true);
  }

  function getAliveStacks(state, side) {
    return state.stacks.filter(s => s.count > 0 && (side === undefined || s.side === side));
  }

  function getStackAt(state, col, row) {
    return state.stacks.find(s => s.count > 0 && s.col === col && s.row === row) || null;
  }

  function getDeadStackAt(state, col, row, side) {
    return state.stacks.find(
      s => s.count === 0 && s.col === col && s.row === row && (side === undefined || s.side === side)
    ) || null;
  }

  function getStackById(state, id) {
    return state.stacks.find(s => s.id === id) || null;
  }

  function getEffectiveSpeed(state, stack) {
    const hero = state.heroes[stack.side];
    let spd = stack.def.speed + hero.stats.speedBonus;
    if (stack.buffs.haste > 0) spd += 2;
    if (stack.buffs.prayer > 0) spd += 2;
    if (stack.buffs.slow > 0) spd -= 2;
    if (stack.buffs.chill > 0) spd -= 2;
    return Math.max(2, spd);
  }

  function getEffectiveAttack(state, stack, isMelee) {
    const hero = state.heroes[stack.side];
    let atk = stack.def.attack + hero.stats.attack;
    if (isMelee && stack.buffs.bloodlust > 0) atk += 5;
    if (stack.buffs.prayer > 0) atk += 3;
    if (stack.buffs.slayer > 0) atk += 6;
    if (stack.buffs.precision > 0) atk += 3;
    if (stack.buffs.weakness > 0) atk = Math.max(1, atk - 5);
    return atk;
  }

  function getEffectiveDefense(state, stack) {
    const hero = state.heroes[stack.side];
    let def = stack.def.defense + hero.stats.defense;
    if (stack.buffs.stone_skin > 0) def += 5;
    if (stack.buffs.prayer > 0) def += 3;
    if (stack.defending) def += Math.max(2, Math.round(def * 0.25));
    return def;
  }

  function isEnemyAdjacent(state, stack) {
    const neighbors = Hex.getNeighbors(stack.col, stack.row);
    for (let i = 0; i < neighbors.length; i++) {
      const other = getStackAt(state, neighbors[i].col, neighbors[i].row);
      if (other && other.side !== stack.side) return true;
    }
    return false;
  }

  function canShoot(state, stack) {
    return stack.def.isRanged && stack.ammo > 0 && !isEnemyAdjacent(state, stack);
  }

  function canShootTarget(state, attacker, target) {
    if (!canShoot(state, attacker)) return false;
    const dist = Hex.distance(attacker.col, attacker.row, target.col, target.row);
    return dist > 1 && dist <= MAX_RANGED_DIST;
  }

  function getBlockedSet(state, excludeStackId) {
    const blocked = new Set(state.obstacles);
    state.stacks.forEach(s => {
      if (s.count > 0 && s.id !== excludeStackId) {
        blocked.add(Hex.key(s.col, s.row));
      }
    });
    return blocked;
  }

  function getReachableForActive(state) {
    const active = getActiveStack(state);
    if (!active) return new Map();
    const speed = getEffectiveSpeed(state, active);
    const blocked = getBlockedSet(state, active.id);
    return Hex.getReachableHexes(active.col, active.row, speed, active.def.isFlying, blocked);
  }

  function getActiveStack(state) {
    if (state.winner !== null) return null;
    return state.stacks.find(s => s.id === state.activeStackId && s.count > 0) || null;
  }

  function startNewRound(state, isFirst) {
    if (!isFirst) {
      state.round += 1;
      pushHistory(state, {
        type: 'system',
        side: -1,
        text: `— Початок Раунду ${state.round} —`
      });
    }
    state.heroes.forEach(h => { h.castThisRound = false; });
    state.stacks.forEach(s => {
      if (s.count <= 0) return;
      s.acted = false;
      s.waited = false;
      s.defending = false;
      s.retaliatedThisRound = false;
      s.shieldUsedThisRound = false;
      s.moraleUsedThisRound = false;
      if (!isFirst) {
        Object.keys(s.buffs).forEach(k => {
          if (s.buffs[k] > 0) {
            s.buffs[k] -= 1;
            if (s.buffs[k] <= 0) delete s.buffs[k];
          }
        });
      }
    });

    rebuildTurnQueue(state);
    advanceTurn(state);
  }

  function rebuildTurnQueue(state) {
    const unacted = state.stacks.filter(s => s.count > 0 && !s.acted && !s.waited);
    const waited = state.stacks.filter(s => s.count > 0 && !s.acted && s.waited);

    // Higher speed acts first; tie-breaker favors Player 1 then higher tier
    unacted.sort((a, b) => {
      const diff = getEffectiveSpeed(state, b) - getEffectiveSpeed(state, a);
      if (diff !== 0) return diff;
      if (a.side !== b.side) return a.side - b.side;
      return b.def.tier - a.def.tier || a.id - b.id;
    });

    waited.sort((a, b) => {
      const diff = getEffectiveSpeed(state, a) - getEffectiveSpeed(state, b);
      if (diff !== 0) return diff;
      if (a.side !== b.side) return a.side - b.side;
      return a.id - b.id;
    });

    state.turnQueue = [...unacted.map(s => s.id), ...waited.map(s => s.id)];
  }

  function checkWinner(state) {
    if (state.winner !== null) return true;
    const p1Alive = getAliveStacks(state, 0).length;
    const p2Alive = getAliveStacks(state, 1).length;
    if (p1Alive === 0 && p2Alive === 0) {
      state.winner = -1;
      state.activeStackId = null;
      pushHistory(state, { type: 'system', side: -1, text: '⚖️ Нічия! Обидві армії полягли.' });
      return true;
    }
    if (p2Alive === 0) {
      state.winner = 0;
      state.activeStackId = null;
      pushHistory(state, { type: 'system', side: 0, text: `🏆 Перемога Гравця 1 (${state.heroes[0].def.name})!` });
      return true;
    }
    if (p1Alive === 0) {
      state.winner = 1;
      state.activeStackId = null;
      pushHistory(state, { type: 'system', side: 1, text: `🏆 Перемога ${state.mode === 'ai' ? 'ШІ' : 'Гравця 2'} (${state.heroes[1].def.name})!` });
      return true;
    }
    return false;
  }

  // A4: Surrender
  function surrender(state, side) {
    if (state.winner !== null) return;
    state.surrenderedSide = side;
    state.winner = 1 - side;
    state.activeStackId = null;
    const loserName = side === 0 ? 'Гравець 1' : (state.mode === 'ai' ? 'ШІ' : 'Гравець 2');
    pushHistory(state, { type: 'system', side, text: `🏳️ ${loserName} відступив з поля бою.` });
  }

  function advanceTurn(state) {
    if (checkWinner(state)) return;

    rebuildTurnQueue(state);
    if (state.turnQueue.length === 0) {
      startNewRound(state, false);
      return;
    }

    const nextId = state.turnQueue[0];
    const nextStack = state.stacks.find(s => s.id === nextId);

    if (nextStack && nextStack.buffs.blind > 0) {
      nextStack.acted = true;
      pushHistory(state, {
        type: 'status',
        side: nextStack.side,
        attackerId: nextStack.id,
        text: `🙈 ${nextStack.def.name} осліплений і пропускає хід.`
      });
      advanceTurn(state);
      return;
    }

    state.activeStackId = nextId;
  }

  // A3: Morale check (+1 extra turn, 10% base chance, 15% with Celestial Lion)
  function tryMoraleBonus(state, stack) {
    if (state.winner !== null || stack.count <= 0) return false;
    if (stack.moraleUsedThisRound || stack.def.id === 'iron_sentinel') return false;
    const hasLion = getAliveStacks(state, stack.side).some(s => s.def.id === 'celestial_lion');
    const chance = hasLion ? 15 : 10;
    if (Math.random() * 100 < chance) {
      stack.moraleUsedThisRound = true;
      stack.acted = false;
      state.activeStackId = stack.id;
      state.animQueue.push({
        type: 'morale',
        attackerId: stack.id,
        to: { col: stack.col, row: stack.row },
        icon: '✨',
        label: '✨ Мораль! +1 хід',
        labelColor: '#fde047'
      });
      pushHistory(state, {
        type: 'status',
        side: stack.side,
        attackerId: stack.id,
        text: `✨ Мораль! ${stack.def.icon} ${stack.def.name} отримує додатковий хід!`
      });
      rebuildTurnQueue(state);
      // Put this stack right at the front of the queue
      state.turnQueue = [stack.id, ...state.turnQueue.filter(id => id !== stack.id)];
      return true;
    }
    return false;
  }

  function getDamageMultiplier(state, attacker, defender, isRanged) {
    const atkHero = state.heroes[attacker.side];
    const defHero = state.heroes[defender.side];

    const atk = getEffectiveAttack(state, attacker, !isRanged);
    const def = getEffectiveDefense(state, defender);
    let mod = 1.0;
    if (atk >= def) {
      mod += Math.min(3.0, (atk - def) * 0.05);
    } else {
      mod -= Math.min(0.7, (def - atk) * 0.025);
    }

    if (!isRanged) {
      mod *= 1 + (atkHero.stats.meleeDmgPct / 100);
      if (attacker.def.id === 'pit_fiend') mod *= 1.15;
    } else {
      mod *= 1 + (atkHero.stats.rangedDmgPct / 100);
      if (attacker.buffs.precision > 0) mod *= 1.3;
      // Long-range penalty (6..8 hexes -> 50% dmg, HoMM3 broken arrow)
      const dist = Hex.distance(attacker.col, attacker.row, defender.col, defender.row);
      if (dist > FULL_RANGED_DIST) {
        mod *= 0.5;
      }
    }

    if (!isRanged && attacker.def.isRanged && !attacker.def.noMeleePenalty) {
      mod *= 0.5;
    }

    mod *= 1 + (defHero.stats.dmgTakenPct / 100);
    if (defender.buffs.shield > 0) mod *= 0.75;

    if (defender.def.id === 'human_militia' && !defender.shieldUsedThisRound) {
      mod *= 0.85;
    }

    return mod;
  }

  // Check whether defender will retaliate against this attack
  function willRetaliate(attacker, defender, isRanged) {
    if (isRanged) return false;
    if (defender.retaliatedThisRound) return false;
    if (attacker.def.noRetaliation) return false;
    if (defender.buffs && defender.buffs.blind > 0) return false;
    return true;
  }

  // Hover damage, kill, range-penalty & retaliation preview!
  function estimateAttack(state, attacker, defender, isRanged) {
    const cursed = attacker.buffs.curse > 0;
    const mod = getDamageMultiplier(state, attacker, defender, isRanged);
    const minDmg = Math.max(1, Math.round(attacker.count * attacker.def.minDmg * mod));
    const maxDmg = Math.max(1, Math.round(attacker.count * (cursed ? attacker.def.minDmg : attacker.def.maxDmg) * mod));

    const calcKills = (dmg) => {
      const totalBefore = (defender.count - 1) * defender.def.hp + defender.topHp;
      const totalAfter = Math.max(0, totalBefore - dmg);
      const newCount = totalAfter === 0 ? 0 : Math.ceil(totalAfter / defender.def.hp);
      return defender.count - newCount;
    };

    const minKills = calcKills(minDmg);
    const maxKills = calcKills(maxDmg);
    const dist = Hex.distance(attacker.col, attacker.row, defender.col, defender.row);
    const isHalfRange = isRanged && dist > FULL_RANGED_DIST;
    const retaliates = willRetaliate(attacker, defender, isRanged) && minKills < defender.count;

    return {
      minDmg,
      maxDmg,
      minKills,
      maxKills,
      isRanged,
      isHalfRange,
      retaliates
    };
  }

  function computeDamage(state, attacker, defender, isRanged, isRetaliation) {
    const atkHero = state.heroes[attacker.side];
    let totalBase = 0;
    const cursed = attacker.buffs.curse > 0;
    for (let i = 0; i < Math.min(attacker.count, 20); i++) {
      totalBase += cursed ? attacker.def.minDmg : randInt(attacker.def.minDmg, attacker.def.maxDmg);
    }
    if (attacker.count > 20) {
      const avg = cursed ? attacker.def.minDmg : (attacker.def.minDmg + attacker.def.maxDmg) / 2;
      totalBase += avg * (attacker.count - 20);
    }

    let mod = getDamageMultiplier(state, attacker, defender, isRanged);
    if (defender.def.id === 'human_militia' && !defender.shieldUsedThisRound) {
      defender.shieldUsedThisRound = true;
    }

    let lucky = false;
    let luckChance = atkHero.stats.luck;
    if (attacker.def.id === 'bone_devil') luckChance += 10;
    if (attacker.def.id === 'faerie_dragon') luckChance += 15;
    if (attacker.buffs.fortune > 0) luckChance += 35;
    if (!isRetaliation && luckChance > 0 && Math.random() * 100 < luckChance) {
      mod *= 1.75;
      lucky = true;
    }

    const finalDmg = Math.max(1, Math.round(totalBase * mod));
    return { dmg: finalDmg, lucky };
  }

  function applyDamageToStack(state, target, dmg, attackerSide) {
    const preCount = target.count;
    const totalHpBefore = (target.count - 1) * target.def.hp + target.topHp;
    const totalHpAfter = Math.max(0, totalHpBefore - dmg);
    const newCount = totalHpAfter === 0 ? 0 : Math.ceil(totalHpAfter / target.def.hp);
    const killed = target.count - newCount;

    target.count = newCount;
    if (newCount === 0) {
      target.topHp = 0;
    } else {
      const rem = totalHpAfter % target.def.hp;
      target.topHp = rem === 0 ? target.def.hp : rem;
    }

    if (target.buffs.blind > 0) {
      delete target.buffs.blind;
    }

    // Track battle statistics (A2)
    if (attackerSide === 0 || attackerSide === 1) {
      state.stats.totalDamage[attackerSide] += dmg;
      if (dmg > state.stats.biggestHit[attackerSide]) {
        state.stats.biggestHit[attackerSide] = dmg;
      }
    }
    state.stats.unitsLost[target.side] += killed;

    return { killed, preCount, destroyed: newCount === 0 };
  }

  function moveStack(state, stack, col, row) {
    const fromCol = stack.col;
    const fromRow = stack.row;
    stack.col = col;
    stack.row = row;
    stack.acted = true;

    state.animQueue.push({
      type: 'move',
      attackerId: stack.id,
      icon: stack.def.icon,
      from: { col: fromCol, row: fromRow },
      to: { col, row }
    });

    pushHistory(state, {
      type: 'move',
      side: stack.side,
      attackerId: stack.id,
      attackerIcon: stack.def.icon,
      attackerFaction: factionEmoji(stack.def.faction),
      attackerTier: stack.def.tier,
      attackerName: stack.def.name,
      text: `перемістився на (${col + 1}, ${row + 1})`
    });

    if (!tryMoraleBonus(state, stack)) {
      advanceTurn(state);
    }
  }

  function attackStack(state, attacker, defender, moveToHex) {
    const ranged = !moveToHex && canShootTarget(state, attacker, defender);

    if (moveToHex) {
      const fromCol = attacker.col;
      const fromRow = attacker.row;
      attacker.col = moveToHex.col;
      attacker.row = moveToHex.row;
      state.animQueue.push({
        type: 'move',
        attackerId: attacker.id,
        icon: attacker.def.icon,
        from: { col: fromCol, row: fromRow },
        to: { col: moveToHex.col, row: moveToHex.row }
      });
    }
    if (ranged) {
      attacker.ammo = Math.max(0, attacker.ammo - 1);
    }

    const { dmg, lucky } = computeDamage(state, attacker, defender, ranged, false);
    const res = applyDamageToStack(state, defender, dmg, attacker.side);

    state.animQueue.push({
      type: ranged ? 'ranged' : 'melee',
      attackerId: attacker.id,
      defenderId: defender.id,
      from: { col: attacker.col, row: attacker.row },
      to: { col: defender.col, row: defender.row },
      icon: ranged ? '🏹' : '⚔️',
      dmg,
      killed: res.killed,
      preCount: res.preCount,
      destroyed: res.destroyed,
      lucky
    });

    pushHistory(state, {
      type: ranged ? 'ranged' : 'melee',
      side: attacker.side,
      attackerId: attacker.id,
      targetId: defender.id,
      attackerIcon: attacker.def.icon,
      attackerFaction: factionEmoji(attacker.def.faction),
      attackerTier: attacker.def.tier,
      attackerName: attacker.def.name,
      targetIcon: defender.def.icon,
      targetFaction: factionEmoji(defender.def.faction),
      targetTier: defender.def.tier,
      targetName: defender.def.name,
      dmg,
      killed: res.killed,
      lucky
    });

    if (!res.destroyed && attacker.def.chillOnHit) {
      defender.buffs.chill = 2;
    }

    const hasFireShield = defender.def.id === 'fire_elemental' || (defender.buffs && defender.buffs.fire_shield > 0);
    if (!ranged && !res.destroyed && hasFireShield) {
      const reflectPct = (defender.buffs && defender.buffs.fire_shield > 0) ? 0.25 : 0.15;
      const reflect = Math.max(1, Math.round(dmg * reflectPct));
      const refRes = applyDamageToStack(state, attacker, reflect, defender.side);
      state.animQueue.push({
        type: 'spell',
        attackerId: defender.id,
        defenderId: attacker.id,
        from: { col: defender.col, row: defender.row },
        to: { col: attacker.col, row: attacker.row },
        icon: '🔥',
        school: 'fire',
        dmg: reflect,
        killed: refRes.killed,
        preCount: refRes.preCount,
        destroyed: refRes.destroyed
      });
      pushHistory(state, {
        type: 'spell',
        side: defender.side,
        targetId: attacker.id,
        spellIcon: '🔥',
        spellName: 'Вогняний щит',
        targetIcon: attacker.def.icon,
        targetFaction: factionEmoji(attacker.def.faction),
        targetTier: attacker.def.tier,
        targetName: attacker.def.name,
        dmg: reflect,
        killed: refRes.killed
      });
    }

    // Retaliation (melee only)
    if (
      !ranged &&
      !res.destroyed &&
      attacker.count > 0 &&
      !defender.retaliatedThisRound &&
      !attacker.def.noRetaliation &&
      !(defender.buffs.blind > 0)
    ) {
      defender.retaliatedThisRound = true;
      const ret = computeDamage(state, defender, attacker, false, true);
      const retRes = applyDamageToStack(state, attacker, ret.dmg, defender.side);

      state.animQueue.push({
        type: 'retaliate',
        attackerId: defender.id,
        defenderId: attacker.id,
        from: { col: defender.col, row: defender.row },
        to: { col: attacker.col, row: attacker.row },
        icon: '↩️',
        dmg: ret.dmg,
        killed: retRes.killed,
        preCount: retRes.preCount,
        destroyed: retRes.destroyed,
        lucky: false
      });

      pushHistory(state, {
        type: 'retaliate',
        side: defender.side,
        attackerId: defender.id,
        targetId: attacker.id,
        attackerIcon: defender.def.icon,
        attackerFaction: factionEmoji(defender.def.faction),
        attackerTier: defender.def.tier,
        attackerName: defender.def.name,
        targetIcon: attacker.def.icon,
        targetFaction: factionEmoji(attacker.def.faction),
        targetTier: attacker.def.tier,
        targetName: attacker.def.name,
        dmg: ret.dmg,
        killed: retRes.killed,
        lucky: false
      });
    }

    attacker.acted = true;
    if (checkWinner(state)) return;
    if (!tryMoraleBonus(state, attacker)) {
      advanceTurn(state);
    }
  }

  function waitTurn(state) {
    const active = getActiveStack(state);
    if (!active || active.waited) return false;
    active.waited = true;
    pushHistory(state, {
      type: 'status',
      side: active.side,
      attackerId: active.id,
      text: `⏳ ${active.def.icon} ${active.def.name} очікує.`
    });
    advanceTurn(state);
    return true;
  }

  function defendTurn(state) {
    const active = getActiveStack(state);
    if (!active) return false;
    active.defending = true;
    active.acted = true;
    pushHistory(state, {
      type: 'status',
      side: active.side,
      attackerId: active.id,
      text: `🛡️ ${active.def.icon} ${active.def.name} в обороні (+25% Захисту).`
    });
    advanceTurn(state);
    return true;
  }

  function castSpell(state, spellId, targetCol, targetRow) {
    const active = getActiveStack(state);
    if (!active) return { ok: false, reason: 'Немає активного стеку' };
    const hero = state.heroes[active.side];
    if (hero.castThisRound) return { ok: false, reason: 'Герой вже чаклував у цьому раунді' };

    const spell = hero.spells.find(s => s.id === spellId);
    if (!spell) return { ok: false, reason: 'Закляття недоступне' };
    if (hero.mana < spell.mana) return { ok: false, reason: 'Недостатньо мани' };

    const sp = hero.stats.spellPower;
    let schoolBonus = 1 + (hero.stats.spellDmgPct / 100);
    if (hero.def.id === 'lyra' && spell.school === 'air') schoolBonus += 0.2;
    if ((hero.def.id === 'asmodeus' || hero.def.id === 'durgan') && spell.school === 'fire') schoolBonus += 0.2;
    if (hero.def.id === 'lilith' && spell.school === 'water') schoolBonus += 0.2;
    if ((hero.def.id === 'celine' || hero.def.id === 'liriel') && (spell.type === 'heal' || spell.type === 'resurrect')) schoolBonus += 0.25;

    let targetStack = getStackAt(state, targetCol, targetRow);

    // Resurrection can target BOTH living allies AND ally corpses (if tile is unoccupied)!
    if (spell.type === 'resurrect' && !targetStack) {
      targetStack = getDeadStackAt(state, targetCol, targetRow, hero.side);
    }

    if (spell.target === 'enemy' && (!targetStack || targetStack.side === hero.side)) {
      return { ok: false, reason: 'Оберіть ворожий стек' };
    }
    if (spell.target === 'ally' && (!targetStack || targetStack.side !== hero.side)) {
      return { ok: false, reason: spell.type === 'resurrect' ? 'Оберіть союзника або труп ☠️' : 'Оберіть союзний стек' };
    }
    if (spell.target === 'empty_hex' && (targetStack || state.obstacles.has(Hex.key(targetCol, targetRow)))) {
      return { ok: false, reason: 'Оберіть вільний гекс' };
    }

    hero.mana -= spell.mana;
    hero.castThisRound = true;
    state.stats.spellsCast[hero.side] += 1;

    const calcSpellDmg = (base, target) => {
      const raw = (base + sp * spell.spMult) * schoolBonus;
      const targetHero = state.heroes[target.side];
      const totalResist = clamp(target.def.magicResist + targetHero.stats.magicResist, 0, 75);
      return Math.max(1, Math.round(raw * (1 - totalResist / 100)));
    };

    if (spell.type === 'damage') {
      const dmg = calcSpellDmg(spell.basePower, targetStack);
      const res = applyDamageToStack(state, targetStack, dmg, hero.side);
      state.animQueue.push({
        type: 'spell',
        defenderId: targetStack.id,
        icon: spell.icon,
        to: { col: targetCol, row: targetRow },
        school: spell.school,
        dmg,
        killed: res.killed,
        preCount: res.preCount,
        destroyed: res.destroyed
      });
      pushHistory(state, {
        type: 'spell',
        side: hero.side,
        targetId: targetStack.id,
        spellIcon: spell.icon,
        spellName: spell.name,
        heroName: hero.def.name,
        targetIcon: targetStack.def.icon,
        targetFaction: factionEmoji(targetStack.def.faction),
        targetTier: targetStack.def.tier,
        targetName: targetStack.def.name,
        dmg,
        killed: res.killed
      });
    } else if (spell.type === 'aoe_damage' || spell.type === 'global_damage' || spell.type === 'enemy_global_damage') {
      // Simultaneous AoE explosion: single animQueue event hitting all targets at once!
      const affectedStacks = [];
      if (spell.type === 'global_damage') {
        getAliveStacks(state).forEach(s => affectedStacks.push(s));
      } else if (spell.type === 'enemy_global_damage') {
        getAliveStacks(state, 1 - hero.side).forEach(s => affectedStacks.push(s));
      } else {
        const hexes = Hex.getHexesInRadius(targetCol, targetRow, spell.radius || 1);
        hexes.forEach(h => {
          const s = getStackAt(state, h.col, h.row);
          if (s) affectedStacks.push(s);
        });
      }

      const hits = [];
      affectedStacks.forEach(s => {
        const dmg = calcSpellDmg(spell.basePower, s);
        const res = applyDamageToStack(state, s, dmg, hero.side);
        hits.push({
          defenderId: s.id,
          col: s.col,
          row: s.row,
          dmg,
          killed: res.killed,
          preCount: res.preCount,
          destroyed: res.destroyed
        });
        pushHistory(state, {
          type: 'spell',
          side: hero.side,
          targetId: s.id,
          spellIcon: spell.icon,
          spellName: spell.name,
          heroName: hero.def.name,
          targetIcon: s.def.icon,
          targetFaction: factionEmoji(s.def.faction),
          targetTier: s.def.tier,
          targetName: s.def.name,
          dmg,
          killed: res.killed
        });
      });

      state.animQueue.push({
        type: 'aoe_spell',
        icon: spell.icon,
        school: spell.school,
        center: { col: targetCol, row: targetRow },
        isGlobal: spell.type === 'global_damage' || spell.type === 'enemy_global_damage',
        hits
      });
    } else if (spell.type === 'chain_damage') {
      // П2: Push individual type: 'spell' history entries for each chain target!
      let current = targetStack;
      const hitIds = new Set();
      let mult = 1.0;
      for (let j = 0; j <= (spell.jumps || 3) && current; j++) {
        hitIds.add(current.id);
        const dmg = Math.max(1, Math.round(calcSpellDmg(spell.basePower, current) * mult));
        const res = applyDamageToStack(state, current, dmg, hero.side);
        state.animQueue.push({
          type: 'spell',
          defenderId: current.id,
          icon: spell.icon,
          to: { col: current.col, row: current.row },
          school: spell.school,
          dmg,
          killed: res.killed,
          preCount: res.preCount,
          destroyed: res.destroyed
        });
        pushHistory(state, {
          type: 'spell',
          side: hero.side,
          targetId: current.id,
          spellIcon: spell.icon,
          spellName: spell.name,
          heroName: hero.def.name,
          targetIcon: current.def.icon,
          targetFaction: factionEmoji(current.def.faction),
          targetTier: current.def.tier,
          targetName: current.def.name,
          dmg,
          killed: res.killed
        });
        mult *= 0.5;
        const candidates = state.stacks.filter(s => s.count > 0 && !hitIds.has(s.id));
        candidates.sort((a, b) => Hex.distance(current.col, current.row, a.col, a.row) - Hex.distance(current.col, current.row, b.col, b.row));
        current = candidates[0] || null;
      }
    } else if (spell.type === 'heal' || spell.type === 'resurrect') {
      const targets = spell.target === 'all_allies' ? getAliveStacks(state, hero.side) : [targetStack];
      const healAmt = Math.round((spell.basePower + sp * spell.spMult) * schoolBonus);
      targets.forEach(s => {
        delete s.buffs.curse;
        delete s.buffs.slow;
        delete s.buffs.blind;
        delete s.buffs.chill;
        if (spell.type === 'resurrect') {
          const totalBefore = s.count === 0 ? 0 : (s.count - 1) * s.def.hp + s.topHp;
          const maxTotal = s.initialCount * s.def.hp;
          const totalAfter = Math.min(maxTotal, totalBefore + healAmt);
          s.count = Math.max(1, Math.ceil(totalAfter / s.def.hp));
          const rem = totalAfter % s.def.hp;
          s.topHp = rem === 0 ? s.def.hp : rem;
          s.acted = false;
        } else {
          s.topHp = Math.min(s.def.hp, s.topHp + healAmt);
        }
      });
      state.animQueue.push({
        type: 'spell',
        icon: spell.icon,
        to: { col: targetCol, row: targetRow },
        school: spell.school,
        label: `+${healAmt} HP`,
        labelColor: '#4ade80'
      });
      pushHistory(state, {
        type: 'status',
        side: hero.side,
        targetId: targetStack ? targetStack.id : null,
        text: `${spell.icon} ${hero.def.name} → «${spell.name}»${targetStack ? ` по ${targetStack.def.name}` : ''} (+${healAmt} HP).`
      });
    } else if (spell.type === 'buff' || spell.type === 'debuff') {
      const targets = spell.target === 'all_allies'
        ? getAliveStacks(state, hero.side)
        : spell.target === 'all_enemies'
          ? getAliveStacks(state, 1 - hero.side)
          : [targetStack];
      targets.forEach(s => {
        s.buffs[spell.effect] = spell.duration || 3;
      });
      state.animQueue.push({
        type: 'spell',
        icon: spell.icon,
        to: { col: targetCol, row: targetRow },
        school: spell.school,
        label: spell.name,
        labelColor: spell.type === 'buff' ? '#a78bfa' : '#f43f5e'
      });
      pushHistory(state, {
        type: 'status',
        side: hero.side,
        targetId: targetStack ? targetStack.id : null,
        text: `${spell.icon} ${hero.def.name} накладає «${spell.name}»${targetStack ? ` на ${targetStack.def.name}` : spell.target === 'all_enemies' ? ' на всіх ворогів' : ' на всю армію'}.`
      });
    } else if (spell.type === 'summon') {
      const count = Math.max(1, Math.round(spell.basePower + sp * spell.spMult));
      const newId = Math.max(...state.stacks.map(s => s.id)) + 1;
      state.stacks.push({
        id: newId,
        side: hero.side,
        def: {
          id: 'earth_elemental',
          faction: 'neutral',
          tier: 5,
          name: 'Елементаль Землі',
          icon: '🗿',
          hp: 95,
          minDmg: 14,
          maxDmg: 22,
          attack: 14,
          defense: 16,
          speed: 4,
          magicResist: 40,
          isRanged: false,
          isFlying: false,
          ammo: 0,
          ability: 'Прикликаний елементаль, 40% опір магії'
        },
        col: targetCol,
        row: targetRow,
        count,
        initialCount: count,
        topHp: 95,
        ammo: 0,
        retaliatedThisRound: false,
        defending: false,
        moraleUsedThisRound: false,
        acted: true,
        waited: false,
        buffs: {}
      });
      state.animQueue.push({
        type: 'spell',
        icon: spell.icon,
        to: { col: targetCol, row: targetRow },
        school: spell.school,
        label: `+${count}× 🗿`,
        labelColor: '#fde047'
      });
      pushHistory(state, {
        type: 'status',
        side: hero.side,
        attackerId: newId,
        text: `${spell.icon} ${hero.def.name} прикликає ${count}× Елементалів Землі!`
      });
    }

    if (checkWinner(state)) return { ok: true };
    rebuildTurnQueue(state);
    return { ok: true };
  }

  return {
    FULL_RANGED_DIST,
    MAX_RANGED_DIST,
    createBattle,
    isValidTacticsHex,
    placeOrSwapTactics,
    finishTactics,
    getActiveStack,
    getAliveStacks,
    getStackAt,
    getDeadStackAt,
    getStackById,
    getEffectiveSpeed,
    getEffectiveAttack,
    getEffectiveDefense,
    canShoot,
    canShootTarget,
    willRetaliate,
    estimateAttack,
    getReachableForActive,
    moveStack,
    attackStack,
    waitTurn,
    defendTurn,
    castSpell,
    surrender
  };
})();
