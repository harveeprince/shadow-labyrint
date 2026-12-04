// Zero-dependency Web Audio Synthesizer + Mobile Haptic Feedback (D1 & D2)

window.SoundFX = (function () {
  let ctx = null;
  let enabled = true;

  function ensureCtx() {
    if (!enabled) return null;
    if (!ctx) {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return null;
      ctx = new AC();
    }
    if (ctx.state === 'suspended') {
      ctx.resume().catch(() => {});
    }
    return ctx;
  }

  function tone(freqStart, freqEnd, dur, type, vol) {
    const c = ensureCtx();
    if (!c) return;
    const now = c.currentTime;
    const osc = c.createOscillator();
    const gain = c.createGain();
    osc.type = type || 'triangle';
    osc.frequency.setValueAtTime(freqStart, now);
    if (freqEnd && freqEnd !== freqStart) {
      osc.frequency.exponentialRampToValueAtTime(Math.max(20, freqEnd), now + dur);
    }
    gain.gain.setValueAtTime(vol || 0.14, now);
    gain.gain.exponentialRampToValueAtTime(0.001, now + dur);
    osc.connect(gain);
    gain.connect(c.destination);
    osc.start(now);
    osc.stop(now + dur);
  }

  function vibrate(ms) {
    if (navigator && typeof navigator.vibrate === 'function') {
      try { navigator.vibrate(ms); } catch (_) {}
    }
  }

  return {
    isEnabled: () => enabled,
    toggle: () => { enabled = !enabled; return enabled; },
    playMove: () => tone(180, 140, 0.08, 'sine', 0.06),
    playHit: () => {
      tone(160, 55, 0.14, 'sawtooth', 0.16);
      vibrate(50);
    },
    playShoot: () => {
      tone(680, 240, 0.13, 'triangle', 0.12);
      vibrate(35);
    },
    playSpell: () => {
      tone(320, 720, 0.24, 'sine', 0.14);
      setTimeout(() => tone(540, 880, 0.18, 'triangle', 0.1), 80);
      vibrate(45);
    },
    playDeath: () => {
      tone(220, 48, 0.28, 'sawtooth', 0.16);
      vibrate(100);
    },
    playLuckOrMorale: () => {
      tone(523, 659, 0.12, 'triangle', 0.14);
      setTimeout(() => tone(659, 880, 0.18, 'triangle', 0.14), 100);
    },
    playVictory: () => {
      [523, 659, 784, 1046].forEach((f, i) => {
        setTimeout(() => tone(f, f, 0.22, 'triangle', 0.14), i * 110);
      });
    }
  };
})();
