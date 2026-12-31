// WortBar panel: the lookup window that opens from the tray or with Ctrl+Alt+W.
'use strict';
/* global WB, api */

// ───────────── Networking through the main process ─────────────
WB.http.getText = async (url) => {
  const r = await api.httpGet(url);
  if (!r.ok) throw new Error('HTTP ' + r.status + ' ' + (r.status ? '' : r.text));
  return r.text;
};
WB.http.post = (url, body, contentType) => api.httpPost(url, body, contentType);

const $ = (id) => document.getElementById(id);
const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const artClass = (g) => 'art-' + (['m', 'f', 'n'].includes(g) ? g : 'pl');

// ───────────── State (like the Mac app's LookupModel) ─────────────
const S = {
  source: api.storeGet('source') || 'auto',
  target: api.storeGet('target') || 'de',
  input: '', output: '', outLang: null, detectedSource: '', alternatives: [], sourceMeanings: {}, analyzed: [], detected: [], examples: [], opposites: [],
  translating: false, analyzing: false, error: null, translatedText: '', sentSearch: null, sheetStatus: null,
};
let run = 0;          // increases with every new lookup; older results are ignored
let debounce = null;

const effectiveSource = () => (S.source === 'auto' ? (S.detectedSource || 'auto') : S.source);
// The language the translation is actually in. When the text is already in the target language
// (German typed while translating to German), WortBar translates it to English instead, and vice versa.
const outLang = () => S.outLang || S.target;
const germanText = () => (outLang() === 'de' ? S.output : effectiveSource() === 'de' ? S.input : null);

// ───────────── Language pickers ─────────────
function fillPickers() {
  const src = $('source'), tgt = $('target');
  const detected = S.source === 'auto' && S.detectedSource ? 'Detect (' + WB.languageName(S.detectedSource) + ')' : 'Detect language';
  src.innerHTML = `<option value="auto">${esc(detected)}</option>` + WB.languages.map((l) => `<option value="${l.code}">${esc(l.name)}</option>`).join('');
  tgt.innerHTML = WB.languages.map((l) => `<option value="${l.code}">${esc(l.name)}</option>`).join('');
  src.value = S.source; tgt.value = S.target;
}
$('source').addEventListener('change', (e) => { S.source = e.target.value; api.storeSet('source', S.source); schedule(0); });
$('target').addEventListener('change', (e) => { S.target = e.target.value; api.storeSet('target', S.target); schedule(0); });

function swapLanguages() {
  const newSource = S.target;
  const eff = effectiveSource();
  const newTarget = eff === 'auto' ? (S.target === 'de' ? 'en' : 'de') : eff;
  const oldOutput = S.output;
  S.source = newSource; S.target = newTarget;
  api.storeSet('source', S.source); api.storeSet('target', S.target);
  fillPickers();
  if (oldOutput) setInput(oldOutput); else schedule(0);
}
$('swapTop').addEventListener('click', swapLanguages);
$('swapMid').addEventListener('click', swapLanguages);

// ───────────── Input ─────────────
const input = $('input');
function autoGrow() { input.style.height = 'auto'; input.style.height = Math.min(input.scrollHeight, 140) + 'px'; }
function setInput(text) { input.value = text; S.input = text; autoGrow(); schedule(0); }
input.addEventListener('input', () => { S.input = input.value; autoGrow(); schedule(); });
input.addEventListener('keydown', (e) => {
  if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); schedule(0); }
});
function clearAll() {
  run++;
  input.value = ''; Object.assign(S, { input: '', output: '', outLang: null, alternatives: [], sourceMeanings: {}, analyzed: [], detected: [], examples: [], opposites: [], error: null, detectedSource: '', translating: false, analyzing: false });
  autoGrow(); fillPickers(); render(); input.focus();
}
$('clearX').addEventListener('click', clearAll);

// ───────────── Lookup ─────────────
function schedule(delay = 450) {
  clearTimeout(debounce);
  S.sentSearch = null;
  const text = S.input.trim();
  if (!text) { run++; Object.assign(S, { output: '', alternatives: [], sourceMeanings: {}, analyzed: [], detected: [], examples: [], opposites: [], error: null, translating: false, analyzing: false }); render(); return; }
  debounce = setTimeout(() => lookup(text), delay);
}

async function lookup(text) {
  const my = ++run;
  const src = S.source, tgt = S.target;
  S.translating = true; render();
  let r, to = tgt;
  try {
    r = await WB.translate(text, src, tgt);
    if (src === 'auto' && r.detectedSource === tgt) {
      to = tgt === 'de' ? 'en' : 'de';
      if (my === run) r = await WB.translate(text, tgt, to);
      r.detectedSource = tgt;
    }
  } catch (e) {
    if (my !== run) return;
    S.translating = false; S.error = 'Translation failed – check your internet connection.'; render();
    return;
  }
  if (my !== run) return;
  if (text !== S.translatedText) { S.examples = []; S.opposites = []; }
  Object.assign(S, { output: r.text, outLang: to, detectedSource: r.detectedSource, alternatives: r.alternatives, sourceMeanings: {}, error: null, translatedText: text, translating: false });
  fillPickers(); render();

  // Other meanings in the looked-up language (runs alongside the grammar)
  WB.sourceMeanings(text, r.detectedSource, r.reverse).then((m) => { if (my === run) { S.sourceMeanings = m; render(); } });

  // German grammar
  const german = germanText();
  if (!german) { S.analyzed = []; S.detected = []; render(); return; }
  S.analyzing = true; render();
  const analyzed = await WB.analyzeGerman(german);
  if (my !== run) return;
  S.analyzed = analyzed;
  S.detected = WB.detectTenses(WB.correctedText(german, analyzed), analyzed);
  S.analyzing = false; render();

  // Das Gegenteil
  const opp = await WB.oppositesForLookup(german, text, S.analyzed, S.detected);
  if (my !== run) return;
  S.opposites = opp; render();

  // Example sentences for words and short phrases
  const other = to === 'de' ? effectiveSource() : to;
  const lang = other === 'auto' || other === 'de' ? 'en' : other;
  const ex = await WB.examplesForLookup(german, text, S.analyzed, S.detected, lang);
  if (my !== run) return;
  S.examples = ex; render();
}

// ───────────── Rendering ─────────────
function render() {
  $('inTitle').textContent = WB.languageName(effectiveSource() === 'auto' ? 'auto' : effectiveSource()).toUpperCase();
  $('outTitle').textContent = WB.languageName(S.output ? outLang() : S.target).toUpperCase();
  $('clearX').hidden = !S.input;
  $('output').textContent = S.output || ' ';
  $('spin').hidden = !S.translating;
  document.querySelectorAll('[data-dict="in"],[data-copy="in"]').forEach((b) => { b.disabled = !S.input.trim(); });
  document.querySelectorAll('[data-dict="out"],[data-copy="out"]').forEach((b) => { b.disabled = !S.output; });
  const err = $('error'); err.hidden = !S.error; err.textContent = S.error ? '⚠ ' + S.error : '';
  renderAlternatives(); renderOpposites(); renderExamples(); renderGrammar(); renderSend(); renderFooter();
  requestResize();
}

function renderAlternatives() {
  const el = $('alternatives');
  el.hidden = !S.alternatives.length;
  if (!S.alternatives.length) { el.innerHTML = ''; return; }
  const groups = {};
  for (const a of S.alternatives) (groups[a.partOfSpeech] = groups[a.partOfSpeech] || []).push(a);
  el.innerHTML = '<div class="section-title">Other meanings</div>' + Object.keys(groups).sort().map((pos) =>
    `<div class="alt-row"><span class="pos">${esc(pos)}</span><span>${esc(groups[pos].map((a) =>
      outLang() === 'de' && ['der', 'die', 'das'].includes(a.article) ? a.article + ' ' + a.word : a.word).join(', '))}${
      (S.sourceMeanings[pos] || []).length ? `<div class="alt-own">${esc(S.sourceMeanings[pos].join(', '))}</div>` : ''}</span></div>`).join('');
}

function renderOpposites() {
  const el = $('opposites');
  el.hidden = !S.opposites.length;
  const link = (o) => `<button class="opp-word" data-word="${esc(o.word)}" title="Look up “${esc(o.word)}”">${
    o.gender ? `<span class="${artClass(o.gender)}">${WB.articleFor(o.gender)}</span> ` : ''}${esc(o.word)}</button>`;
  el.innerHTML = !S.opposites.length ? '' : '<div class="section-title">Gegenteil (opposite)</div>' + S.opposites.map((s) =>
    s.main.map((o) => `<div class="opp"><span class="muted">${esc(s.word)} ↔</span> ${link(o)}${o.english ? ` <span class="opp-en">${esc(o.english)}</span>` : ''}</div>`).join('') +
    (s.more.length ? `<div class="opp-more"><span class="muted">also:</span> ${s.more.map(link).join(' ')}</div>` : '')).join('');
  el.querySelectorAll('[data-word]').forEach((b) => b.addEventListener('click', () => lookUpGerman(b.dataset.word)));
}
/** Looks up a German word shown in the panel, e.g. an opposite that was clicked. */
function lookUpGerman(word) {
  if (S.target === 'de') { const eff = effectiveSource(); S.target = ['auto', 'de'].includes(eff) ? 'en' : eff; }
  S.source = 'de';   // not "auto": short words like "arm" would be taken for English
  api.storeSet('source', S.source); api.storeSet('target', S.target);
  fillPickers(); setInput(word);
}

function renderExamples() {
  const el = $('examples');
  el.hidden = !S.examples.length;
  if (!S.examples.length) { el.innerHTML = ''; return; }
  const bold = (ex) => ex.german.split(' ').map((tok) => {
    const bare = WB.util.trimPunct(tok).toLowerCase();
    return ex.matches.includes(bare) ? '<b>' + esc(tok) + '</b>' : esc(tok);
  }).join(' ');
  el.innerHTML = `<div class="section-title">${S.examples.length === 1 ? 'Example' : 'Examples'}</div>` +
    S.examples.map((ex) => `<div class="example"><div class="de">${bold(ex)}</div><div class="en">${esc(ex.translation)}</div></div>`).join('');
}

function visibleRows() {
  const seen = new Set();
  return S.analyzed.flatMap((w) => WB.visibleEntries(w, S.detected)).filter((e) => { const id = WB.entryId(e); if (seen.has(id)) return false; seen.add(id); return true; });
}

const englishVerbs = new Map();   // infinitive -> EnglishVerb (loaded on demand)
function englishFor(inf, then) {
  if (englishVerbs.has(inf)) return englishVerbs.get(inf);
  englishVerbs.set(inf, null);
  WB.englishVerb(inf).then((v) => { englishVerbs.set(inf, v); then(); });
  return null;
}

function renderGrammar() {
  const el = $('grammar');
  const rows = visibleRows();
  const fixes = S.analyzed.filter((w) => w.correctedFrom);
  el.hidden = !rows.length && !S.analyzing && !fixes.length;
  if (el.hidden) { el.innerHTML = ''; return; }
  let html = `<div class="section-title">German grammar${S.analyzing ? '<span class="spinner small"></span>' : ''}</div>`;
  for (const w of fixes) {
    html += `<div class="fix"><span class="warn">✎</span><span>“${esc(w.correctedFrom)}” not found. Did you mean <b>${esc(w.word)}</b>?</span>
      <button class="small" data-fix="${esc(w.correctedFrom)}|${esc(w.word)}">Fix</button></div>`;
  }
  rows.forEach((e, i) => {
    if (e.type === 'noun') {
      const arts = e.genders.map((g) => `<span class="${artClass(g)}">${WB.articleFor(g)}</span>`).join(' ');
      const pl = WB.nounPlural(e);
      html += `<div class="row"><span class="kind">Noun</span><div class="main"><div class="head">${arts} ${esc(e.lemma)}</div>
        ${pl && e.genders.join() !== 'pl' ? `<div class="sub">Plural: die ${esc(pl)}</div>` : ''}</div>
        <button class="small" data-cases="${i}">Cases</button></div>`;
    } else if (e.type === 'verb') {
      const d = S.detected.find((x) => x.verb.infinitive === e.infinitive);
      let tense = '';
      if (d) {
        const names = d.tenses.map((n) => (WB.NONFINITE[n] || WB.tenses(e).find((t) => t.name === n) || {}).english).filter(Boolean);
        const ev = englishFor(e.infinitive, render);
        tense = `<div style="margin-top:3px"><span class="pill">${esc(d.tenses.join(' or '))}</span><span class="sub">${esc(names.join(' / '))}</span></div>
          <div class="sub">${esc([d.form, d.persons.join(', '), d.note].filter(Boolean).join(' · '))}</div>
          ${ev ? `<div class="gloss">“${esc(WB.describe(d, ev))}”</div>` : ''}`;
      }
      html += `<div class="row"><span class="kind">Verb</span><div class="main"><div class="head">${esc(e.infinitive)}</div>
        <div class="sub">${esc(WB.principalParts(e))}</div>${tense}</div>
        <button class="small" data-tenses="${i}">Tenses</button></div>`;
      // The verb used as an adjective: der planende …, der geplante …, der zu planende …
      const forms = WB.adjectiveForms(e, englishFor(e.infinitive, render));
      if (forms.length) {
        html += `<div class="row"><span class="kind">as Adj.</span><div class="main">${forms.map((f) => `
          <div class="adj-form"><span class="adj">der <b>${esc(f.stem)}e</b> …</span> <span class="adj-name">${esc(f.name)}</span>
            <div class="gloss muted">“${esc(f.meaning)}”</div>${f.note ? `<div class="note-small">${esc(f.note)}</div>` : ''}</div>`).join('')}
          </div><button class="small" data-endings="${i}">Endings</button></div>`;
      }
    } else {
      html += `<div class="row"><span class="kind">Adj.</span><div class="main"><span class="head">${esc(e.positive)}</span>
        <span class="sub"> · ${esc(e.comparative)} · am ${esc(e.superlative)}</span></div></div>`;
    }
  });
  el.innerHTML = html;
  el.querySelectorAll('[data-fix]').forEach((b) => b.addEventListener('click', () => {
    const [wrong, right] = b.dataset.fix.split('|');
    setInput(S.input.split(wrong).join(right));
  }));
  el.querySelectorAll('[data-endings]').forEach((b) => b.addEventListener('click', () => openEndings(rows[+b.dataset.endings])));
  el.querySelectorAll('[data-cases]').forEach((b) => b.addEventListener('click', () => openCases(rows[+b.dataset.cases])));
  el.querySelectorAll('[data-tenses]').forEach((b) => b.addEventListener('click', () => {
    const v = rows[+b.dataset.tenses];
    const d = S.detected.find((x) => x.verb.infinitive === v.infinitive);
    openTenses(v, WB.tableTense(d));
  }));
}

// ───────────── Copy & dictionary buttons ─────────────
document.querySelectorAll('[data-copy]').forEach((b) => b.addEventListener('click', () => {
  api.copy(b.dataset.copy === 'in' ? S.input : S.output);
  const label = b.querySelector('span:last-child');
  label.textContent = 'Copied';
  setTimeout(() => { label.textContent = 'Copy'; }, 1200);
}));
document.querySelectorAll('[data-dict]').forEach((b) => b.addEventListener('click', () => {
  const which = b.dataset.dict;
  openDictionary(which === 'in' ? S.input.trim() : S.output, which === 'in' ? effectiveSource() : outLang());
}));

// ───────────── Detail pages ─────────────
function openPage(title, html) {
  $('pageTitle').textContent = title;
  $('pageBody').innerHTML = html;
  $('main').hidden = true; $('page').hidden = false;
  requestResize();
}
function closePage() { $('page').hidden = true; $('main').hidden = false; api.setWidth(440); requestResize(); input.focus(); }
$('back').addEventListener('click', closePage);

function openCases(n) {
  const g = n.genders[0] || 'n';
  const cell = (c, plural) => {
    const form = n.cases[c + ' ' + (plural ? 'Plural' : 'Singular')];
    return form ? `<span class="${artClass(plural ? 'pl' : g)}">${WB.caseArticle(g, c, plural)}</span> ${esc(form)}` : '<span class="muted">—</span>';
  };
  const rows = ['Nominativ', 'Genitiv', 'Dativ', 'Akkusativ'].map((c) =>
    `<tr><td class="label">${c}</td><td>${cell(c, false)}</td><td>${cell(c, true)}</td></tr>`).join('');
  openPage(WB.nounArticles(n).join('/') + ' ' + n.lemma,
    `<table><tr><th></th><th>Singular</th><th>Plural</th></tr>${rows}</table>
     <div class="note">Nominativ = subject · Akkusativ = direct object · Dativ = indirect object · Genitiv = possession</div>`);
}

function openEndings(v, formIndex = 0, typeIndex = 0) {
  const forms = WB.adjectiveForms(v, englishVerbs.get(v.infinitive) || null);
  if (!forms.length) return;
  const f = forms[Math.min(formIndex, forms.length - 1)];
  const t = WB.adjectiveEndings[typeIndex];
  const genders = ['m', 'f', 'n', 'pl'];
  const tabs = (items, current, attr) => '<div class="tabs">' + items.map((label, i) =>
    `<button class="${i === current ? 'on' : ''}" ${attr}="${i}">${esc(label)}</button>`).join('') + '</div>';
  const rows = t.rows.map(([c, cells]) => `<tr><td class="label" title="${c}">${c.slice(0, 3)}.</td>${cells.map(([art, end], i) =>
    `<td>${art ? `<span class="${artClass(genders[i])}">${art}</span> ` : ''}<b>${esc(f.stem)}</b><b class="ending">${end}</b></td>`).join('')}</tr>`).join('');
  openPage(v.infinitive + ' as an adjective',
    tabs(forms.map((x) => x.name), formIndex, 'data-f') + tabs(WB.adjectiveEndings.map((x) => x.title), typeIndex, 'data-a') +
    `<table class="endings"><tr><th></th><th>masculine</th><th>feminine</th><th>neuter</th><th>plural</th></tr>${rows}</table>
     <div class="note">The ending (orange) is the same as for any adjective: it depends on the article, the case and the noun's gender.</div>`);
  // Make the panel wide enough for the table (long verbs like "anzufangenden" need it).
  const table = $('pageBody').querySelector('table.endings');
  api.setWidth(table.scrollWidth + 30);
  $('pageBody').querySelectorAll('[data-f]').forEach((b) => b.addEventListener('click', () => openEndings(v, +b.dataset.f, typeIndex)));
  $('pageBody').querySelectorAll('[data-a]').forEach((b) => b.addEventListener('click', () => openEndings(v, formIndex, +b.dataset.a)));
}

function openTenses(v, initial) {
  const tenses = WB.tenses(v);
  let selected = tenses.some((t) => t.name === initial) ? initial : 'Präsens';
  const alt = WB.verbAltAuxiliary(v);
  const draw = () => {
    const t = tenses.find((x) => x.name === selected);
    const ev = englishFor(v.infinitive, () => { if (!$('page').hidden) draw(); });
    const list = tenses.map((x) => `<button class="${x.name === selected ? 'on' : ''}" data-t="${esc(x.name)}">${esc(x.name)}<span class="en">${esc(x.english)}</span></button>`).join('');
    const table = t.rows.map((r) => `<tr><td class="label">${esc(r.pronoun)}</td><td><b>${esc(r.form)}</b></td></tr>`).join('');
    const english = ev ? `<div class="section-title" style="margin-top:12px">English</div><div class="gloss" style="font-style:italic">${esc(WB.gloss(t.name, ev, v.infinitive))}</div>`
      : englishVerbs.has(v.infinitive) && englishVerbs.get(v.infinitive) === null ? '<span class="spinner small"></span>' : '';
    openPage(v.infinitive + '  ·  Hilfsverb: ' + WB.verbAuxiliary(v) + (alt ? ' / ' + alt : ''),
      `<div class="conj"><div class="tense-list">${list}</div><div><div style="font-weight:600;margin-bottom:6px">${esc(t.name)}</div>
       <table>${table}</table>${english}</div></div>
       <div class="note">Principal parts from Wiktionary; other forms are generated by rule.</div>`);
    $('pageBody').querySelectorAll('[data-t]').forEach((b) => b.addEventListener('click', () => { selected = b.dataset.t; draw(); }));
  };
  draw();
}

async function openDictionary(text, language) {
  const word = language === 'de' ? WB.germanHeadword(text) : text;
  const links = WB.webLinks(word, language).map(([name, url]) => `<button class="link" data-url="${esc(url)}">${esc(name)}</button>`).join('');
  const wire = () => $('pageBody').querySelectorAll('[data-url]').forEach((b) => b.addEventListener('click', () => api.open(b.dataset.url)));
  openPage(word, '<span class="spinner"></span><div class="links">' + links + '</div>'); wire();
  const r = await WB.dictionary(word, language);
  if ($('page').hidden || $('pageTitle').textContent !== word) return;
  let html = '';
  if (!r.senses.length && !r.synonyms.length && !r.antonyms.length) {
    html = '<div class="muted">No dictionary entry found. Try a single word, or open a web dictionary below.</div>';
  } else {
    if (r.senses.length) html += '<div class="section-title">Definitions</div>' + r.senses.slice(0, 14).map((s) =>
      `<div class="def">${esc(s.definition)} <span class="pos">${esc(s.partOfSpeech)}</span>${s.example ? `<div class="ex">“${esc(s.example)}”</div>` : ''}</div>`).join('');
    if (r.synonyms.length) html += '<div class="section-title" style="margin-top:10px">Synonyms</div><div>' + esc(r.synonyms.slice(0, 30).join(', ')) + '</div>';
    if (r.antonyms.length) html += '<div class="section-title" style="margin-top:10px">Antonyms</div><div>' + esc(r.antonyms.slice(0, 20).join(', ')) + '</div>';
  }
  openPage(word, html + '<div class="links">' + links + '</div>'); wire();
}

// ───────────── Google Sheet ─────────────
const canSend = () => !!S.output && !S.translating && !S.analyzing && !!S.translatedText && S.translatedText === S.input.trim();
const isSent = () => S.sentSearch && S.sentSearch === S.translatedText;

function renderSend() {
  const b = $('send');
  b.disabled = !canSend() || isSent() || S.sheetStatus === 'saving';
  b.classList.toggle('sent', !!isSent());
  b.textContent = S.sheetStatus === 'saving' ? 'Sending…' : isSent() ? '✓ Sent to Google Sheet' : '▦ Send to Google Sheet';
}

function sheetSettings() {
  return { url: (api.storeGet('sheetURL') || '').trim(), token: api.storeGet('sheetToken') || '' };
}

async function flushSheetQueue() {
  const { url, token } = sheetSettings();
  if (!/^https:\/\//.test(url)) return { kind: 'notSetUp' };
  const pending = api.storeGet('sheetQueue') || [];
  if (!pending.length) return { kind: 'saved', sheet: '' };
  try {
    const r = await WB.postToSheet(url, token, pending);
    if (r.ok) {
      const now = api.storeGet('sheetQueue') || [];
      api.storeSet('sheetQueue', now.slice(pending.length));
      return { kind: 'saved', sheet: r.sheet || '' };
    }
    return { kind: 'error', message: r.error || 'Sheet refused the entry' };
  } catch (e) {
    return { kind: 'queued', count: pending.length };
  }
}

async function sendToSheet() {
  if (!canSend() || isSent()) return;
  const entry = WB.sheetEntry({ search: S.translatedText, fromLang: effectiveSource(), translation: S.output, toLang: outLang(),
    german: germanText() || '', analyzed: S.analyzed, detected: S.detected });
  const q = (api.storeGet('sheetQueue') || []).concat([entry]).slice(-500);
  api.storeSet('sheetQueue', q);
  S.sheetStatus = 'saving'; render();
  const status = await flushSheetQueue();
  S.sheetStatus = status;
  if (status.kind === 'saved' && S.translatedText === entry.search) S.sentSearch = entry.search;
  render();
}
$('send').addEventListener('click', sendToSheet);

function statusLabel(s) {
  switch (s.kind) {
    case 'notSetUp': return 'Google Sheet not set up – click ⚙';
    case 'saved': return s.sheet ? 'Saved to “' + s.sheet + '”' : 'Saved to sheet';
    case 'queued': return 'Offline: ' + s.count + ' waiting to save';
    case 'error': return s.message;
    default: return '';
  }
}

// ───────────── Footer: status, update, word of the day, settings, quit ─────────────
let updateInfo = api.updateState();
api.on('update:state', (u) => { updateInfo = u; renderFooter(); if (!$('page').hidden && $('pageTitle').textContent === 'Settings') renderSettingsUpdate(); requestResize(); });

function renderFooter() {
  const st = $('status');
  const s = S.sheetStatus && S.sheetStatus !== 'saving' ? S.sheetStatus : null;
  st.textContent = s ? statusLabel(s) : 'Ctrl+Alt+W to open · Esc to close';
  st.title = st.textContent;
  st.classList.toggle('problem', !!s && s.kind !== 'saved');
  const ub = $('updateBtn');
  ub.hidden = !['available', 'downloading'].includes(updateInfo.state);
  ub.textContent = updateInfo.state === 'downloading' ? 'Updating…' : '⬇ Update to ' + updateInfo.version;
  ub.disabled = updateInfo.state === 'downloading';
}
$('updateBtn').addEventListener('click', () => api.installUpdate());
$('dailyBtn').addEventListener('click', () => api.showDaily());
$('quitBtn').addEventListener('click', () => api.quit());
$('settingsBtn').addEventListener('click', openSettings);

function openSettings() {
  const info = api.info();
  const link = (api.storeGet('sheetLink') || '').trim();
  openPage('Settings', `
    <div class="section-title">Google Sheet connection</div>
    <div class="muted">Lookups are added only when you click “Send to Google Sheet” (Ctrl+S). Setup steps are in the README on GitHub.</div>
    <label class="field">Web app URL</label><input type="text" id="sUrl" placeholder="https://script.google.com/macros/s/…/exec" value="${esc(api.storeGet('sheetURL') || '')}">
    <label class="field">Secret token (same as TOKEN in the script)</label><input type="password" id="sToken" value="${esc(api.storeGet('sheetToken') || '')}">
    <label class="field">Spreadsheet link (optional, for “Open sheet”; filled in by Test connection)</label><input type="text" id="sLink" placeholder="https://docs.google.com/spreadsheets/d/…" value="${esc(link)}">
    <div style="display:flex;gap:10px;align-items:center;margin-top:10px">
      <button class="small" id="sTest">Test connection</button>
      <button class="link" id="sOpen" ${/^https:\/\//.test(link) ? '' : 'hidden'}>Open sheet</button>
    </div>
    <div id="sResult"></div>
    <div class="hr"></div>
    <div class="section-title">WortBar</div>
    ${info.platform === 'win32' ? `<label class="check"><input type="checkbox" id="sLogin" ${info.openAtLogin ? 'checked' : ''}> Start with Windows (shows the word of the day each morning)</label>` : ''}
    <div class="muted" style="margin-top:6px">Open WortBar from anywhere with <b>Ctrl+Alt+W</b>, or click the book icon next to the clock.</div>
    <div class="hr"></div>
    <div id="sUpdate"></div>`);
  const save = () => {
    api.storeSet('sheetURL', $('sUrl').value.trim()); api.storeSet('sheetToken', $('sToken').value);
    api.storeSet('sheetLink', $('sLink').value.trim());
    $('sOpen').hidden = !/^https:\/\//.test($('sLink').value.trim());
  };
  ['sUrl', 'sToken', 'sLink'].forEach((id) => $(id).addEventListener('change', save));
  $('sOpen').addEventListener('click', () => api.open($('sLink').value.trim()));
  if ($('sLogin')) $('sLogin').addEventListener('change', (e) => api.setOpenAtLogin(e.target.checked));
  $('sTest').addEventListener('click', async () => {
    save();
    const url = $('sUrl').value.trim();
    const out = $('sResult');
    if (!/^https:\/\//.test(url)) { out.className = 'result-bad'; out.textContent = 'Paste the web app URL (https://script.google.com/…/exec)'; requestResize(); return; }
    $('sTest').textContent = 'Testing…'; $('sTest').disabled = true;
    let r;
    try { r = await WB.postToSheet(url, $('sToken').value, []); } catch (e) { r = { ok: false, error: 'Couldn\'t reach the script. Check the URL and that access is set to “Anyone”.' }; }
    $('sTest').textContent = 'Test connection'; $('sTest').disabled = false;
    if (r.ok && r.url && r.url.startsWith('https://docs.google.com/')) { $('sLink').value = r.url; save(); }
    out.className = r.ok ? 'result-ok' : 'result-bad';
    out.textContent = r.ok ? '✓ Connected: saving to “' + (r.sheet || 'your sheet') + '”' : '✕ ' + (r.error || 'Unknown error');
    requestResize();
    if (r.ok) { const st = await flushSheetQueue(); if (st.kind !== 'saved') { S.sheetStatus = st; renderFooter(); } }
  });
  renderSettingsUpdate();
}

function renderSettingsUpdate() {
  const el = $('sUpdate');
  if (!el) return;
  const info = api.info();
  const text = { idle: 'Updates come from github.com/' + info.repo, checking: 'Checking GitHub…', upToDate: 'You have the latest version.',
    available: 'Version ' + updateInfo.version + ' is available.', downloading: 'Downloading and installing…', failed: updateInfo.message }[updateInfo.state] || '';
  const button = updateInfo.state === 'available' ? '<button class="small" id="uGo">Update to ' + esc(updateInfo.version) + '</button>'
    : ['checking', 'downloading'].includes(updateInfo.state) ? '<span class="spinner"></span>' : '<button class="small" id="uCheck">Check for updates</button>';
  el.innerHTML = `<div style="display:flex;align-items:center;gap:10px"><div style="flex:1"><b>WortBar ${esc(info.version)}</b>
    <div class="${updateInfo.state === 'failed' ? 'result-bad' : 'muted'}">${esc(text)}</div></div>${button}</div>
    ${updateInfo.state === 'failed' ? `<button class="link" id="uPage">Open the GitHub releases page</button>` : ''}`;
  if ($('uGo')) $('uGo').addEventListener('click', () => api.installUpdate());
  if ($('uCheck')) $('uCheck').addEventListener('click', () => api.checkForUpdate());
  if ($('uPage')) $('uPage').addEventListener('click', () => api.open('https://github.com/' + info.repo + '/releases'));
}

// ───────────── Window size follows the content ─────────────
let resizeQueued = false;
function requestResize() {
  if (resizeQueued) return;
  resizeQueued = true;
  requestAnimationFrame(() => { resizeQueued = false; api.resize($('app').offsetHeight); });
}
new ResizeObserver(requestResize).observe($('app'));

// ───────────── Keyboard ─────────────
document.addEventListener('keydown', (e) => {
  if (e.key === 'Escape') { e.preventDefault(); if (!$('page').hidden) closePage(); else api.hide(); }
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 's') { e.preventDefault(); sendToSheet(); }
});

// ───────────── Messages from the main process ─────────────
api.on('panel:shown', () => { if ($('page').hidden) { input.focus(); input.select(); } requestResize(); });
api.on('panel:lookup', (text) => { closePage(); setInput(text); input.focus(); });
api.on('panel:open', (what) => { if (what === 'settings') openSettings(); });

// Testing aid: look something up, optionally open a page, then tell the main process to take a picture.
api.on('snapshot:run', async (text, view) => {
  setInput(text);
  const idle = () => S.translatedText === text.trim() && !S.translating && !S.analyzing;
  for (let i = 0; i < 120 && !idle(); i++) await new Promise((r) => setTimeout(r, 250));
  await new Promise((r) => setTimeout(r, 3500));   // examples load last
  const rows = visibleRows();
  if (view === 'tenses') { const v = rows.find((e) => e.type === 'verb'); const d = v && S.detected.find((x) => x.verb.infinitive === v.infinitive); if (v) openTenses(v, WB.tableTense(d)); }
  if (view === 'endings') { const v = rows.find((e) => e.type === 'verb'); if (v) { await WB.englishVerb(v.infinitive); openEndings(v); } }
  if (view === 'cases') { const n = rows.find((e) => e.type === 'noun'); if (n) openCases(n); }
  if (view === 'dictionary') { openDictionary(S.output, outLang()); }
  if (view === 'settings') openSettings();
  await new Promise((r) => setTimeout(r, view === 'main' ? 300 : 2500));
  requestResize();
  await new Promise((r) => setTimeout(r, 300));
  api.snapshotReady();
});

fillPickers();
render();
input.focus();
