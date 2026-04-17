/* ── Constants ─────────────────────────────────────────────── */
const TOKEN_CAP      = 32768;
const WARN_AT        = 0.90;
const RESIST_AT      = 0.95;
const AMBER          = '#F5A623';
const RED            = '#D94747';
const DEFAULT_COLOR  = '#D94747'; // light red (matching iOS light mode)

/* ── Utility: rough token estimate (~4 chars / token) ───────── */
function estimateTokens(text) {
  return Math.round(text.length / 4);
}

/* ── Utility: lerp arc dashoffset for a given circumference ─── */
function fractionToOffset(fraction, circumference) {
  return circumference * (1 - Math.min(1, fraction));
}

/* ══════════════════════════════════════════════════════════════
   HERO RING — animated auto-demo
══════════════════════════════════════════════════════════════ */
(function heroRing() {
  const arc      = document.getElementById('ringArc');
  const title    = document.getElementById('ringTitle');
  const subtitle = document.getElementById('ringSubtitle');
  const caption  = document.getElementById('phoneCaption');
  const send     = document.getElementById('phoneSend');
  const inputEl  = document.getElementById('phoneInput');
  const CIRC     = 553; // 2π × 88

  // Sample phrases that grow token count progressively
  const phrases = [
    'The architecture of the A19 Pro chip',
    ' uses a hexagonal ports and adapters pattern.',
    ' The SentencePieceKit wraps C++ via Swift C-interop,',
    ' isolated from TextInputUI to prevent header contamination.',
    ' The 100 ms debounce via Task.sleep ensures paragraph-level',
    ' delta counting remains accurate across rapid edits.',
    ' Haptic resistance fires at 95 % capacity via CoreHaptics.',
    ' SCR-01 + SCR-02 nearLimit — 97% — amber pulse + ADSR .ahap.',
  ];

  let fullText  = '';
  let phraseIdx = 0;
  let charIdx   = 0;
  let tokens    = 0;
  let paused    = false;

  function updateRing(fraction) {
    const offset = fractionToOffset(fraction, CIRC);
    arc.style.strokeDashoffset = offset;

    let color;
    if (fraction >= 1.0)       color = 'var(--red)';
    else if (fraction >= 0.90) color = 'var(--amber)';
    else                       color = DEFAULT_COLOR;
    arc.style.stroke = color;

    // State labels
    if (fraction >= 1.0) {
      title.textContent  = 'The wall.';
      title.style.color  = 'var(--red)';
      subtitle.textContent = `${TOKEN_CAP} / ${TOKEN_CAP} tokens — input locked`;
      caption.textContent  = 'SCR-01 + SCR-02 locked — 100% — red ring + wall thud + toast';
    } else if (fraction >= 0.90) {
      title.textContent  = 'Almost there.';
      title.style.color  = 'var(--text)';
      subtitle.textContent = `Token budget: ${tokens} / ${TOKEN_CAP}`;
      caption.textContent  = `SCR-01 + SCR-02 nearLimit — ${Math.round(fraction*100)}% — amber pulse + ADSR .ahap`;
    } else {
      title.textContent    = '\u00a0';
      subtitle.textContent = `Token budget: ${tokens} / ${TOKEN_CAP}`;
      caption.textContent  = tokens > 0 ? 'Ready to send' : 'Ready';
    }

    send.disabled = fraction >= 1.0;
  }

  function typeNext() {
    if (paused) return;
    if (phraseIdx >= phrases.length) return;

    const phrase = phrases[phraseIdx];
    if (charIdx < phrase.length) {
      fullText += phrase[charIdx];
      charIdx++;
      tokens = estimateTokens(fullText);
      const fraction = tokens / TOKEN_CAP;

      // Update phone input display
      const el = inputEl.querySelector('.phone-input-text') || (() => {
        inputEl.innerHTML = '';
        const span = document.createElement('span');
        span.className = 'phone-input-text';
        inputEl.appendChild(span);
        return span;
      })();
      el.textContent = fullText.slice(-180) + (fullText.length > 180 ? '…' : '');

      updateRing(fraction);

      const delay = charIdx % 5 === 0 ? 60 : 25;
      setTimeout(typeNext, delay);
    } else {
      phraseIdx++;
      charIdx = 0;
      // Longer pause between phrases
      setTimeout(typeNext, 800);
    }
  }

  // Start demo after hero animation settles
  setTimeout(typeNext, 1200);

  // Pause when tab hidden
  document.addEventListener('visibilitychange', () => {
    paused = document.hidden;
    if (!paused && phraseIdx < phrases.length) typeNext();
  });
})();

/* ══════════════════════════════════════════════════════════════
   LIVE DEMO — user typing
══════════════════════════════════════════════════════════════ */
(function liveDemo() {
  const input   = document.getElementById('demoInput');
  const arc     = document.getElementById('demoArc');
  const count   = document.getElementById('demoCount');
  const badge   = document.getElementById('demoBadge');
  const toast   = document.getElementById('demoToast');
  const caption = document.getElementById('demoCaption');
  const CIRC    = 603; // 2π × 96

  let debounceTimer = null;

  function update() {
    const tokens   = estimateTokens(input.value);
    const fraction = tokens / TOKEN_CAP;
    const pct      = Math.min(100, Math.round(fraction * 100));

    // Ring
    arc.style.strokeDashoffset = fractionToOffset(fraction, CIRC);

    let arcColor;
    if (fraction >= 1.0)       arcColor = RED;
    else if (fraction >= 0.90) arcColor = AMBER;
    else                       arcColor = DEFAULT_COLOR;
    arc.style.stroke = arcColor;

    // Count label
    count.textContent = tokens >= 1000
      ? (tokens / 1000).toFixed(1) + 'k'
      : tokens;

    // Badge
    if (fraction >= 1.0) {
      badge.textContent = 'haptic_wall.ahap fired';
      badge.className = 'demo-badge red';
      badge.style.display = 'inline-flex';
      input.disabled = true;
      toast.style.display = 'block';
      requestAnimationFrame(() => toast.classList.add('visible'));
    } else if (fraction >= RESIST_AT) {
      badge.textContent = 'haptic resistance active';
      badge.className = 'demo-badge amber';
      badge.style.display = 'inline-flex';
      toast.classList.remove('visible');
      input.disabled = false;
    } else {
      badge.style.display = 'none';
      toast.classList.remove('visible');
      input.disabled = false;
    }

    // Caption
    if (fraction >= 1.0) {
      caption.textContent = `SCR-01 + SCR-02 locked — 100% — red ring + wall thud + toast`;
      caption.style.color = RED;
    } else if (fraction >= 0.90) {
      caption.textContent = `SCR-01 + SCR-02 nearLimit — ${pct}% — amber pulse + ADSR .ahap`;
      caption.style.color = '';
    } else if (tokens > 0) {
      caption.textContent = 'Ready to send';
      caption.style.color = '';
    } else {
      caption.textContent = 'Ready';
      caption.style.color = '';
    }
  }

  input.addEventListener('input', () => {
    clearTimeout(debounceTimer);
    debounceTimer = setTimeout(update, 100); // 100 ms debounce matching iOS
  });

  // Re-enable after clearing when at cap
  toast.addEventListener('click', () => {
    input.value    = '';
    input.disabled = false;
    toast.classList.remove('visible');
    update();
    input.focus();
  });
})();

/* ══════════════════════════════════════════════════════════════
   Intersection Observer — stagger feature cards
══════════════════════════════════════════════════════════════ */
(function staggerCards() {
  const cards = document.querySelectorAll('.feature-card');
  const io = new IntersectionObserver((entries) => {
    entries.forEach(entry => {
      if (entry.isIntersecting) {
        entry.target.classList.add('visible');
        io.unobserve(entry.target);
      }
    });
  }, { threshold: 0.15, rootMargin: '-40px' });

  cards.forEach(c => io.observe(c));
})();
