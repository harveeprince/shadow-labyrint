// Main Application Controller — Hero Pick (with Reroll & Starting Spell) -> Luck Test Mini-Map -> Animated Hex Battle

(function () {
  const DATA = window.GAME_DATA;
  const Hex = window.HexEngine;
  const Draft = window.DraftEngine;
  const Combat = window.CombatEngine;
  const AI = window.AIEngine;
  const Renderer = window.ArenaRenderer;
  const SFX = window.SoundFX;
  const Art = window.GameArt;

  // Render crisp SVG faction crests on Start screen
  if (Art) {
    document.querySelectorAll('#start-factions [data-faction]').forEach(el => {
      const fId = el.getAttribute('data-faction');
      const slot = el.querySelector('.crest-slot');
      if (fId && slot) slot.innerHTML = Art.getFactionCrestSVG(fId);
    });
  }

  const screens = {
    start: document.getElementById('screen-start'),
    heropick: document.getElementById('screen-heropick'),
    draft: document.getElementById('screen-draft'),
    pass: document.getElementById('screen-pass'),
    battle: document.getElementById('screen-battle')
  };

  let gameMode = 'ai';
  let currentPlayerIdx = 0;
  let heroOffer = [];
  let selectedHeroId = null;
  let rerollsLeft = 1;
  let draftState = null;

  let buildP1 = null;
  let buildP2 = null;
  let battleState = null;
  let battleUI = { hoverHex: null, pendingSpell: null };
  let autoBattleP1 = false;
  let aiTimer = null;

  // A1: Speed presets (300 / 500 / 800 ms)
  const SPEED_MODES = [
    { icon: '⏩', text: 'Швидко', pause: 300 },
    { icon: '⏱️', text: 'Норма', pause: 500 },
    { icon: '🐢', text: 'Повільно', pause: 800 }
  ];
  let speedIdx = 1;
  window.ANIM_PAUSE = SPEED_MODES[speedIdx].pause;

  const FACTION_META = {
    humans: { emoji: '☀️', name: 'Люди', cls: 'humans' },
    tieflings: { emoji: '🔥', name: 'Тіфлінги', cls: 'tieflings' },
    elves: { emoji: '🌿', name: 'Ельфи', cls: 'elves' },
    dwarves: { emoji: '⛏️', name: 'Гноми', cls: 'dwarves' }
  };

  function factionLabel(fId) {
    const m = FACTION_META[fId];
    return m ? `${m.emoji} ${m.name}` : '🗿 Нейтрал';
  }

  function factionClassByEmoji(em) {
    if (em === '☀️') return 'humans';
    if (em === '🔥') return 'tieflings';
    if (em === '🌿') return 'elves';
    if (em === '⛏️') return 'dwarves';
    return 'humans';
  }

  const BUFF_META = {
    haste: { icon: '💨', name: 'Прискорення (+2 SPD)' },
    slow: { icon: '🐌', name: 'Сповільнення (-2 SPD)' },
    chill: { icon: '❄️', name: 'Мороз (-2 SPD)' },
    blind: { icon: '🙈', name: 'Осліплення (пропуск ходу)' },
    stone_skin: { icon: '🪨', name: 'Кам\'яна Шкіра (+5 DEF)' },
    bloodlust: { icon: '🩸', name: 'Жага Крові (+5 ATK)' },
    curse: { icon: '☠️', name: 'Прокляття (мін. урон)' },
    prayer: { icon: '🙏', name: 'Молитва (+3 ATK/DEF, +2 SPD)' },
    fortune: { icon: '🍀', name: 'Вдалий Удар (+35% Удачі)' },
    fire_shield: { icon: '🔥', name: 'Вогняний Щит (25% відбиття)' },
    weakness: { icon: '💧', name: 'Слабкість (-5 ATK)' },
    slayer: { icon: '🗡️', name: 'Вбивця Велетнів (+6 ATK)' },
    precision: { icon: '🎯', name: 'Влучність (+30% стрільба, +3 ATK)' },
    shield: { icon: '🛡️', name: 'Кам\'яний Щит (-25% урону)' }
  };

  function showScreen(name) {
    if (name !== 'battle') {
      Renderer.stopLoop();
      if (aiTimer) clearTimeout(aiTimer);
      autoBattleP1 = false;
    }
    Object.keys(screens).forEach(k => screens[k].classList.toggle('active', k === name));
    if (name === 'battle') {
      setTimeout(() => {
        Renderer.resize();
        // П6: Always render fresh history before refreshBattleUI
        if (battleState) renderBattleHistory();
        refreshBattleUI();
      }, 30);
    }
  }

  // ==================== HERO PICK (C1 & C3) ====================
  function startHeroPick(playerIdx) {
    document.getElementById('modal-victory').classList.add('hidden');
    document.getElementById('modal-spells').classList.add('hidden');
    document.getElementById('modal-unit').classList.add('hidden');

    currentPlayerIdx = playerIdx;
    rerollsLeft = 1;
    rollHeroOffer();
    showScreen('heropick');
  }

  function rollHeroOffer() {
    const offer = Draft.createDraftOffer(DATA);
    heroOffer = offer.heroOptions;
    selectedHeroId = heroOffer[0].id;

    const badge = document.getElementById('hp-player-badge');
    badge.textContent = currentPlayerIdx === 0 ? 'Гравець 1' : 'Гравець 2';
    badge.className = 'player-tag ' + (currentPlayerIdx === 0 ? 'p1' : 'p2');

    const rerollBtn = document.getElementById('btn-hp-reroll');
    rerollBtn.textContent = `🎲 Переролити (${rerollsLeft})`;
    rerollBtn.disabled = rerollsLeft <= 0;

    renderHeroPickCards();
  }

  function renderHeroPickCards() {
    const grid = document.getElementById('hp-cards');
    grid.innerHTML = '';
    heroOffer.forEach(h => {
      const sigSpell = DATA.spells.find(s => s.id === h.signatureSpell);
      const card = document.createElement('div');
      card.className = 'pick-card' + (selectedHeroId === h.id ? ' selected' : '');
      card.innerHTML = `
        <div class="card-top">
          ${Art ? Art.getHeroPortraitHTML(h, 'hero-portrait-img') : `<span class="icon">${h.icon}</span>`}
          <div>
            <h3>${h.name}</h3>
            <div class="sub">${h.title} • ${factionLabel(h.faction)}</div>
          </div>
        </div>
        <div class="stat-row">
          <span class="stat-chip">⚔️ ATK ${h.stats.attack}</span>
          <span class="stat-chip">🛡️ DEF ${h.stats.defense}</span>
          <span class="stat-chip">🔮 SP ${h.stats.spellPower}</span>
          <span class="stat-chip">📘 KN ${h.stats.knowledge}</span>
        </div>
        <div class="desc" style="color:#c4b5fd;font-weight:700;">
          🔮 Стартове: ${sigSpell ? `${sigSpell.icon} ${sigSpell.name}` : '—'}
        </div>
        <div class="desc">${h.passiveDesc}</div>
      `;
      card.onclick = () => {
        selectedHeroId = h.id;
        renderHeroPickCards();
      };
      grid.appendChild(card);
    });
  }

  // ==================== SPLIT-SCREEN DRAFT (T1..T7 -> SPELLS -> ARTIFACTS) ====================
  // Steps 0..6 = Tier 1..Tier 7 (1-click instant pick), Step 7 = Spells (pick 3), Step 8 = Artifacts (pick 1 set of 3)
  const STEP_LABELS = ['T1', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7', '🔮 Магія', '🧰 Арти'];

  function startSplitDraft() {
    const offer = Draft.createDraftOffer(DATA);
    draftState = {
      step: 0,
      offer,
      heroId: selectedHeroId,
      army: [], // filled T1..T7
      spellTierPicks: [null, null, null, null, null], // 1 pick per Mage Guild level 1..5
      artifactSetId: null
    };
    showScreen('draft');
    renderSplitDraft();
  }

  function renderSplitDraft() {
    const { step, offer, army, spellTierPicks, artifactSetId } = draftState;
    const badge = document.getElementById('draft-player-badge');
    badge.textContent = currentPlayerIdx === 0 ? 'Гравець 1' : 'Гравець 2';
    badge.className = 'player-tag ' + (currentPlayerIdx === 0 ? 'p1' : 'p2');

    // Progress pills
    document.getElementById('draft-progress').innerHTML = STEP_LABELS.map((lbl, idx) =>
      `<div class="dp-dot ${idx === step ? 'active' : idx < step ? 'done' : ''}">${lbl}</div>`
    ).join('');

    // Picked army strip at bottom
    const strip = document.getElementById('draft-picked-strip');
    const heroDef = DATA.heroes.find(h => h.id === draftState.heroId);
    const slotHtml = [`<span class="picked-slot filled">${heroDef.icon} ${heroDef.name.split(' ')[0]}</span>`];
    for (let t = 1; t <= 7; t++) {
      const picked = army[t - 1];
      if (picked) {
        const u = DATA.units.find(x => x.id === picked.unitId);
        slotHtml.push(`<span class="picked-slot filled">${u.icon} T${t} ×${picked.count}</span>`);
      } else {
        slotHtml.push(`<span class="picked-slot">T${t} —</span>`);
      }
    }
    strip.innerHTML = slotHtml.join('');

    const body = document.getElementById('draft-body');
    const footer = document.getElementById('draft-footer');
    const title = document.getElementById('draft-title');
    body.innerHTML = '';

    // STEPS 0..6: SPLIT-SCREEN MONSTER PICK (2 big cards side-by-side)
    if (step < 7) {
      footer.classList.add('hidden');
      const tierObj = offer.armyTiers[step];
      title.textContent = `Пік Монстра — Tier ${tierObj.tier} (обери 1 з 2)`;

      const split = document.createElement('div');
      split.className = 'split-pick';

      tierObj.options.forEach(opt => {
        const u = opt.unit;
        const fLabel = factionLabel(u.faction);
        const card = document.createElement('button');
        card.className = `monster-card ${u.faction}`;
        card.innerHTML = `
          <div class="monster-art">
            <span class="monster-tier-tag">TIER ${u.tier} • ${fLabel}</span>
            <span class="monster-count-badge">×${opt.count}</span>
            <img class="monster-sprite-img" src="assets/units/${u.id}.png" alt="${u.name}" onerror="this.style.display='none';this.nextElementSibling.style.display='block';" />
            <div class="monster-big-icon" style="display:none;">${u.icon}</div>
          </div>
          <div class="monster-details">
            <div>
              <div class="monster-name">${u.name}</div>
              <div class="monster-faction-sub">${u.isRanged ? '🏹 Стрілець (4 гекси)' : '⚔️ Ближній бій'}${u.isFlying ? ' • 🪽 Політ' : ''}</div>
            </div>
            <div class="monster-stats-grid">
              <div class="m-stat"><small>HP</small>❤️ ${u.hp}</div>
              <div class="m-stat"><small>УРОН</small>⚔️ ${u.minDmg}–${u.maxDmg}</div>
              <div class="m-stat"><small>ШВИДКІСТЬ</small>⚡ ${u.speed}</div>
              <div class="m-stat"><small>АТАКА</small>${u.attack}</div>
              <div class="m-stat"><small>ЗАХИСТ</small>${u.defense}</div>
              <div class="m-stat"><small>ОПІР МАГІЇ</small>✨ ${u.magicResist}%</div>
            </div>
            <div class="monster-ability">${u.ability}</div>
            <div class="monster-pick-cta">ПІКНУТИ ×${opt.count}</div>
          </div>
        `;
        card.onclick = () => {
          if (SFX) SFX.playMove();
          draftState.army[step] = { unitId: u.id, count: opt.count };
          draftState.step++;
          renderSplitDraft();
        };
        split.appendChild(card);
      });

      body.appendChild(split);
      return;
    }

    // STEP 7: 5-LEVEL MAGE GUILD SPELL PICK (1 of 3 per level 1..5 -> 5 spells + signature!)
    if (step === 7) {
      footer.classList.remove('hidden');
      title.textContent = 'Гільдія Магів (1–5 рівні) — Обери по 1 закляттю на рівень';
      const sig = DATA.spells.find(s => s.id === heroDef.signatureSpell);
      const pickedCount = spellTierPicks.filter(Boolean).length;
      document.getElementById('draft-hint').textContent =
        `Обрано ${pickedCount}/5 (+ фірмове: ${sig ? sig.icon + ' ' + sig.name : '—'})`;

      const nextBtn = document.getElementById('btn-draft-next');
      nextBtn.textContent = 'Далі: Артефакти →';
      nextBtn.disabled = pickedCount < 5;

      offer.spellTiers.forEach((tierObj, tIdx) => {
        const group = document.createElement('div');
        group.className = 'spell-tier-group';
        group.innerHTML = `<div class="spell-tier-head">${tierObj.label} — обери 1 з ${tierObj.options.length}</div>`;
        const pair = document.createElement('div');
        pair.className = 'spell-tier-pair';

        tierObj.options.forEach(sp => {
          const isSel = spellTierPicks[tIdx] === sp.id;
          const card = document.createElement('div');
          card.className = 'pick-card' + (isSel ? ' selected' : '');
          card.innerHTML = `
            <div class="card-top">
              ${Art ? `<span class="spell-svg-icon">${Art.getSpellIconSVG(sp)}</span>` : `<span class="icon">${sp.icon}</span>`}
              <div>
                <h3>${sp.name}</h3>
                <div class="sub">Рівень ${sp.level} • 💧 ${sp.mana} мани</div>
              </div>
            </div>
            <div class="desc">${sp.desc}</div>
          `;
          card.onclick = () => {
            draftState.spellTierPicks[tIdx] = sp.id;
            renderSplitDraft();
          };
          pair.appendChild(card);
        });
        group.appendChild(pair);
        body.appendChild(group);
      });
      return;
    }

    // STEP 8: ARTIFACTS (Pick 1 of 3 sets of 3 items -> Battle!)
    if (step === 8) {
      footer.classList.remove('hidden');
      title.textContent = 'Артефакти — Обери 1 сет (3 предмети)';
      document.getElementById('draft-hint').textContent = 'Клікни на сет артефактів і тисни «У Бій!»';

      const nextBtn = document.getElementById('btn-draft-next');
      nextBtn.textContent = '⚔️ У Бій!';
      nextBtn.disabled = !artifactSetId;

      const grid = document.createElement('div');
      grid.className = 'card-grid';
      offer.artifactSetOptions.forEach(set => {
        const card = document.createElement('div');
        card.className = 'pick-card' + (artifactSetId === set.id ? ' selected' : '');
        card.innerHTML = `
          <div class="card-top">
            <span class="icon">${set.icon}</span>
            <div><h3>${set.name}</h3></div>
          </div>
          <div class="desc">${set.items.map(i => '• ' + i).join('<br>')}</div>
        `;
        card.onclick = () => {
          draftState.artifactSetId = set.id;
          renderSplitDraft();
        };
        grid.appendChild(card);
      });
      body.appendChild(grid);
    }
  }

  function finalizeSplitDraft() {
    const heroDef = DATA.heroes.find(h => h.id === draftState.heroId);
    const pickedSpells = draftState.spellTierPicks.filter(Boolean);
    const allSpells = Array.from(new Set([heroDef.signatureSpell, ...pickedSpells]));
    const randomTalents = draftState.offer.talentOptions.slice(0, 2).map(t => t.id);

    // Ensure exactly 7 unique tiers (T1-T7) with no duplicate tiers
    const dedupArmy = [];
    for (let t = 0; t < 7; t++) {
      const picked = draftState.army[t];
      if (picked && picked.unitId) {
        dedupArmy.push(picked);
      } else {
        const fallback = draftState.offer.armyTiers[t].options[0];
        dedupArmy.push({ unitId: fallback.unit.id, count: fallback.count });
      }
    }

    const build = {
      heroId: draftState.heroId,
      army: dedupArmy,
      spellIds: allSpells,
      artifactSetId: draftState.artifactSetId || draftState.offer.artifactSetOptions[0].id,
      talentIds: randomTalents
    };

    if (currentPlayerIdx === 0) {
      buildP1 = build;
      if (gameMode === 'hotseat') {
        showScreen('pass');
      } else {
        buildP2 = Draft.autoCompleteBuild(DATA, Draft.createDraftOffer(DATA));
        launchBattle();
      }
    } else {
      buildP2 = build;
      launchBattle();
    }
  }

  // ==================== BATTLE FLOW ====================
  function launchBattle() {
    if (aiTimer) clearTimeout(aiTimer);
    autoBattleP1 = false;
    updateAutoBtn();
    battleUI = { hoverHex: null, hoverPx: null, pendingSpell: null, tacticsSelectedId: null };
    battleState = Combat.createBattle(DATA, buildP1, buildP2, gameMode);
    document.getElementById('modal-victory').classList.add('hidden');
    document.getElementById('modal-spells').classList.add('hidden');
    document.getElementById('modal-unit').classList.add('hidden');
    showScreen('battle');
    refreshBattleUI();
  }

  function updateAutoBtn() {
    const btn = document.getElementById('btn-autobattle');
    if (!btn) return;
    btn.classList.toggle('btn-auto-on', autoBattleP1);
    btn.textContent = '🤖';
    btn.title = autoBattleP1 ? 'Авто-бій: УВІМКНЕНО' : 'Авто-бій: ВИМКНЕНО';
  }

  function isAIControlledTurn(active) {
    if (!active) return false;
    if (battleState.mode === 'ai' && active.side === 1) return true;
    if (autoBattleP1 && active.side === 0) return true;
    return false;
  }

  function scheduleAIIfNeeded() {
    if (!battleState || battleState.winner !== null) return;
    const active = Combat.getActiveStack(battleState);
    if (isAIControlledTurn(active)) {
      if (aiTimer) clearTimeout(aiTimer);
      aiTimer = setTimeout(() => {
        if (!battleState || battleState.winner !== null) return;
        const curr = Combat.getActiveStack(battleState);
        if (!isAIControlledTurn(curr)) return;
        AI.takeTurn(battleState, curr.side);
        refreshBattleUI(() => {
          scheduleAIIfNeeded();
        });
      }, 280);
    }
  }

  // ==================== UNIT INSPECTOR ====================
  function openUnitInspector(stack) {
    if (!stack || !battleState) return;
    const spd = Combat.getEffectiveSpeed(battleState, stack);
    const atk = Combat.getEffectiveAttack(battleState, stack, true);
    const def = Combat.getEffectiveDefense(battleState, stack);
    const sideLabel = stack.side === 0 ? '☀️ Гравець 1' : (battleState.mode === 'ai' ? '🔥 ШІ' : '🔥 Гравець 2');
    const factionName = (FACTION_META[stack.def.faction] || { name: 'Нейтрал' }).name;

    const passives = [];
    if (stack.def.isFlying) passives.push('🪽 Політ');
    if (stack.def.isRanged) passives.push(`🏹 Стрільба (до ${Combat.MAX_RANGED_DIST} гексів, ${stack.ammo} стріл)`);
    if (stack.def.isRanged && !stack.def.noMeleePenalty) passives.push('⚠️ Штраф 50% у ближньому бою');
    if (stack.def.noMeleePenalty) passives.push('⚡ Без штрафу впритул');
    if (stack.def.noRetaliation) passives.push('💨 Без удару у відповідь');
    if (stack.def.chillOnHit) passives.push('❄️ Морозний дотик (-2 SPD)');
    if (stack.def.id === 'fire_elemental') passives.push('🔥 Вогняний щит (15% відбиття)');
    if (stack.def.id === 'human_militia') passives.push('🛡️ Щитовий стрій (-15% від 1-го удару)');
    if (stack.def.magicResist > 0) passives.push(`✨ Опір магії ${stack.def.magicResist}%`);

    const buffKeys = Object.keys(stack.buffs);
    const buffHtml = buffKeys.length > 0
      ? buffKeys.map(k => {
          const meta = BUFF_META[k] || { icon: '✨', name: k };
          return `<span class="b-pill">${meta.icon} ${meta.name} (${stack.buffs[k]} р.)</span>`;
        }).join('')
      : '<span style="color:#94a3b8;font-size:12px;">Немає активних ефектів</span>';

    const totalMin = stack.count * stack.def.minDmg;
    const totalMax = stack.count * stack.def.maxDmg;

    document.getElementById('unit-modal-title').textContent = `${stack.def.icon} ${stack.def.name}`;
    document.getElementById('unit-modal-body').innerHTML = `
      <div class="unit-hero-banner">
        <img class="unit-inspector-sprite" src="assets/units/${stack.def.id}.png" alt="${stack.def.name}" onerror="this.style.display='none';this.nextElementSibling.style.display='inline';" />
        <span class="big-ico" style="display:none;">${stack.def.icon}</span>
        <div>
          <strong>${stack.def.name} • Tier ${stack.def.tier}</strong>
          <div style="font-size:12px;color:#94a3b8;margin-top:2px;">${sideLabel} • Фракція: ${factionName}</div>
          <div style="font-size:13px;color:#fde047;margin-top:4px;font-weight:800;">
            Юнітів у стеку: ${stack.count} / ${stack.initialCount} ${stack.count === 0 ? '(Труп ☠️ — можна воскресити)' : ''}
          </div>
        </div>
      </div>
      <div class="unit-stats-grid">
        <div class="unit-stat-box"><span>Атака / Захист</span><strong>⚔️ ${atk} / 🛡️ ${def}</strong></div>
        <div class="unit-stat-box"><span>HP (поточний / макс)</span><strong>❤️ ${stack.topHp} / ${stack.def.hp}</strong></div>
        <div class="unit-stat-box"><span>Ініціатива (Швидкість)</span><strong>⚡ ${spd}</strong></div>
        <div class="unit-stat-box"><span>Урон (1 шт / весь стек)</span><strong>💥 ${stack.def.minDmg}–${stack.def.maxDmg} (${totalMin}–${totalMax})</strong></div>
      </div>
      <div class="unit-stat-box">
        <span>Пасивки та властивості</span>
        <div class="passive-pills">${passives.map(p => `<span class="p-pill">${p}</span>`).join('')}</div>
        <div style="font-size:11px;color:#94a3b8;margin-top:6px;">${stack.def.ability || ''}</div>
      </div>
      <div class="unit-stat-box">
        <span>Активні ефекти</span>
        <div class="buff-pills">${buffHtml}</div>
      </div>
    `;
    document.getElementById('modal-unit').classList.remove('hidden');
  }

  // ==================== STRUCTURED CLICKABLE HISTORY ====================
  function formatHistoryRowHTML(entry) {
    if (entry.type === 'melee' || entry.type === 'ranged' || entry.type === 'retaliate') {
      const actIcon = entry.type === 'ranged' ? '🏹' : entry.type === 'retaliate' ? '↩️' : '⚔️';
      const fClassA = factionClassByEmoji(entry.attackerFaction);
      const fClassT = factionClassByEmoji(entry.targetFaction);
      return `
        <span>${actIcon}</span>
        <span class="u-badge ${fClassA}">${entry.attackerFaction}T${entry.attackerTier}</span>
        <strong>${entry.attackerIcon} ${entry.attackerName}</strong>
        <span>→</span>
        <span class="u-badge ${fClassT}">${entry.targetFaction}T${entry.targetTier}</span>
        <strong>${entry.targetIcon} ${entry.targetName}</strong>
        <span>— <span class="hist-dmg">${entry.dmg} dmg</span>${entry.killed > 0 ? ` (☠️${entry.killed})` : ''}${entry.lucky ? ' <span class="hist-crit">🍀 крит!</span>' : ''}</span>
      `;
    }
    if (entry.type === 'spell') {
      const fClassT = factionClassByEmoji(entry.targetFaction);
      return `
        <span>${entry.spellIcon}</span>
        <strong>${entry.spellName}</strong>
        <span>→</span>
        <span class="u-badge ${fClassT}">${entry.targetFaction}T${entry.targetTier}</span>
        <strong>${entry.targetIcon} ${entry.targetName}</strong>
        <span>— <span class="hist-dmg">${entry.dmg} dmg</span>${entry.killed > 0 ? ` (☠️${entry.killed})` : ''}</span>
      `;
    }
    if (entry.type === 'move') {
      const fClassA = factionClassByEmoji(entry.attackerFaction);
      return `
        <span>👣</span>
        <span class="u-badge ${fClassA}">${entry.attackerFaction}T${entry.attackerTier}</span>
        <strong>${entry.attackerIcon} ${entry.attackerName}</strong>
        <span>${entry.text}</span>
      `;
    }
    return `<span>${entry.text || ''}</span>`;
  }

  function renderBattleHistory() {
    if (!battleState) return;
    const hist = battleState.history;
    const logEl = document.getElementById('combat-log');
    logEl.innerHTML = '';

    const roundsMap = new Map();
    hist.forEach(entry => {
      if (entry.type === 'system' && entry.text.startsWith('— Початок')) return;
      if (!roundsMap.has(entry.round)) roundsMap.set(entry.round, []);
      roundsMap.get(entry.round).push(entry);
    });

    const roundNums = Array.from(roundsMap.keys()).sort((a, b) => b - a);
    roundNums.forEach(rNum => {
      const head = document.createElement('div');
      head.className = 'hist-round-head';
      head.textContent = `Раунд ${rNum}`;
      logEl.appendChild(head);

      const entries = roundsMap.get(rNum).slice().reverse();
      entries.forEach(entry => {
        const row = document.createElement('div');
        row.className = 'hist-row';
        row.innerHTML = formatHistoryRowHTML(entry);
        if (entry.attackerId || entry.targetId) {
          row.onclick = () => {
            const st = Combat.getStackById(battleState, entry.attackerId || entry.targetId);
            if (st) openUnitInspector(st);
          };
        }
        logEl.appendChild(row);
      });
    });
  }

  function refreshBattleUI(onAnimDone) {
    if (!battleState) return;
    const [h1, h2] = battleState.heroes;
    const active = Combat.getActiveStack(battleState);

    const hud1 = document.getElementById('hud-p1');
    const hud2 = document.getElementById('hud-p2');
    hud1.classList.toggle('active-side', active && active.side === 0);
    hud2.classList.toggle('active-side', active && active.side === 1);

    // A5: Cast indicator (✅ / ❌) in HUD!
    hud1.innerHTML = `
      ${Art ? Art.getHeroPortraitHTML(h1.def, 'hud-hero-img') : `<span class="h-icon">${h1.def.icon}</span>`}
      <div>
        <div class="h-name">${h1.def.name}</div>
        <div class="h-stats">⚔️${h1.stats.attack} 🛡️${h1.stats.defense} 🔮${h1.stats.spellPower}</div>
        <div class="h-mana">💧 ${h1.mana}/${h1.maxMana} • Каст: ${h1.castThisRound ? '❌' : '✅'}</div>
      </div>
    `;
    hud2.innerHTML = `
      ${Art ? Art.getHeroPortraitHTML(h2.def, 'hud-hero-img') : `<span class="h-icon">${h2.def.icon}</span>`}
      <div>
        <div class="h-name">${h2.def.name}</div>
        <div class="h-stats">⚔️${h2.stats.attack} 🛡️${h2.stats.defense} 🔮${h2.stats.spellPower}</div>
        <div class="h-mana">💧 ${h2.mana}/${h2.maxMana} • Каст: ${h2.castThisRound ? '❌' : '✅'}</div>
      </div>
    `;

    const isTactics = battleState.phase === 'tactics';
    document.getElementById('battle-round').textContent = isTactics ? 'Фаза тактики' : `Раунд ${battleState.round}`;
    const turnOwner = document.getElementById('battle-turn-owner');
    if (isTactics) {
      turnOwner.textContent = battleState.tacticsSide === 0 ? '🧭 Розстановка Г1' : '🧭 Розстановка Г2';
    } else if (battleState.winner !== null) {
      turnOwner.textContent = 'Бій завершено';
    } else if (active) {
      turnOwner.textContent = active.side === 0
        ? (autoBattleP1 ? '🤖 Авто-хід Г1...' : '🟡 Хід Гравця 1')
        : (battleState.mode === 'ai' ? '🔴 Хід ШІ...' : '🔴 Хід Гравця 2');
    }

    // Tactics banner visibility
    const tBanner = document.getElementById('tactics-banner');
    if (isTactics) {
      tBanner.classList.remove('hidden');
      const pLabel = battleState.tacticsSide === 0 ? 'Гравець 1' : 'Гравець 2';
      document.getElementById('tactics-banner-text').textContent =
        `🧭 ${pLabel}: клікни стек і перестав у підсвічені колонки`;
      document.getElementById('btn-finish-tactics').textContent =
        (battleState.mode === 'hotseat' && battleState.tacticsSide === 0) ? '✅ Готово → Гравець 2' : '⚔️ Почати бій!';
    } else {
      tBanner.classList.add('hidden');
    }

    renderBattleHistory();
    updateUnitInfoBar();

    const isHumanTurn = !isTactics && active && !isAIControlledTurn(active) && battleState.winner === null;
    const hero = active ? battleState.heroes[active.side] : null;
    const canCastAny = isHumanTurn && hero && !hero.castThisRound && hero.spells.some(s => s.mana <= hero.mana);
    const spellBtn = document.getElementById('btn-spellbook');
    spellBtn.disabled = !canCastAny;
    spellBtn.classList.toggle('is-used', !canCastAny);
    document.getElementById('btn-wait').disabled = !isHumanTurn || (active && active.waited);
    document.getElementById('btn-defend').disabled = !isHumanTurn;
    const isLogOpen = document.getElementById('combat-log').classList.contains('open');
    document.getElementById('btn-log-toggle').classList.toggle('btn-auto-on', isLogOpen);

    const banner = document.getElementById('spell-banner');
    if (battleUI.pendingSpell) {
      banner.classList.remove('hidden');
      document.getElementById('spell-banner-text').textContent =
        `${battleUI.pendingSpell.icon} ${battleUI.pendingSpell.name}: оберіть ціль на полі`;
    } else {
      banner.classList.add('hidden');
    }

    Renderer.render(battleState, battleUI, () => {
      if (onAnimDone) onAnimDone();
      checkVictoryModal();
    });
  }

  function updateUnitInfoBar() {
    if (!battleState) return;
    const info = document.getElementById('active-unit-info');
    const isTactics = battleState.phase === 'tactics';
    const active = isTactics ? null : Combat.getActiveStack(battleState);
    let target = active || (isTactics && battleUI.tacticsSelectedId ? Combat.getStackById(battleState, battleUI.tacticsSelectedId) : null);
    let prefix = isTactics ? '🧭 ОБРАНО: ' : 'ХІД: ';
    let dmgPreview = '';

    if (battleUI.hoverHex) {
      const hovered = Combat.getStackAt(battleState, battleUI.hoverHex.col, battleUI.hoverHex.row)
        || Combat.getDeadStackAt(battleState, battleUI.hoverHex.col, battleUI.hoverHex.row);
      if (hovered) {
        target = hovered;
        prefix = hovered.count === 0 ? '☠️ ТРУП: ' : (hovered.side === 0 ? '☀️ СОЮЗНИК: ' : '🔥 ВОРОГ: ');
        if (active && hovered.count > 0 && hovered.side !== active.side) {
          const isR = Combat.canShootTarget(battleState, active, hovered);
          const est = Combat.estimateAttack(battleState, active, hovered, isR);
          const kStr = est.minKills === est.maxKills ? `${est.minKills}` : `${est.minKills}–${est.maxKills}`;
          const retStr = est.retaliates
            ? '<span style="color:#fb923c;font-weight:800;">↩️ Відповідь!</span>'
            : '<span style="color:#4ade80;font-weight:800;">✅ Без відповіді</span>';
          dmgPreview = `<span style="color:#fca5a5;font-weight:800;">${isR ? (est.isHalfRange ? '🏹½' : '🏹') : '⚔️'} ${est.minDmg}–${est.maxDmg} dmg (вб'є ${kStr})</span> • ${retStr}`;
        }
      }
    }

    if (target) {
      const spd = Combat.getEffectiveSpeed(battleState, target);
      const atk = Combat.getEffectiveAttack(battleState, target, true);
      const def = Combat.getEffectiveDefense(battleState, target);
      const buffKeys = Object.keys(target.buffs);
      const buffStr = buffKeys.length > 0
        ? buffKeys.map(k => {
            const m = BUFF_META[k] || { icon: '✨', name: k };
            return `${m.icon}${target.buffs[k]}`;
          }).join(' ')
        : '';
      const ammoPart = target.def.isRanged ? `<span class="au-stat">🏹 ${target.ammo}</span>` : '';
      const buffPart = buffStr ? `<span class="au-stat">${buffStr}</span>` : '';

      info.innerHTML = `
        <div class="au-main">
          <span class="au-title">${prefix}${target.def.icon} T${target.def.tier} ${target.def.name} ×${target.count}</span>
          <span class="au-stat">❤️ ${target.topHp}/${target.def.hp}</span>
          <span class="au-stat">⚔️ ${atk}</span>
          <span class="au-stat">🛡️ ${def}</span>
          <span class="au-stat">⚡ ${spd}</span>
          ${ammoPart}
          ${buffPart}
        </div>
        <div class="au-sub">${dmgPreview || target.def.ability || ''}</div>
      `;
    } else if (isTactics) {
      info.innerHTML = `
        <div class="au-main"><span class="au-title">🧭 Фаза тактики — розстановка військ</span></div>
        <div class="au-sub">Клікни по своєму стеку, а потім по клітинці в підсвічених колонках (або по іншому стеку, щоб поміняти місцями)</div>
      `;
    } else {
      info.innerHTML = '';
    }
  }

  // A2: Victory Modal with Full Battle Statistics
  function checkVictoryModal() {
    if (!battleState || battleState.winner === null) return;
    const modal = document.getElementById('modal-victory');
    if (!modal.classList.contains('hidden')) return;

    if (SFX) SFX.playVictory();
    const [h1, h2] = battleState.heroes;
    const vTitle = document.getElementById('victory-title');
    const vSub = document.getElementById('victory-sub');

    if (battleState.winner === 0) {
      vTitle.textContent = 'Перемога Гравця 1!';
      vSub.textContent = `${h1.def.name} підкорив Арену!`;
    } else if (battleState.winner === 1) {
      vTitle.textContent = battleState.mode === 'ai' ? 'Перемога ШІ!' : 'Перемога Гравця 2!';
      vSub.textContent = `${h2.def.name} переміг!`;
    } else {
      vTitle.textContent = 'Нічия!';
      vSub.textContent = 'Обидві армії знищили одна одну.';
    }

    const st = battleState.stats;
    document.getElementById('victory-stats').innerHTML = `
      <div class="v-stat"><span>Раундів</span><strong>${battleState.round}</strong></div>
      <div class="v-stat"><span>Заклять (Г1 / Г2)</span><strong>${st.spellsCast[0]} / ${st.spellsCast[1]}</strong></div>
      <div class="v-stat"><span>Нанесено урону (Г1)</span><strong>${st.totalDamage[0]}</strong></div>
      <div class="v-stat"><span>Нанесено урону (Г2)</span><strong>${st.totalDamage[1]}</strong></div>
      <div class="v-stat"><span>Найбільший удар (Г1)</span><strong>${st.biggestHit[0]}</strong></div>
      <div class="v-stat"><span>Втрачено юнітів (Г1 / Г2)</span><strong>${st.unitsLost[0]} / ${st.unitsLost[1]}</strong></div>
    `;
    modal.classList.remove('hidden');
  }

  // ==================== CANVAS INPUT ====================
  const canvas = document.getElementById('hex-canvas');
  Renderer.init(canvas);

  function getPointerCanvasPos(evt) {
    const rect = canvas.getBoundingClientRect();
    const clientX = evt.touches ? evt.touches[0].clientX : evt.clientX;
    const clientY = evt.touches ? evt.touches[0].clientY : evt.clientY;
    return { x: clientX - rect.left, y: clientY - rect.top };
  }

  function getHexFromEvent(evt) {
    const pos = getPointerCanvasPos(evt);
    const lay = Renderer.getLayout();
    return Hex.pixelToHex(pos.x, pos.y, lay.size, lay.originX, lay.originY);
  }

  canvas.addEventListener('mousemove', evt => {
    if (!battleState) return;
    const pos = getPointerCanvasPos(evt);
    battleUI.hoverPx = pos;
    const hex = getHexFromEvent(evt);
    const prev = battleUI.hoverHex;
    if ((hex && (!prev || prev.col !== hex.col || prev.row !== hex.row)) || (!hex && prev)) {
      battleUI.hoverHex = hex;
      updateUnitInfoBar();
    }
  });

  canvas.addEventListener('contextmenu', evt => {
    evt.preventDefault();
    if (!battleState) return;
    const hex = getHexFromEvent(evt);
    if (!hex) return;
    const st = Combat.getStackAt(battleState, hex.col, hex.row) || Combat.getDeadStackAt(battleState, hex.col, hex.row);
    if (st) openUnitInspector(st);
  });

  canvas.addEventListener('click', evt => {
    if (!battleState || battleState.winner !== null || Renderer.isAnimating()) return;

    const hex = getHexFromEvent(evt);
    if (!hex) return;

    // 0. Pre-battle TACTICS PHASE (select own stack -> click any hex in tactics zone to move or swap!)
    if (battleState.phase === 'tactics') {
      const clickedStack = Combat.getStackAt(battleState, hex.col, hex.row);
      if (battleUI.tacticsSelectedId === null) {
        if (clickedStack && clickedStack.side === battleState.tacticsSide) {
          battleUI.tacticsSelectedId = clickedStack.id;
          if (SFX) SFX.playMove();
          refreshBattleUI();
        } else if (clickedStack) {
          openUnitInspector(clickedStack);
        }
      } else {
        if (clickedStack && clickedStack.id === battleUI.tacticsSelectedId) {
          battleUI.tacticsSelectedId = null;
          refreshBattleUI();
        } else if (Combat.isValidTacticsHex(battleState, battleState.tacticsSide, hex.col, hex.row)) {
          Combat.placeOrSwapTactics(battleState, battleUI.tacticsSelectedId, hex.col, hex.row);
          battleUI.tacticsSelectedId = null;
          if (SFX) SFX.playMove();
          refreshBattleUI();
        } else if (clickedStack && clickedStack.side === battleState.tacticsSide) {
          battleUI.tacticsSelectedId = clickedStack.id;
          refreshBattleUI();
        } else {
          battleUI.tacticsSelectedId = null;
          refreshBattleUI();
        }
      }
      return;
    }

    const active = Combat.getActiveStack(battleState);
    if (!active || isAIControlledTurn(active)) return;

    // 1. Pending spell cast (П3: reset pendingSpell on error + show brief message in status bar)
    if (battleUI.pendingSpell) {
      const res = Combat.castSpell(battleState, battleUI.pendingSpell.id, hex.col, hex.row);
      battleUI.pendingSpell = null;
      if (res.ok) {
        refreshBattleUI(() => scheduleAIIfNeeded());
      } else {
        refreshBattleUI();
        document.getElementById('active-unit-info').innerHTML =
          `<div style="color:#f87171;font-weight:700;">⚠️ Каст скасовано: ${res.reason}</div>`;
      }
      return;
    }

    const clickedStack = Combat.getStackAt(battleState, hex.col, hex.row);

    // 2. Clicked ally -> inspect unit!
    if (clickedStack && clickedStack.side === active.side) {
      openUnitInspector(clickedStack);
      return;
    }

    // 3. Clicked enemy -> ranged (<= 8 hexes) or directional melee attack from chosen side!
    if (clickedStack && clickedStack.side !== active.side) {
      if (Combat.canShootTarget(battleState, active, clickedStack)) {
        Combat.attackStack(battleState, active, clickedStack, null);
        refreshBattleUI(() => scheduleAIIfNeeded());
        return;
      }

      const reachable = Combat.getReachableForActive(battleState);
      const clickPos = getPointerCanvasPos(evt);
      const fromHex = Renderer.getBestAttackFromHex(battleState, active, clickedStack, reachable, clickPos);

      if (fromHex) {
        const moveHex = fromHex.isCurrent ? null : { col: fromHex.col, row: fromHex.row };
        Combat.attackStack(battleState, active, clickedStack, moveHex);
        refreshBattleUI(() => scheduleAIIfNeeded());
      } else {
        openUnitInspector(clickedStack);
      }
      return;
    }

    // 4. Clicked empty reachable hex -> move
    const reachable = Combat.getReachableForActive(battleState);
    if (!clickedStack && reachable.has(Hex.key(hex.col, hex.row))) {
      Combat.moveStack(battleState, active, hex.col, hex.row);
      refreshBattleUI(() => scheduleAIIfNeeded());
      return;
    }

    // 5. Clicked corpse (not moving there) -> inspect corpse
    const corpse = Combat.getDeadStackAt(battleState, hex.col, hex.row);
    if (corpse) openUnitInspector(corpse);
  });

  // ==================== BUTTON WIRING ====================
  document.getElementById('btn-mode-ai').onclick = () => {
    gameMode = 'ai';
    startHeroPick(0);
  };
  document.getElementById('btn-mode-hotseat').onclick = () => {
    gameMode = 'hotseat';
    startHeroPick(0);
  };
  document.getElementById('btn-quick-ai').onclick = () => {
    gameMode = 'ai';
    buildP1 = Draft.autoCompleteBuild(DATA, Draft.createDraftOffer(DATA));
    buildP2 = Draft.autoCompleteBuild(DATA, Draft.createDraftOffer(DATA));
    launchBattle();
  };

  document.getElementById('btn-hp-home').onclick = () => showScreen('start');
  document.getElementById('btn-hp-reroll').onclick = () => {
    if (rerollsLeft > 0) {
      rerollsLeft--;
      rollHeroOffer();
    }
  };
  document.getElementById('btn-hp-go').onclick = () => startSplitDraft();

  document.getElementById('btn-draft-home').onclick = () => showScreen('start');
  document.getElementById('btn-draft-auto').onclick = () => {
    const auto = Draft.autoCompleteBuild(DATA, draftState.offer);
    draftState.army = auto.army;
    draftState.spellTierPicks = draftState.offer.spellTiers.map(t => t.options[0].id);
    draftState.artifactSetId = auto.artifactSetId;
    finalizeSplitDraft();
  };
  document.getElementById('btn-draft-next').onclick = () => {
    if (draftState.step === 7) {
      draftState.step = 8;
      renderSplitDraft();
    } else if (draftState.step === 8) {
      finalizeSplitDraft();
    }
  };
  document.getElementById('btn-pass-ready').onclick = () => startHeroPick(1);

  document.getElementById('btn-finish-tactics').onclick = () => {
    if (!battleState || battleState.phase !== 'tactics') return;
    battleUI.tacticsSelectedId = null;
    Combat.finishTactics(battleState);
    if (SFX) SFX.playLuckOrMorale();
    refreshBattleUI();
    if (battleState.phase === 'battle') {
      scheduleAIIfNeeded();
    }
  };

  document.getElementById('btn-close-unit').onclick = () => {
    document.getElementById('modal-unit').classList.add('hidden');
  };
  document.getElementById('modal-unit').onclick = (e) => {
    if (e.target.id === 'modal-unit') document.getElementById('modal-unit').classList.add('hidden');
  };

  // A1: Animation speed toggle
  document.getElementById('btn-speed').onclick = () => {
    speedIdx = (speedIdx + 1) % SPEED_MODES.length;
    const m = SPEED_MODES[speedIdx];
    window.ANIM_PAUSE = m.pause;
    const btn = document.getElementById('btn-speed');
    btn.textContent = m.icon;
    btn.title = `Швидкість: ${m.text} (${m.pause}ms)`;
  };

  // D2: Sound toggle
  document.getElementById('btn-sound').onclick = () => {
    const on = SFX ? SFX.toggle() : false;
    const btn = document.getElementById('btn-sound');
    btn.textContent = on ? '🔊' : '🔇';
    btn.title = on ? 'Звук увімкнено' : 'Звук вимкнено';
  };

  // D4: Fullscreen toggle
  document.getElementById('btn-fullscreen').onclick = () => {
    if (!document.fullscreenElement) {
      document.documentElement.requestFullscreen?.().catch(() => {});
    } else {
      document.exitFullscreen?.().catch(() => {});
    }
  };

  // B2: Auto-battle toggle
  document.getElementById('btn-autobattle').onclick = () => {
    autoBattleP1 = !autoBattleP1;
    updateAutoBtn();
    refreshBattleUI();
    scheduleAIIfNeeded();
  };

  // A4: Surrender
  document.getElementById('btn-surrender').onclick = () => {
    if (!battleState || battleState.winner !== null) return;
    const active = Combat.getActiveStack(battleState);
    const side = (battleState.mode === 'hotseat' && active) ? active.side : 0;
    Combat.surrender(battleState, side);
    refreshBattleUI();
    checkVictoryModal();
  };

  document.getElementById('btn-wait').onclick = () => {
    if (Renderer.isAnimating()) return;
    if (Combat.waitTurn(battleState)) {
      refreshBattleUI(() => scheduleAIIfNeeded());
    }
  };
  document.getElementById('btn-defend').onclick = () => {
    if (Renderer.isAnimating()) return;
    if (Combat.defendTurn(battleState)) {
      refreshBattleUI(() => scheduleAIIfNeeded());
    }
  };
  document.getElementById('btn-log-toggle').onclick = () => {
    const logEl = document.getElementById('combat-log');
    logEl.classList.toggle('open');
    document.getElementById('btn-log-toggle').classList.toggle('btn-auto-on', logEl.classList.contains('open'));
  };

  // Spellbook Modal
  document.getElementById('btn-spellbook').onclick = () => {
    if (Renderer.isAnimating()) return;
    const active = Combat.getActiveStack(battleState);
    if (!active) return;
    const hero = battleState.heroes[active.side];
    document.getElementById('modal-mana').textContent = `💧 Мана: ${hero.mana}/${hero.maxMana}`;
    const list = document.getElementById('spell-list');
    list.innerHTML = '';

    hero.spells.forEach(sp => {
      const canAfford = hero.mana >= sp.mana;
      const item = document.createElement('button');
      item.className = 'spell-item' + (canAfford ? '' : ' disabled');
      item.disabled = !canAfford;
      item.innerHTML = `
        ${Art ? `<span class="spell-svg-icon">${Art.getSpellIconSVG(sp)}</span>` : `<span class="s-icon">${sp.icon}</span>`}
        <div class="s-info">
          <div class="s-name">${sp.name}</div>
          <div class="s-desc">${sp.desc}</div>
        </div>
        <span class="s-mana">💧 ${sp.mana}</span>
      `;
      item.onclick = () => {
        document.getElementById('modal-spells').classList.add('hidden');
        if (sp.target === 'all_allies' || sp.target === 'all_enemies' || sp.target === 'all_units') {
          Combat.castSpell(battleState, sp.id, active.col, active.row);
          refreshBattleUI(() => scheduleAIIfNeeded());
        } else {
          battleUI.pendingSpell = sp;
          refreshBattleUI();
        }
      };
      list.appendChild(item);
    });

    document.getElementById('modal-spells').classList.remove('hidden');
  };

  document.getElementById('btn-close-spells').onclick = () => {
    document.getElementById('modal-spells').classList.add('hidden');
  };
  document.getElementById('btn-cancel-spell').onclick = () => {
    battleUI.pendingSpell = null;
    refreshBattleUI();
  };

  document.getElementById('btn-rematch').onclick = () => startHeroPick(0);
  document.getElementById('btn-back-menu').onclick = () => {
    document.getElementById('modal-victory').classList.add('hidden');
    showScreen('start');
  };
})();
