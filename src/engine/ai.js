// Tactical AI Opponent (supports either side for Auto-Battle, and keeps archers at 3-4 hex range!)

window.AIEngine = (function () {
  const Hex = window.HexEngine;
  const Combat = window.CombatEngine;

  function takeTurn(state, forcedSide) {
    const active = Combat.getActiveStack(state);
    const side = forcedSide !== undefined ? forcedSide : 1;
    if (!active || active.side !== side || state.winner !== null) return;

    const enemySide = 1 - side;
    const hero = state.heroes[side];
    const enemies = Combat.getAliveStacks(state, enemySide);
    if (enemies.length === 0) return;

    // 1. Cast helpful spell if available
    if (!hero.castThisRound) {
      const affordable = hero.spells.filter(s => s.mana <= hero.mana);
      const dmgSpell = affordable.find(s => s.type === 'damage' || s.type === 'chain_damage');
      const buffSpell = affordable.find(s => s.type === 'buff' && s.target === 'all_allies');

      if (buffSpell && state.round === 1) {
        Combat.castSpell(state, buffSpell.id, active.col, active.row);
      } else if (dmgSpell) {
        const target = enemies.slice().sort((a, b) => b.def.tier - a.def.tier)[0];
        if (target) Combat.castSpell(state, dmgSpell.id, target.col, target.row);
      }
      if (state.winner !== null) return;
    }

    const curr = Combat.getActiveStack(state);
    if (!curr || curr.side !== side) return;

    const aliveEnemies = Combat.getAliveStacks(state, enemySide);
    if (aliveEnemies.length === 0) return;

    // 2. Ranged unit with ammo: shoot if any enemy is within 4 hexes!
    if (Combat.canShoot(state, curr)) {
      const inRange = aliveEnemies.filter(e => Combat.canShootTarget(state, curr, e));
      if (inRange.length > 0) {
        const target = inRange.slice().sort((a, b) => {
          const scoreA = a.def.tier * 10 + (a.def.isRanged ? 15 : 0);
          const scoreB = b.def.tier * 10 + (b.def.isRanged ? 15 : 0);
          return scoreB - scoreA;
        })[0];
        Combat.attackStack(state, curr, target, null);
        return;
      }

      // Otherwise, archer moves to stay at SAFE shooting range (3-4 hexes), NEVER rushing into melee!
      const reachable = Combat.getReachableForActive(state);
      let bestArcherHex = null;
      let bestArcherScore = -Infinity;

      reachable.forEach(cell => {
        let minEnemyDist = Infinity;
        aliveEnemies.forEach(e => {
          const d = Hex.distance(cell.col, cell.row, e.col, e.row);
          if (d < minEnemyDist) minEnemyDist = d;
        });
        // Strongly prefer distance 4 or 5 (100% shooting range, safe from melee!)
        let score = 0;
        if (minEnemyDist === 5) score = 100;
        else if (minEnemyDist === 4) score = 95;
        else if (minEnemyDist > 5) score = 80 - (minEnemyDist - 5) * 15;
        else score = -50 * (4 - minEnemyDist); // avoid melee!

        if (score > bestArcherScore) {
          bestArcherScore = score;
          bestArcherHex = cell;
        }
      });

      if (bestArcherHex) {
        Combat.moveStack(state, curr, bestArcherHex.col, bestArcherHex.row);
      } else {
        Combat.defendTurn(state);
      }
      return;
    }

    // 3. Adjacent melee attack
    const neighbors = Hex.getNeighbors(curr.col, curr.row);
    const adjEnemies = neighbors
      .map(n => Combat.getStackAt(state, n.col, n.row))
      .filter(s => s && s.side === enemySide);

    if (adjEnemies.length > 0) {
      adjEnemies.sort((a, b) => b.def.tier - a.def.tier);
      Combat.attackStack(state, curr, adjEnemies[0], null);
      return;
    }

    // 4. Move and melee attack
    const reachable = Combat.getReachableForActive(state);
    let bestAttack = null;
    let bestScore = -1;

    aliveEnemies.forEach(enemy => {
      const eNeighbors = Hex.getNeighbors(enemy.col, enemy.row);
      eNeighbors.forEach(n => {
        const k = Hex.key(n.col, n.row);
        if (reachable.has(k)) {
          const score = enemy.def.tier * 10 + (enemy.def.isRanged ? 12 : 0) - reachable.get(k).dist;
          if (score > bestScore) {
            bestScore = score;
            bestAttack = { enemy, moveHex: n };
          }
        }
      });
    });

    if (bestAttack) {
      Combat.attackStack(state, curr, bestAttack.enemy, bestAttack.moveHex);
      return;
    }

    // 5. Move closer to nearest enemy
    let bestMove = null;
    let bestDist = Infinity;
    const primaryTarget = aliveEnemies.slice().sort((a, b) => {
      return Hex.distance(curr.col, curr.row, a.col, a.row) - Hex.distance(curr.col, curr.row, b.col, b.row);
    })[0];

    reachable.forEach(cell => {
      const d = Hex.distance(cell.col, cell.row, primaryTarget.col, primaryTarget.row);
      if (d < bestDist) {
        bestDist = d;
        bestMove = cell;
      }
    });

    if (bestMove) {
      Combat.moveStack(state, curr, bestMove.col, bestMove.row);
    } else {
      Combat.defendTurn(state);
    }
  }

  return { takeTurn };
})();
