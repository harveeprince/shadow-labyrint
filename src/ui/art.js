// Custom Dark-Fantasy Vector Art Module (4 Faction Crests + 32 Spell Medallions)
// Renders crisp dark-fantasy SVG badges with glow, metallic borders, and school-specific runes.

window.GameArt = (function () {
  const FACTION_CRESTS = {
    humans: `<svg viewBox="0 0 80 80" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <radialGradient id="fh" cx="50%" cy="40%" r="60%"><stop offset="0%" stop-color="#fde047"/><stop offset="55%" stop-color="#b45309"/><stop offset="100%" stop-color="#1e293b"/></radialGradient>
        <linearGradient id="fhRim" x1="0" y1="0" x2="1" y2="1"><stop offset="0%" stop-color="#fef08a"/><stop offset="100%" stop-color="#a16207"/></linearGradient>
      </defs>
      <path d="M40 6 L68 18 V42 C68 58 55 70 40 75 C25 70 12 58 12 42 V18 Z" fill="url(#fh)" stroke="url(#fhRim)" stroke-width="3.5"/>
      <circle cx="40" cy="39" r="13" fill="#fef08a" opacity="0.95"/>
      <g stroke="#fef08a" stroke-width="2.8" stroke-linecap="round">
        <line x1="40" y1="16" x2="40" y2="23"/><line x1="40" y1="55" x2="40" y2="62"/>
        <line x1="17" y1="39" x2="24" y2="39"/><line x1="56" y1="39" x2="63" y2="39"/>
        <line x1="24" y1="23" x2="29" y2="28"/><line x1="51" y1="50" x2="56" y2="55"/>
        <line x1="56" y1="23" x2="51" y2="28"/><line x1="29" y1="50" x2="24" y2="55"/>
      </g>
      <path d="M31 37 L35 30 L40 35 L45 30 L49 37 L47 45 H33 Z" fill="#92400e" stroke="#fffbeb" stroke-width="1.3"/>
    </svg>`,

    tieflings: `<svg viewBox="0 0 80 80" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <radialGradient id="ft" cx="50%" cy="45%" r="60%"><stop offset="0%" stop-color="#f97316"/><stop offset="55%" stop-color="#991b1b"/><stop offset="100%" stop-color="#1b0c12"/></radialGradient>
        <linearGradient id="ftRim" x1="0" y1="0" x2="1" y2="1"><stop offset="0%" stop-color="#fca5a5"/><stop offset="100%" stop-color="#7f1d1d"/></linearGradient>
      </defs>
      <path d="M40 6 L68 18 V42 C68 58 55 70 40 75 C25 70 12 58 12 42 V18 Z" fill="url(#ft)" stroke="url(#ftRim)" stroke-width="3.5"/>
      <path d="M22 20 C19 31 24 38 30 39 C26 33 26 26 29 20 Z" fill="#fef08a"/>
      <path d="M58 20 C61 31 56 38 50 39 C54 33 54 26 51 20 Z" fill="#fef08a"/>
      <path d="M40 24 C49 24 55 31 54 41 C53 49 48 54 46 60 H34 C32 54 27 49 26 41 C25 31 31 24 40 24 Z" fill="#1f1116" stroke="#fca5a5" stroke-width="2"/>
      <polygon points="33,38 38,41 32,42" fill="#fde047"/><polygon points="47,38 42,41 48,42" fill="#fde047"/>
      <path d="M36 52 V58 M40 52 V59 M44 52 V58" stroke="#fca5a5" stroke-width="2"/>
    </svg>`,

    elves: `<svg viewBox="0 0 80 80" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <radialGradient id="fe" cx="50%" cy="40%" r="60%"><stop offset="0%" stop-color="#34d399"/><stop offset="55%" stop-color="#065f46"/><stop offset="100%" stop-color="#0a1914"/></radialGradient>
        <linearGradient id="feRim" x1="0" y1="0" x2="1" y2="1"><stop offset="0%" stop-color="#a7f3d0"/><stop offset="100%" stop-color="#047857"/></linearGradient>
      </defs>
      <path d="M40 6 L68 18 V42 C68 58 55 70 40 75 C25 70 12 58 12 42 V18 Z" fill="url(#fe)" stroke="url(#feRim)" stroke-width="3.5"/>
      <path d="M46 21 C34 23 26 33 27 45 C28 55 37 62 49 60 C39 58 34 50 35 40 C36 31 41 25 46 21 Z" fill="#ecfdf5" opacity="0.95"/>
      <path d="M45 25 C55 31 57 44 51 54 C46 47 45 36 45 25 Z" fill="#6ee7b7" stroke="#ecfdf5" stroke-width="1.4"/>
      <circle cx="52" cy="27" r="3.5" fill="#fef08a"/>
    </svg>`,

    dwarves: `<svg viewBox="0 0 80 80" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <radialGradient id="fd" cx="50%" cy="40%" r="60%"><stop offset="0%" stop-color="#38bdf8"/><stop offset="55%" stop-color="#1e3a5f"/><stop offset="100%" stop-color="#0f172a"/></radialGradient>
        <linearGradient id="fdRim" x1="0" y1="0" x2="1" y2="1"><stop offset="0%" stop-color="#bae6fd"/><stop offset="100%" stop-color="#475569"/></linearGradient>
      </defs>
      <path d="M40 6 L68 18 V42 C68 58 55 70 40 75 C25 70 12 58 12 42 V18 Z" fill="url(#fd)" stroke="url(#fdRim)" stroke-width="3.5"/>
      <rect x="37" y="34" width="6" height="29" rx="2" fill="#d97706" stroke="#fde68a" stroke-width="1.2"/>
      <path d="M22 22 H58 L54 37 H26 Z" fill="#94a3b8" stroke="#e0f2fe" stroke-width="2"/>
      <path d="M40 24 L44 30 L40 35 L36 30 Z" fill="#38bdf8"/>
      <path d="M24 59 L31 51 H49 L56 59 Z" fill="#475569" stroke="#cbd5e1" stroke-width="1.4"/>
    </svg>`
  };

  // School color palettes for 32 crisp dark-fantasy spell medallions
  const SCHOOL_STYLE = {
    water: { bg1: '#0ea5e9', bg2: '#0c4a6e', bg3: '#082032', rim: '#7dd3fc' },
    fire:  { bg1: '#f97316', bg2: '#991b1b', bg3: '#240b0e', rim: '#fdba74' },
    air:   { bg1: '#eab308', bg2: '#4f46e5', bg3: '#141530', rim: '#fef08a' },
    earth: { bg1: '#10b981', bg2: '#713f12', bg3: '#1a1612', rim: '#bef264' }
  };

  const SPELL_GLYPHS = {
    ice_bolt:       `<polygon points="44,12 20,44 36,44 26,64 56,30 40,30" fill="#e0f2fe" stroke="#38bdf8" stroke-width="2"/>`,
    cure:           `<path d="M34 18 H46 V34 H62 V46 H46 V62 H34 V46 H18 V34 H34 Z" fill="#86efac" stroke="#ecfdf5" stroke-width="2"/>`,
    mass_cure:      `<circle cx="40" cy="40" r="22" fill="none" stroke="#86efac" stroke-width="3" stroke-dasharray="6 4"/><path d="M35 22 H45 V35 H58 V45 H45 V58 H35 V45 H22 V35 H35 Z" fill="#fef08a" stroke="#fff" stroke-width="1.5"/>`,
    resurrection:   `<path d="M40 16 C31 28 24 34 16 36 C25 43 32 45 40 42 C48 45 55 43 64 36 C56 34 49 28 40 16 Z" fill="#fef9c3" stroke="#fde047" stroke-width="2"/><circle cx="40" cy="52" r="9" fill="#4ade80" stroke="#fff" stroke-width="2"/>`,
    frost_ring:     `<circle cx="40" cy="40" r="21" fill="none" stroke="#bae6fd" stroke-width="5"/><circle cx="40" cy="40" r="10" fill="#38bdf8" opacity="0.6"/><path d="M40 12 V68 M12 40 H68 M20 20 L60 60 M60 20 L20 60" stroke="#e0f2fe" stroke-width="2"/>`,
    prayer:         `<circle cx="40" cy="24" r="10" fill="#fef08a"/><path d="M22 58 L40 30 L58 58 Z" fill="#fde047" opacity="0.85" stroke="#fff" stroke-width="2"/>`,
    mass_slow:      `<circle cx="40" cy="40" r="22" fill="none" stroke="#7dd3fc" stroke-width="3"/><path d="M28 24 H52 L40 40 L52 56 H28 L40 40 Z" fill="#bae6fd" stroke="#0284c7" stroke-width="2"/>`,
    weakness:       `<path d="M40 16 V54 M26 42 L40 58 L54 42" fill="none" stroke="#f87171" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>`,
    bloodlust:      `<path d="M40 14 C52 30 58 40 58 48 C58 58 50 64 40 64 C30 64 22 58 22 48 C22 40 28 30 40 14 Z" fill="#ef4444" stroke="#fecaca" stroke-width="2.5"/>`,
    curse:          `<circle cx="40" cy="36" r="16" fill="#1f1116" stroke="#f87171" stroke-width="2.5"/><circle cx="34" cy="34" r="3.5" fill="#fde047"/><circle cx="46" cy="34" r="3.5" fill="#fde047"/><path d="M33 48 V58 M40 48 V59 M47 48 V58" stroke="#f87171" stroke-width="2.5"/>`,
    blind:          `<path d="M14 40 C24 24 56 24 66 40 C56 56 24 56 14 40 Z" fill="#1e1b2e" stroke="#fca5a5" stroke-width="2.5"/><circle cx="40" cy="40" r="8" fill="#ef4444"/><line x1="18" y1="60" x2="62" y2="20" stroke="#fef08a" stroke-width="4.5" stroke-linecap="round"/>`,
    fireball:       `<circle cx="40" cy="42" r="19" fill="#f97316" stroke="#fef08a" stroke-width="3"/><path d="M40 12 C48 22 56 24 52 38 C46 30 42 32 40 42 C36 32 30 34 28 38 C24 24 32 22 40 12 Z" fill="#fde047"/>`,
    fire_shield:    `<path d="M40 14 L60 22 V42 C60 54 50 62 40 66 C30 62 20 54 20 42 V22 Z" fill="#ea580c" stroke="#fef08a" stroke-width="3"/><path d="M40 24 C47 34 49 42 40 54 C31 42 33 34 40 24 Z" fill="#fef08a"/>`,
    armageddon:     `<circle cx="40" cy="40" r="24" fill="#dc2626" opacity="0.75"/><polygon points="40,10 47,29 67,29 51,41 57,61 40,49 23,61 29,41 13,29 33,29" fill="#fde047" stroke="#fff" stroke-width="2"/>`,
    slayer:         `<path d="M22 58 L58 22 M46 18 L62 18 L62 34" fill="none" stroke="#fef08a" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/><path d="M26 42 L38 54" stroke="#fca5a5" stroke-width="4" stroke-linecap="round"/>`,
    inferno:        `<circle cx="40" cy="44" r="22" fill="#b91c1c" stroke="#fde047" stroke-width="3"/><path d="M24 52 C22 34 32 24 40 12 C48 24 58 34 56 52 C48 44 45 50 40 58 C35 50 32 44 24 52 Z" fill="#fb923c" stroke="#fef08a" stroke-width="2"/>`,
    haste:          `<path d="M18 28 H48 L40 20 M14 40 H58 L48 31 M22 52 H52 L44 60" fill="none" stroke="#fef08a" stroke-width="4.5" stroke-linecap="round" stroke-linejoin="round"/>`,
    slow:           `<path d="M62 28 H32 L40 20 M66 40 H22 L32 49 M58 52 H28" fill="none" stroke="#93c5fd" stroke-width="4.5" stroke-linecap="round" stroke-linejoin="round"/>`,
    lightning_bolt: `<polygon points="46,10 20,42 37,42 30,68 60,34 42,34" fill="#fef08a" stroke="#ffffff" stroke-width="2"/>`,
    chain_lightning:`<polygon points="32,12 14,36 28,36 20,62 42,32 30,32" fill="#fef08a"/><polygon points="56,16 38,40 52,40 44,66 66,36 54,36" fill="#38bdf8" stroke="#fff" stroke-width="1.5"/>`,
    fortune:        `<circle cx="33" cy="31" r="10" fill="#4ade80"/><circle cx="47" cy="31" r="10" fill="#4ade80"/><circle cx="33" cy="45" r="10" fill="#22c55e"/><circle cx="47" cy="45" r="10" fill="#22c55e"/><path d="M40 48 V66" stroke="#bbf7d0" stroke-width="4" stroke-linecap="round"/>`,
    mass_haste:     `<polygon points="22,22 44,40 22,58" fill="#fef08a"/><polygon points="40,22 62,40 40,58" fill="#38bdf8" stroke="#fff" stroke-width="1.5"/>`,
    precision:      `<circle cx="40" cy="40" r="22" fill="none" stroke="#fef08a" stroke-width="3"/><circle cx="40" cy="40" r="12" fill="none" stroke="#fca5a5" stroke-width="3"/><circle cx="40" cy="40" r="4.5" fill="#ef4444"/><path d="M40 12 V24 M40 56 V68 M12 40 H24 M56 40 H68" stroke="#fff" stroke-width="2.5"/>`,
    thunder_storm:  `<path d="M22 36 C16 36 14 26 22 24 C24 15 38 14 44 20 C52 16 64 22 60 34 Z" fill="#94a3b8" stroke="#e2e8f0" stroke-width="2"/><polygon points="34,36 24,52 34,52 28,66 44,46 34,46" fill="#fef08a"/><polygon points="50,36 42,50 50,50 45,64 58,46 50,46" fill="#38bdf8"/>`,
    magic_arrow:    `<path d="M16 64 L58 22 M40 22 H58 V40" fill="none" stroke="#c4b5fd" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/><circle cx="58" cy="22" r="5" fill="#fef08a"/>`,
    stone_skin:     `<polygon points="40,14 62,28 56,56 40,66 24,56 18,28" fill="#94a3b8" stroke="#e2e8f0" stroke-width="3"/><path d="M40 14 V66 M18 28 L62 28" stroke="#475569" stroke-width="2"/>`,
    mass_stone_skin:`<polygon points="28,22 44,32 40,54 28,62 16,54 12,32" fill="#94a3b8" stroke="#e2e8f0" stroke-width="2.5"/><polygon points="52,22 68,32 64,54 52,62 40,54 36,32" fill="#cbd5e1" stroke="#fff" stroke-width="2.5"/>`,
    summon_earth:   `<polygon points="22,60 30,22 40,14 50,22 58,60" fill="#78716c" stroke="#d6d3d1" stroke-width="2.5"/><circle cx="34" cy="34" r="3.5" fill="#4ade80"/><circle cx="46" cy="34" r="3.5" fill="#4ade80"/>`,
    meteor_shower:  `<circle cx="48" cy="48" r="14" fill="#ea580c" stroke="#fef08a" stroke-width="2.5"/><path d="M14 14 L42 42 M26 12 L48 34 M12 26 L34 48" stroke="#fde047" stroke-width="4" stroke-linecap="round"/>`,
    implosion:      `<circle cx="40" cy="40" r="24" fill="none" stroke="#a78bfa" stroke-width="3" stroke-dasharray="6 4"/><circle cx="40" cy="40" r="15" fill="#3b0764" stroke="#e9d5ff" stroke-width="3"/><circle cx="40" cy="40" r="6" fill="#000"/>`,
    shield:         `<path d="M40 12 L62 22 V42 C62 56 51 64 40 68 C29 64 18 56 18 42 V22 Z" fill="#475569" stroke="#bef264" stroke-width="3.5"/><path d="M40 16 V64" stroke="#94a3b8" stroke-width="2"/>`,
    death_ripple:   `<circle cx="40" cy="40" r="24" fill="none" stroke="#a855f7" stroke-width="3"/><circle cx="40" cy="40" r="15" fill="none" stroke="#e9d5ff" stroke-width="2.5"/><circle cx="40" cy="40" r="7" fill="#dc2626"/>`
  };

  function getFactionCrestSVG(factionId) {
    return FACTION_CRESTS[factionId] || FACTION_CRESTS.humans;
  }

  function getSpellIconSVG(spell) {
    const st = SCHOOL_STYLE[spell.school] || SCHOOL_STYLE.earth;
    const glyph = SPELL_GLYPHS[spell.id] || `<circle cx="40" cy="40" r="16" fill="${st.rim}"/>`;
    const gid = 'spg_' + spell.id;
    return `<svg viewBox="0 0 80 80" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <radialGradient id="${gid}" cx="45%" cy="35%" r="65%">
          <stop offset="0%" stop-color="${st.bg1}"/>
          <stop offset="55%" stop-color="${st.bg2}"/>
          <stop offset="100%" stop-color="${st.bg3}"/>
        </radialGradient>
      </defs>
      <rect x="4" y="4" width="72" height="72" rx="16" fill="url(#${gid})" stroke="${st.rim}" stroke-width="3"/>
      ${glyph}
    </svg>`;
  }

  // Hero portrait HTML: uses painterly PNG if available (assets/heroes/<id>.png), falls back to faction unit portrait!
  const HERO_FALLBACK_UNIT = {
    xavian: 'rune_guard',
    lyra: 'storm_archer',
    torgar: 'iron_sentinel',
    celine: 'celestial_lion',
    ragnar: 'fire_elemental',
    asmodeus: 'pit_fiend',
    lilith: 'ice_devil',
    zarok: 'bearded_devil',
    vira: 'erinyes',
    draken: 'hell_hound',
    eldrin: 'moon_elf_archer',
    celesta: 'time_elemental',
    talorin: 'faerie_dragon',
    liriel: 'unicorn',
    virian: 'drow_shadowblade',
    brinn: 'rock_gnome_tinker',
    durgan: 'dwarf_earth_elem',
    flori: 'stone_defender',
    krag: 'duergar_guard',
    zinda: 'mountain_titan'
  };

  function getHeroPortraitHTML(heroDef, className) {
    const cls = className || 'hero-portrait-img';
    const fallbackUnit = HERO_FALLBACK_UNIT[heroDef.id] || 'human_militia';
    return `<img class="${cls}" src="assets/heroes/${heroDef.id}.png" alt="${heroDef.name}" onerror="if(!this.dataset.fb){this.dataset.fb=1;this.src='assets/units/${fallbackUnit}.png';}" />`;
  }

  return {
    getFactionCrestSVG,
    getSpellIconSVG,
    getHeroPortraitHTML
  };
})();
