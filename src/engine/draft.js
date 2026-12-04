// Luck Test Draft Engine — generates randomized draft pools for both players
// Portable 1:1 to C# (Unity).

window.DraftEngine = (function () {
  function shuffle(arr) {
    const copy = arr.slice();
    for (let i = copy.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      const tmp = copy[i];
      copy[i] = copy[j];
      copy[j] = tmp;
    }
    return copy;
  }

  function pickRandom(arr, count) {
    return shuffle(arr).slice(0, count);
  }

  // Generate a complete Luck Test draft offer for a player
  function createDraftOffer(data) {
    // 1. 3 random heroes (mix of both factions)
    const heroOptions = pickRandom(data.heroes, 3);

    // 2. Army draft: for each tier 1..7, pick 2 random units (scales seamlessly when 4+ factions are added!)
    const armyTiers = [];
    for (let tier = 1; tier <= 7; tier++) {
      const tierUnits = data.units.filter(u => u.tier === tier);
      const options = pickRandom(tierUnits, 2).map(u => {
        const mult = 0.9 + Math.random() * 0.25;
        const count = Math.max(1, Math.round(u.baseStack * mult));
        return { unit: u, count };
      });
      armyTiers.push({ tier, options });
    }

    // 3. Spell draft: 5 random spells from pool, player picks 3 (+ hero's signature spell free)
    const spellOptions = pickRandom(data.spells, 5);

    // 4. Artifact sets: 3 random sets of 3 items, player picks 1 set
    const artifactSetOptions = pickRandom(data.artifactSets, 3);

    // 5. Talents: 4 random combat talents, player picks 2
    const talentOptions = pickRandom(data.talents, 4);

    return {
      heroOptions,
      armyTiers,
      spellOptions,
      artifactSetOptions,
      talentOptions
    };
  }

  // Auto-draft for AI or Quick Random ("Повний рандом!")
  function autoCompleteBuild(data, offer) {
    const hero = offer.heroOptions[Math.floor(Math.random() * offer.heroOptions.length)];
    const army = offer.armyTiers.map(t => {
      const pick = t.options[Math.floor(Math.random() * t.options.length)];
      return { unitId: pick.unit.id, count: pick.count };
    });

    const sigSpell = data.spells.find(s => s.id === hero.signatureSpell);
    const extraSpells = offer.spellOptions
      .filter(s => s.id !== hero.signatureSpell)
      .slice(0, 3);
    const spellIds = [
      ...(sigSpell ? [sigSpell.id] : []),
      ...extraSpells.map(s => s.id)
    ];

    const artifactSet = offer.artifactSetOptions[Math.floor(Math.random() * offer.artifactSetOptions.length)];
    const talents = offer.talentOptions.slice(0, 2).map(t => t.id);

    return {
      heroId: hero.id,
      army,
      spellIds,
      artifactSetId: artifactSet.id,
      talentIds: talents
    };
  }

  return {
    createDraftOffer,
    autoCompleteBuild
  };
})();
