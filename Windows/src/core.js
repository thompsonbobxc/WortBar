// WortBar core: translation, German grammar from Wiktionary, conjugation, tense detection,
// English glosses, dictionary, example sentences and Google Sheet logging.
// A JavaScript port of the macOS app's Swift code. Runs in the app window and in Node (tests).
// Networking goes through WB.http, which the host sets up (Electron main process or Node fetch).
(function (root) {
  'use strict';
  const WB = {};

  // ───────────────────────── Utilities ─────────────────────────

  const uniq = (arr) => [...new Set(arr)];
  const capFirst = (s) => (s ? s[0].toUpperCase() + s.slice(1) : s);
  const isLower = (s) => !!s && s[0] === s[0].toLowerCase() && s[0] !== s[0].toUpperCase();
  const isUpper = (s) => !!s && s[0] === s[0].toUpperCase() && s[0] !== s[0].toLowerCase();
  const letterTokens = (text) => text.split(/[^\p{L}]+/u).filter(Boolean);
  const trimPunct = (s) => s.replace(/^[\p{P}\s]+|[\p{P}\s]+$/gu, '');
  const words = (s) => s.trim().split(/\s+/).filter(Boolean);
  const url = (base, params) => base + '?' + params.map(([k, v]) => encodeURIComponent(k) + '=' + encodeURIComponent(v)).join('&');
  WB.util = { uniq, capFirst, letterTokens, trimPunct, words, url };

  WB.http = {
    // Replaced by the host. Returns the response body as text; throws on network or HTTP errors.
    async getText(u) { throw new Error('WB.http.getText not configured: ' + u); },
    // POST; returns { status, url, text } (follows redirects).
    async post(u, body, contentType) { throw new Error('WB.http.post not configured'); },
  };
  async function getJSON(u) { return JSON.parse(await WB.http.getText(u)); }

  // ───────────────────────── Languages ─────────────────────────

  WB.languages = [
    ['en', 'English'], ['de', 'German'], ['fr', 'French'], ['es', 'Spanish'], ['it', 'Italian'],
    ['pt', 'Portuguese'], ['nl', 'Dutch'], ['pl', 'Polish'], ['sv', 'Swedish'], ['da', 'Danish'],
    ['tr', 'Turkish'], ['ru', 'Russian'], ['uk', 'Ukrainian'], ['ja', 'Japanese'], ['zh-CN', 'Chinese'],
  ].map(([code, name]) => ({ code, name }));
  WB.languageName = (code) => (code === 'auto' ? 'Detect language' : (WB.languages.find((l) => l.code === code) || {}).name || code);

  // ───────────────────────── Translation ─────────────────────────

  // Google's main endpoint first; if it refuses (it rate-limits busy machines), Google's second endpoint
  // (no "other meanings"), then MyMemory.
  WB.translate = async function (text, source, target) {
    try { return await google(text, source, target); } catch (e) { /* next */ }
    try { return await googleSimple(text, source, target); } catch (e) { /* next */ }
    return await myMemory(text, source, target);
  };

  /** Google's dictionary-extension endpoint: [["text","de"]] with sl=auto, ["text"] otherwise. */
  async function googleSimple(text, sl, tl) {
    const r = await getJSON(url('https://clients5.google.com/translate_a/t', [['client', 'dict-chrome-ex'], ['sl', sl], ['tl', tl], ['q', text]]));
    const first = Array.isArray(r) ? r[0] : null;
    const translated = Array.isArray(first) ? first[0] : first;
    const detected = Array.isArray(first) && typeof first[1] === 'string' ? first[1] : sl;
    const clean = WB.cleanTranslation(typeof translated === 'string' ? translated : '');
    if (!clean) throw new Error('empty translation');
    return { text: clean, detectedSource: detected, alternatives: [] };
  }

  /** Strips HTML tags/entities and extra spaces; null if nothing readable is left ("." or "<mat-icon></mat-icon>"). */
  WB.cleanTranslation = function (raw) {
    const s = raw.replace(/<[^>]+>/g, ' ')
      .replace(/&amp;/g, '&').replace(/&quot;/g, '"').replace(/&#39;/g, "'").replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&nbsp;/g, ' ')
      .replace(/\s+/g, ' ').trim();
    return /\p{L}/u.test(s) ? s : null;
  };

  /** Rejects memory entries clearly from another sentence: a short lookup coming back long, or a word ending in ".". */
  function plausible(t, source) {
    const bare = (s) => trimPunct(s.toLowerCase());
    if (bare(t) === bare(source)) return false; // just echoes the German back
    const n = words(source).length, m = words(t).length;
    if (n <= 2 && (m > n + 3 || t.endsWith('.'))) return false;
    return m <= n * 3 + 3;
  }

  async function google(text, sl, tl) {
    const r = await getJSON(url('https://translate.googleapis.com/translate_a/single', [
      ['client', 'gtx'], ['sl', sl], ['tl', tl], ['dt', 't'], ['dt', 'bd'], ['dj', '1'], ['q', text],
    ]));
    const translated = (r.sentences || []).map((s) => s.trans || '').join('');
    if (!translated) throw new Error('empty translation');
    const alternatives = [];
    for (const d of r.dict || []) {
      for (const e of (d.entry || []).slice(0, 5)) {
        alternatives.push({ partOfSpeech: d.pos, word: e.word, article: e.previous_word || null,
          backTranslations: (e.reverse_translation || []).slice(0, 4) });
      }
    }
    // Source-language words behind each translation: verb: set -> [setzen, einstellen, …], adjust -> […]
    const reverse = (r.dict || []).map((d) => ({ partOfSpeech: d.pos, lists: (d.entry || []).slice(0, 12).map((e) => e.reverse_translation || []) }));
    return { text: translated, detectedSource: r.src || sl, alternatives, reverse };
  }

  async function myMemory(text, sl, tl) {
    // MyMemory has no auto-detect; assume English when "auto" (or German if translating into English).
    const src = sl === 'auto' ? (tl === 'en' ? 'de' : 'en') : sl;
    const r = await getJSON(url('https://api.mymemory.translated.net/get', [['q', text], ['langpair', src + '|' + tl]]));
    // Its top answer comes from a shared translation memory and is sometimes junk; take the first readable one.
    const candidates = [r.responseData.translatedText, ...(r.matches || []).slice().sort((a, b) => (b.match || 0) - (a.match || 0)).map((m) => m.translation)];
    const best = candidates.map((c) => WB.cleanTranslation(String(c || ''))).find((c) => c && plausible(c, text));
    if (!best) throw new Error('no usable translation');
    return { text: best, detectedSource: src, alternatives: [] };
  }

  // ───────────────────────── Nouns, verbs, adjectives ─────────────────────────

  const ARTICLE = { m: 'der', f: 'die', n: 'das' };
  WB.articleFor = (g) => ARTICLE[g] || 'die';
  WB.caseArticle = function (gender, c, plural) {
    if (plural || gender === 'pl') return { Nominativ: 'die', Genitiv: 'der', Dativ: 'den', Akkusativ: 'die' }[c] || '';
    const t = {
      m: { Nominativ: 'der', Genitiv: 'des', Dativ: 'dem', Akkusativ: 'den' },
      f: { Nominativ: 'die', Genitiv: 'der', Dativ: 'der', Akkusativ: 'die' },
      n: { Nominativ: 'das', Genitiv: 'des', Dativ: 'dem', Akkusativ: 'das' },
    };
    return (t[gender] || {})[c] || '';
  };

  // Entries: { type: 'noun', lemma, genders, cases } | { type: 'verb', infinitive, forms } | { type: 'adjective', positive, comparative, superlative }
  WB.entryId = function (e) {
    if (e.type === 'noun') return 'n:' + e.lemma + e.genders.join('');
    if (e.type === 'verb') return 'v:' + e.infinitive;
    return 'a:' + e.positive;
  };
  WB.nounArticles = (n) => n.genders.map(WB.articleFor);
  WB.nounPlural = (n) => n.cases['Nominativ Plural'] || null;
  WB.verbAuxiliary = (v) => (v.forms['Hilfsverb'] || 'haben').split(/[, ]/)[0] || 'haben';
  WB.verbAltAuxiliary = (v) => v.forms['Hilfsverb*'] || null;
  WB.verbParticiple = (v) => v.forms['Partizip II'] || '';
  WB.principalParts = function (v) {
    const pret = v.forms['Präteritum_ich'] || '?';
    return pret + ' · ' + (WB.verbAuxiliary(v) === 'sein' ? 'ist' : 'hat') + ' ' + WB.verbParticiple(v);
  };
  WB.baseForm = function (e) {
    if (!e) return null;
    return e.type === 'noun' ? e.lemma : e.type === 'verb' ? e.infinitive : e.positive;
  };

  // ───────────────────────── Wikitext parsing ─────────────────────────

  const WikiParse = {
    germanSection(text) {
      const out = [];
      let inGerman = false;
      for (const line of text.split('\n')) {
        if (line.startsWith('== ') || (line.startsWith('==') && !line.startsWith('==='))) {
          inGerman = line.includes('{{Sprache|Deutsch}}');
        }
        if (inGerman) out.push(line);
      }
      return out.join('\n');
    },

    templates(name, text) {
      const results = [];
      let from = 0;
      for (;;) {
        const start = text.indexOf('{{' + name, from);
        if (start < 0) break;
        let depth = 0, i = start, end = text.length;
        while (i < text.length) {
          if (text.startsWith('{{', i)) { depth++; i += 2; continue; }
          if (text.startsWith('}}', i)) { depth--; i += 2; if (depth === 0) { end = i; break; } continue; }
          i++;
        }
        const body = text.slice(start, end);
        const params = {};
        for (const line of body.split('\n')) {
          if (!line.startsWith('|')) continue;
          const kv = line.slice(1);
          const eq = kv.indexOf('=');
          if (eq < 0) continue;
          const key = kv.slice(0, eq).trim();
          if (!(key in params)) params[key] = WikiParse.clean(kv.slice(eq + 1));
        }
        results.push(params);
        from = end;
      }
      return results;
    },

    grammarEntries(section, title) {
      const out = [];
      for (const p of WikiParse.templates('Deutsch Substantiv Übersicht', section)) {
        let genders = [];
        for (const key of ['Genus', 'Genus 1', 'Genus 2', 'Genus 3']) {
          const g = (p[key] || '').toLowerCase();
          if (g) genders.push(['m', 'f', 'n'].includes(g) ? g : 'pl');
        }
        if (!genders.length) genders = ['pl'];   // Pluraletantum like "Leute"
        const cases = {};
        for (const c of ['Nominativ', 'Genitiv', 'Dativ', 'Akkusativ']) {
          for (const n of ['Singular', 'Plural']) {
            const key = c + ' ' + n;
            const v = p[key] !== undefined ? p[key] : p[key + ' 1'];
            if (v && v !== '—') cases[key] = v;
          }
        }
        const lemma = cases['Nominativ Singular'] || cases['Nominativ Plural'] || title;
        out.push({ type: 'noun', lemma, genders, cases });
      }
      for (const p of WikiParse.templates('Deutsch Verb Übersicht', section)) {
        if (p['Präsens_ich'] !== undefined) out.push({ type: 'verb', infinitive: title, forms: Object.assign({}, p, { _transitivity: WikiParse.transitivity(section) }) });
      }
      for (const p of WikiParse.templates('Deutsch Adjektiv Übersicht', section)) {
        if (p['Positiv']) out.push({ type: 'adjective', positive: p['Positiv'], comparative: p['Komparativ'] || '—', superlative: p['Superlativ'] || '—' });
      }
      return out;
    },

    // "trans", "intrans" or "" from the labels on the verb's meanings ({{K|trans.}}, {{K|intrans.}}).
    transitivity(section) {
      const senses = WikiParse.block('Bedeutungen', section).join('\n');
      const intrans = senses.split('intrans.').length - 1;
      const trans = senses.split('trans.').length - 1 - intrans;
      return trans > 0 ? 'trans' : intrans > 0 ? 'intrans' : '';
    },

    baseFormReferences(section) {
      return [...section.matchAll(/\{\{Grundformverweis[^|}]*\|([^|}#]+)/g)].map((m) => m[1].trim());
    },

    partsOfSpeech(section) {
      return [...section.matchAll(/\{\{Wortart\|([^|}]+)/g)].map((m) => m[1]);
    },

    block(name, section) {
      const lines = [];
      let collecting = false;
      for (const line of section.split('\n')) {
        if (line.trim() === '{{' + name + '}}') { collecting = true; continue; }
        if (collecting) {
          if (line.startsWith(':')) lines.push(line.replace(/^:+/, ''));
          else collecting = false;
        }
      }
      return lines;
    },

    links(line) {
      const stripped = line.replace(/<ref[^>]*\/>|<ref[^>]*>.*?<\/ref>/g, '');
      return [...stripped.matchAll(/\[\[([^\]|#]+)(?:\|[^\]]*)?\]\]/g)].map((m) => m[1]).filter((s) => !s.includes(':'));
    },

    clean(s) {
      let t = s;
      t = t.replace(/<ref[^>]*\/>/g, '');
      t = t.replace(/<ref[^>]*>.*?<\/ref>/g, '');
      t = t.replace(/<[^>]+>/g, '');
      t = t.replace(/\{\{K\|([^}]*)\}\}/g, '($1)');
      t = t.replace(/\{\{(ugs|scherzh|veraltet|übertr|reg|fachspr)\.?\}\}/g, '($1.)');
      t = t.replace(/\{\{[^{}]*\}\}/g, '');
      t = t.replace(/\[\[[^\]|]*\|([^\]]*)\]\]/g, '$1');
      t = t.replace(/\[\[([^\]]*)\]\]/g, '$1');
      t = t.split("'''").join('').split("''").join('');
      t = t.split('|').join(', ');
      t = t.replace(/\s+/g, ' ');
      return t.trim();
    },
  };
  WB.WikiParse = WikiParse;

  // ───────────────────────── Wiktionary lookups ─────────────────────────

  const wikiCache = new Map();   // title -> Promise<string|null>

  // Wikimedia asks clients not to flood its API: at most 2 requests at a time, and
  // when it answers "too many requests" (429), wait and try again.
  let wikiActive = 0;
  const wikiWaiting = [];
  async function wikiGet(u, raw = false) {
    if (wikiActive >= 2) await new Promise((r) => wikiWaiting.push(r));
    wikiActive++;
    try {
      for (let attempt = 0; ; attempt++) {
        try {
          const text = await WB.http.getText(u);
          return raw ? text : JSON.parse(text);
        } catch (e) {
          if (attempt >= 3 || !/\b(429|503)\b/.test(String(e.message))) throw e;
          await new Promise((r) => setTimeout(r, 1500 * (attempt + 1)));
        }
      }
    } finally {
      wikiActive--;
      const next = wikiWaiting.shift();
      if (next) next();
    }
  }

  const Wiktionary = {
    // The page's raw wikitext. Uses the page cache (index.php?action=raw), not the API, because
    // the API rate-limits busy users quickly while cached pages are served freely.
    wikitext(title, followRedirect = true) {
      if (wikiCache.has(title)) return wikiCache.get(title);
      const p = (async () => {
        try {
          const text = await wikiGet(url('https://de.wiktionary.org/w/index.php', [['title', title], ['action', 'raw']]), true);
          const redirect = /^#(?:REDIRECT|WEITERLEITUNG)\s*\[\[([^\]|#]+)/i.exec(text);
          if (redirect) return followRedirect ? Wiktionary.wikitext(redirect[1].trim(), false) : null;
          return text || null;
        } catch (e) {
          if (/\b404\b/.test(String(e.message))) return null;   // no such page
          wikiCache.delete(title);   // network error: try again next time
          return null;
        }
      })();
      wikiCache.set(title, p);
      return p;
    },

    async entries(rawWord) {
      const word = trimPunct(rawWord);
      if (!word) return [];
      const titles = uniq([word, capFirst(word), word.toLowerCase()]);
      let results = [];
      const lemmasToFollow = [];
      const participleOf = [];
      for (const t of titles) {
        const text = await Wiktionary.wikitext(t);
        if (!text) continue;
        const section = WikiParse.germanSection(text);
        const found = WikiParse.grammarEntries(section, t);
        results.push(...found);
        if (!found.length) lemmasToFollow.push(...WikiParse.baseFormReferences(section));
        // Participles like "geplant" are often also listed as adjectives; still find their verb.
        else if (WikiParse.partsOfSpeech(section).includes('Partizip II')) participleOf.push(...WikiParse.baseFormReferences(section));
      }
      // Inflected form (e.g. "ging", "Häuser") -> follow to its dictionary form.
      if (!results.length) {
        for (const lemma of uniq(lemmasToFollow).slice(0, 3)) {
          const text = await Wiktionary.wikitext(lemma);
          if (text) results.push(...WikiParse.grammarEntries(WikiParse.germanSection(text), lemma));
        }
      }
      for (const lemma of uniq(participleOf).slice(0, 2)) {
        const text = await Wiktionary.wikitext(lemma);
        if (text) results.push(...WikiParse.grammarEntries(WikiParse.germanSection(text), lemma).filter((e) => e.type === 'verb'));
      }
      // Drop nominalised infinitives ("das Arbeiten") when the word was typed lower-case as a verb.
      const verbs = new Set(results.filter((e) => e.type === 'verb').map((v) => v.infinitive.toLowerCase()));
      if (isLower(word)) results = results.filter((e) => !(e.type === 'noun' && verbs.has(e.lemma.toLowerCase())));
      const seen = new Set();
      return results.filter((e) => { const id = WB.entryId(e); if (seen.has(id)) return false; seen.add(id); return true; });
    },

    async spellingSuggestion(word) {
      try {
        const json = await wikiGet(url('https://de.wiktionary.org/w/api.php', [
          ['action', 'opensearch'], ['search', word], ['profile', 'fuzzy'], ['limit', '5'], ['format', 'json'],
        ]));
        const w = word.toLowerCase();
        const titles = json[1] || [];
        // The word does have a page; it only looked missing because a request failed.
        if (titles.some((t) => t.toLowerCase() === w)) return null;
        return titles.find((t) => !t.includes(' ') && editDistance(t.toLowerCase(), w) <= 2) || null;
      } catch (e) { return null; }
    },

    async analyze(word) {
      const found = await Wiktionary.entries(word);
      if (found.length) return { word, entries: found, correctedFrom: null };
      // Only suggest a correction when no page exists at all.
      for (const t of [word, capFirst(word), word.toLowerCase()]) {
        if (await Wiktionary.wikitext(t)) return { word, entries: [], correctedFrom: null };
      }
      const fix = await Wiktionary.spellingSuggestion(word);
      if (!fix) return { word, entries: [], correctedFrom: null };
      return { word: fix, entries: await Wiktionary.entries(fix), correctedFrom: word };
    },

    async resolveSeparableVerbs(analyzed, text) {
      const tokens = letterTokens(text.toLowerCase());
      const particle = tokens[tokens.length - 1];
      if (tokens.length < 2 || !SEPARABLE.has(particle)) return analyzed;
      const out = analyzed.slice();
      for (let i = 0; i < analyzed.length; i++) {
        const w = analyzed[i];
        const token = w.word.toLowerCase();
        if (token === particle) continue;
        const replaced = [];
        let changed = false;
        for (const e of w.entries) {
          if (e.type === 'verb' && !e.infinitive.startsWith(particle) &&
              token !== e.infinitive.toLowerCase() && token !== WB.verbParticiple(e).toLowerCase()) {
            const full = await Wiktionary.entries(particle + e.infinitive);
            const sep = full.find((x) => x.type === 'verb');
            if (sep) { replaced.push(sep); changed = true; continue; }
          }
          replaced.push(e);
        }
        if (changed) out[i] = { word: w.word, entries: replaced, correctedFrom: w.correctedFrom };
      }
      return out;
    },

    async dictionary(word) {
      const result = { senses: [], synonyms: [], antonyms: [] };
      for (const t of uniq([word, capFirst(word), word.toLowerCase()])) {
        const text = await Wiktionary.wikitext(t);
        if (!text) continue;
        const section = WikiParse.germanSection(text);
        const pos = WikiParse.partsOfSpeech(section)[0] || '';
        for (const line of WikiParse.block('Bedeutungen', section)) {
          const clean = WikiParse.clean(line);
          if (clean) result.senses.push({ partOfSpeech: t + ' · ' + pos, definition: clean, example: null });
        }
        result.synonyms.push(...WikiParse.block('Synonyme', section).flatMap(WikiParse.links));
        result.antonyms.push(...WikiParse.block('Gegenwörter', section).flatMap(WikiParse.links));
      }
      result.synonyms = uniq(result.synonyms);
      result.antonyms = uniq(result.antonyms);
      return result;
    },
  };
  WB.Wiktionary = Wiktionary;

  const SEPARABLE = new Set(['ab', 'an', 'auf', 'aus', 'bei', 'ein', 'fest', 'fort', 'her', 'heim', 'hin', 'los', 'mit',
    'nach', 'vor', 'weg', 'weiter', 'zu', 'zurück', 'zusammen', 'statt', 'um', 'kennen']);

  function editDistance(a, b) {
    a = [...a]; b = [...b];
    if (!a.length) return b.length;
    let row = Array.from({ length: b.length + 1 }, (_, i) => i);
    for (let i = 1; i <= a.length; i++) {
      let prev = row[0]; row[0] = i;
      for (let j = 1; j <= b.length; j++) {
        const cur = row[j];
        row[j] = Math.min(row[j] + 1, row[j - 1] + 1, prev + (a[i - 1] === b[j - 1] ? 0 : 1));
        prev = cur;
      }
    }
    return row[b.length];
  }
  WB.editDistance = editDistance;

  // ───────────────────────── Conjugation ─────────────────────────

  const PRONOUNS = ['ich', 'du', 'er/sie/es', 'wir', 'ihr', 'sie/Sie'];
  WB.pronouns = PRONOUNS;

  function pastForms(p) {
    if (p.endsWith('e')) return [p, p + 'st', p, p + 'n', p + 't', p + 'n'];
    const sibilant = ['s', 'ß', 'z', 'x'].some((x) => p.endsWith(x));
    const dental = p.endsWith('t') || p.endsWith('d');
    return [p, p + (sibilant ? 'est' : 'st'), p, p + 'en', p + (dental ? 'et' : 't'), p + 'en'];
  }

  WB.tenses = function (v) {
    const f = v.forms;
    const inf = v.infinitive;
    // Separable verbs: "fange an" -> particle "an", base verb "fangen".
    const ichPres = f['Präsens_ich'] || inf;
    const particle = ichPres.includes(' ') ? ichPres.split(' ').pop() : null;
    const baseInf = particle ? (inf.startsWith(particle) ? inf.slice(particle.length) : inf) : inf;
    const sep = (form) => (particle ? form + ' ' + particle : form);
    const strip = (form) => {
      if (form == null) return null;
      if (particle && form.endsWith(' ' + particle)) return form.slice(0, -(particle.length + 1));
      return form;
    };
    const stem = baseInf.endsWith('en') ? baseInf.slice(0, -2) : baseInf.endsWith('n') ? baseInf.slice(0, -1) : baseInf;
    const erPres = strip(f['Präsens_er, sie, es']) || stem + 't';
    const needsE = stem.endsWith('t') || stem.endsWith('d') || erPres.endsWith(stem + 'et');

    let present = [
      f['Präsens_ich'] || sep(stem + 'e'),
      f['Präsens_du'] || sep(stem + (needsE ? 'est' : 'st')),
      f['Präsens_er, sie, es'] || sep(erPres),
      sep(baseInf),
      sep(stem + (needsE ? 'et' : 't')),
      sep(baseInf),
    ];
    if (baseInf === 'sein') present = ['bin', 'bist', 'ist', 'sind', 'seid', 'sind'];

    const pret = strip(f['Präteritum_ich']) || stem + 'te';
    const preterite = pastForms(pret).map(sep);
    const k2 = strip(f['Konjunktiv II_ich']) || pret;
    const subj2 = pastForms(k2).map(sep);
    let subj1 = ['e', 'est', 'e', 'en', 'et', 'en'].map((e) => sep(stem + e));
    if (baseInf === 'sein') subj1 = ['sei', 'seiest', 'sei', 'seien', 'seiet', 'seien'];

    const part = WB.verbParticiple(v);
    const aux = WB.verbAuxiliary(v);
    const isSein = aux === 'sein';
    const auxPres = isSein ? ['bin', 'bist', 'ist', 'sind', 'seid', 'sind'] : ['habe', 'hast', 'hat', 'haben', 'habt', 'haben'];
    const auxPast = isSein ? ['war', 'warst', 'war', 'waren', 'wart', 'waren'] : ['hatte', 'hattest', 'hatte', 'hatten', 'hattet', 'hatten'];
    const auxK2 = isSein ? ['wäre', 'wärst', 'wäre', 'wären', 'wärt', 'wären'] : ['hätte', 'hättest', 'hätte', 'hätten', 'hättet', 'hätten'];
    const werden = ['werde', 'wirst', 'wird', 'werden', 'werdet', 'werden'];
    const wuerde = ['würde', 'würdest', 'würde', 'würden', 'würdet', 'würden'];
    const rows = (forms) => PRONOUNS.map((p, i) => ({ pronoun: p, form: forms[i] }));
    const sieImperative = baseInf === 'sein' ? 'Seien Sie' : sep(capFirst(baseInf) + ' Sie');

    return [
      { name: 'Präsens', english: 'present', rows: rows(present) },
      { name: 'Präteritum', english: 'simple past', rows: rows(preterite) },
      { name: 'Perfekt', english: 'present perfect', rows: rows(auxPres.map((a) => a + ' ' + part)) },
      { name: 'Plusquamperfekt', english: 'past perfect', rows: rows(auxPast.map((a) => a + ' ' + part)) },
      { name: 'Futur I', english: 'future', rows: rows(werden.map((a) => a + ' ' + inf)) },
      { name: 'Futur II', english: 'future perfect', rows: rows(werden.map((a) => a + ' ' + part + ' ' + aux)) },
      { name: 'Konjunktiv I', english: 'reported speech', rows: rows(subj1) },
      { name: 'Konjunktiv II', english: 'subjunctive / would', rows: rows(subj2) },
      { name: 'würde + Infinitiv', english: 'conditional', rows: rows(wuerde.map((a) => a + ' ' + inf)) },
      { name: 'Konjunktiv II Perfekt', english: 'would have', rows: rows(auxK2.map((a) => a + ' ' + part)) },
      { name: 'Imperativ', english: 'commands', rows: [
        { pronoun: 'du', form: (f['Imperativ Singular'] || stem) + '!' },
        { pronoun: 'ihr', form: (f['Imperativ Plural'] || present[4]) + '!' },
        { pronoun: 'Sie', form: sieImperative + '!' },
      ] },
    ];
  };

  // ───────────────────────── A verb used as an adjective ─────────────────────────

  /** planen -> planend, lächeln -> lächelnd, tun -> tuend, sein -> seiend */
  WB.presentParticiple = function (inf) {
    if (inf === 'sein') return 'seiend';
    if (/(en|ln|rn)$/.test(inf)) return inf + 'd';
    if (inf.endsWith('n')) return inf.slice(0, -1) + 'end';
    return inf + 'end';
  };

  /** Partizip I, Partizip II and zu + Partizip I, as far as they make sense for the verb.
   *  Each: { name, stem ("geplant"; add the adjective ending), meaning (English), note }. */
  WB.adjectiveForms = function (v, ev) {
    const inf = v.infinitive;
    if (MODALS.has(inf)) return [];
    const ichPres = v.forms['Präsens_ich'] || inf;
    const particle = ichPres.includes(' ') ? ichPres.split(' ').pop() : null;
    const baseInf = particle && inf.startsWith(particle) ? inf.slice(particle.length) : inf;
    const p1 = WB.presentParticiple(inf);
    const p2 = WB.verbParticiple(v);
    const sein = WB.verbAuxiliary(v) === 'sein' && !WB.verbAltAuxiliary(v);
    const onlyIntrans = v.forms._transitivity === 'intrans';
    const out = [{ name: 'Partizip I', stem: p1, meaning: ev ? 'the ' + ev.ing + ' …  (who/that is ' + ev.ing + ')' : 'doing it right now', note: null }];
    if (p2) {
      if (sein) out.push({ name: 'Partizip II', stem: p2, meaning: ev ? 'the … that has ' + ev.en : 'completed (active)',
        note: 'With sein-verbs the meaning is active: it has already happened.' });
      else out.push({ name: 'Partizip II', stem: p2, meaning: ev ? 'the ' + ev.en + ' …' : 'done to it (passive)',
        note: onlyIntrans ? 'Rarely used as an adjective: this verb takes no object.' : null });
    }
    // "der zu planende Urlaub": something that must / can be done. Needs a verb that takes an object.
    if (!sein && !onlyIntrans && !HELPERS.has(inf)) {
      out.push({ name: 'zu + Partizip I', stem: particle ? particle + 'zu' + WB.presentParticiple(baseInf) : 'zu ' + p1,
        meaning: ev ? 'the … to be ' + ev.en : 'that must be done', note: 'Only for verbs with a direct object.' });
    }
    return out;
  };

  /** Adjective endings by article type: rows of [case, [[article, ending] × masculine, feminine, neuter, plural]]. */
  WB.adjectiveEndings = [
    { title: 'der … (definite article)', rows: [
      ['Nominativ', [['der', 'e'], ['die', 'e'], ['das', 'e'], ['die', 'en']]],
      ['Akkusativ', [['den', 'en'], ['die', 'e'], ['das', 'e'], ['die', 'en']]],
      ['Dativ', [['dem', 'en'], ['der', 'en'], ['dem', 'en'], ['den', 'en']]],
      ['Genitiv', [['des', 'en'], ['der', 'en'], ['des', 'en'], ['der', 'en']]]] },
    { title: 'ein … (indefinite article)', rows: [
      ['Nominativ', [['ein', 'er'], ['eine', 'e'], ['ein', 'es'], ['keine', 'en']]],
      ['Akkusativ', [['einen', 'en'], ['eine', 'e'], ['ein', 'es'], ['keine', 'en']]],
      ['Dativ', [['einem', 'en'], ['einer', 'en'], ['einem', 'en'], ['keinen', 'en']]],
      ['Genitiv', [['eines', 'en'], ['einer', 'en'], ['eines', 'en'], ['keiner', 'en']]]] },
    { title: 'no article', rows: [
      ['Nominativ', [['', 'er'], ['', 'e'], ['', 'es'], ['', 'e']]],
      ['Akkusativ', [['', 'en'], ['', 'e'], ['', 'es'], ['', 'e']]],
      ['Dativ', [['', 'em'], ['', 'er'], ['', 'em'], ['', 'en']]],
      ['Genitiv', [['', 'en'], ['', 'er'], ['', 'en'], ['', 'er']]]] },
  ];

  // ───────────────────────── Tense detection ─────────────────────────

  const AUX_FORMS = (() => {
    const tables = [
      ['haben', 'Präsens', ['habe', 'hast', 'hat', 'haben', 'habt', 'haben']],
      ['haben', 'Präteritum', ['hatte', 'hattest', 'hatte', 'hatten', 'hattet', 'hatten']],
      ['haben', 'Konjunktiv II', ['hätte', 'hättest', 'hätte', 'hätten', 'hättet', 'hätten']],
      ['sein', 'Präsens', ['bin', 'bist', 'ist', 'sind', 'seid', 'sind']],
      ['sein', 'Präteritum', ['war', 'warst', 'war', 'waren', 'wart', 'waren']],
      ['sein', 'Konjunktiv II', ['wäre', 'wärst', 'wäre', 'wären', 'wärt', 'wären']],
      ['werden', 'Präsens', ['werde', 'wirst', 'wird', 'werden', 'werdet', 'werden']],
      ['werden', 'Präteritum', ['wurde', 'wurdest', 'wurde', 'wurden', 'wurdet', 'wurden']],
      ['werden', 'Konjunktiv II', ['würde', 'würdest', 'würde', 'würden', 'würdet', 'würden']],
    ];
    const d = new Map();
    for (const [lemma, tense, forms] of tables) {
      const persons = new Map();
      forms.forEach((f, i) => { if (!persons.has(f)) persons.set(f, []); persons.get(f).push(PRONOUNS[i]); });
      for (const [f, p] of persons) {
        if (!d.has(f)) d.set(f, []);
        d.get(f).push({ lemma, tense, persons: p });
      }
    }
    return d;
  })();

  const MODALS = new Set(['können', 'müssen', 'dürfen', 'sollen', 'wollen', 'mögen']);
  const HELPERS = new Set(['haben', 'sein', 'werden']);

  function narrow(persons, lower) {
    const pp = { ich: ['ich'], du: ['du'], er: ['er/sie/es'], es: ['er/sie/es'], man: ['er/sie/es'],
      sie: ['er/sie/es', 'sie/Sie'], wir: ['wir'], ihr: ['ihr'] };
    const fromText = new Set(lower.flatMap((t) => pp[t] || []));
    const n = persons.filter((p) => fromText.has(p));
    return n.length ? n : persons;
  }

  function statePassive(a, v) {
    return a.lemma === 'sein' && WB.verbAuxiliary(v) === 'haben' && WB.verbAltAuxiliary(v) !== 'sein';
  }

  function finiteMatch(token, v, lowerSet) {
    const simple = ['Präsens', 'Präteritum', 'Konjunktiv I', 'Konjunktiv II', 'Imperativ'];
    let tenses = [];
    const persons = [];
    let form = token;
    for (const t of WB.tenses(v)) {
      if (!simple.includes(t.name)) continue;
      for (const row of t.rows) {
        const parts = row.form.toLowerCase().replace(/^!+|!+$/g, '').split(' ').filter(Boolean);
        if (parts[0] !== token) continue;
        if (parts.length > 1 && !parts.slice(1).every((p) => lowerSet.has(p))) continue;
        if (!tenses.includes(t.name)) tenses.push(t.name);
        if (t.name !== 'Imperativ' && !persons.includes(row.pronoun)) persons.push(row.pronoun);
        if (t.name === 'Imperativ' && !persons.length) persons.push(row.pronoun);
        form = row.form.replace(/^!+|!+$/g, '');
      }
    }
    if (tenses.includes('Präsens')) tenses = tenses.filter((t) => t !== 'Konjunktiv I');
    return tenses.length ? { tenses, persons, form } : null;
  }

  function finiteModal(lower, verbsByToken) {
    for (const t of lower) {
      for (const v of verbsByToken.get(t) || []) {
        if (!MODALS.has(v.infinitive)) continue;
        const m = finiteMatch(t, v, new Set(lower));
        if (m) return { token: t, modal: v.infinitive, tense: m.tenses[0] || 'Präsens', persons: m.persons };
      }
    }
    return null;
  }

  // Verb forms that are not a tense of their own, and the tense the conjugation table opens on for them.
  WB.NONFINITE = { 'Partizip II': { english: 'past participle', table: 'Perfekt' }, Infinitiv: { english: 'infinitive', table: 'Präsens' } };
  /** The tense to open the table on; a lone participle ("gemeint") belongs to the Perfekt. */
  WB.tableTense = (d) => (d ? (WB.NONFINITE[d.tenses[0]] || { table: d.tenses[0] }).table : null);

  /** Verbs in the German text with their tense, e.g. "hatte geplant" -> planen, Plusquamperfekt. */
  WB.detectTenses = function (text, analyzed) {
    const tokens = letterTokens(text);
    const lower = tokens.map((t) => t.toLowerCase());
    const lowerSet = new Set(lower);

    const verbsByToken = new Map();
    for (const w of analyzed) {
      for (const e of w.entries) {
        if (e.type !== 'verb') continue;
        const k = w.word.toLowerCase();
        if (!verbsByToken.has(k)) verbsByToken.set(k, []);
        verbsByToken.get(k).push(e);
      }
    }
    const seenVerbs = new Set();
    const allVerbs = [...verbsByToken.values()].flat().filter((v) => !seenVerbs.has(v.infinitive) && seenVerbs.add(v.infinitive));

    const participles = [], infinitives = [];
    for (const v of allVerbs) {
      const p = WB.verbParticiple(v).toLowerCase();
      if (p && lowerSet.has(p)) participles.push({ token: p, verb: v });
      const inf = v.infinitive.toLowerCase();
      if (lowerSet.has(inf)) infinitives.push({ token: inf, verb: v });
    }
    const mainParticiples = participles.filter((x) => !HELPERS.has(x.verb.infinitive) || participles.length === 1);
    const mainInfinitives = infinitives.filter((x) => !HELPERS.has(x.verb.infinitive) && !MODALS.has(x.verb.infinitive));

    const auxHits = lower.flatMap((t) => (AUX_FORMS.get(t) || []).map((a) => ({ token: t, aux: a })));
    const aux = (lemma, tense) => auxHits.find((h) => h.aux.lemma === lemma && h.aux.tense === tense) || null;
    const perfectHelper = lowerSet.has('haben') || lowerSet.has('sein');

    const results = [];
    const used = new Set();

    function add(v, tense, persons, helpers, participle, extra = {}) {
      const ws = helpers.concat(participle ? [participle] : []);
      const ordered = tokens.filter((t) => ws.includes(t.toLowerCase()));
      results.push({ verb: v, tenses: [tense], persons: narrow(persons, lower), form: ordered.join(' '),
        note: extra.note || null, voice: extra.voice || 'active', modal: extra.modal || null,
        helperTokens: new Set(helpers), participleToken: participle || null });
      helpers.forEach((h) => used.add(h));
      if (participle) used.add(participle);
      used.add(v.infinitive.toLowerCase());
    }

    // 1. Compound tenses built on a participle.
    for (const { token: p, verb: v } of mainParticiples) {
      let w, a;
      if ((w = aux('werden', 'Präsens')) && perfectHelper) {
        add(v, 'Futur II', w.aux.persons, [w.token, lowerSet.has('sein') ? 'sein' : 'haben'], p);
      } else if ((w = aux('werden', 'Konjunktiv II')) && perfectHelper) {
        add(v, 'Konjunktiv II Perfekt', w.aux.persons, [w.token, lowerSet.has('sein') ? 'sein' : 'haben'], p);
      } else if ((a = aux('haben', 'Präteritum') || aux('sein', 'Präteritum'))) {
        if (statePassive(a.aux, v)) add(v, 'Präteritum', a.aux.persons, [a.token], p, { note: 'Zustandspassiv (state passive)', voice: 'statePassive' });
        else add(v, 'Plusquamperfekt', a.aux.persons, [a.token], p);
      } else if ((a = aux('haben', 'Konjunktiv II') || aux('sein', 'Konjunktiv II'))) {
        if (statePassive(a.aux, v)) add(v, 'Konjunktiv II', a.aux.persons, [a.token], p, { note: 'Zustandspassiv (state passive)', voice: 'statePassive' });
        else add(v, 'Konjunktiv II Perfekt', a.aux.persons, [a.token], p);
      } else if ((a = aux('haben', 'Präsens') || aux('sein', 'Präsens'))) {
        if (statePassive(a.aux, v)) add(v, 'Präsens', a.aux.persons, [a.token], p, { note: 'Zustandspassiv (state passive)', voice: 'statePassive' });
        else add(v, 'Perfekt', a.aux.persons, [a.token], p);
      } else if ((w = aux('werden', 'Präsens'))) {
        add(v, 'Präsens', w.aux.persons, [w.token], p, { note: 'Passiv (passive)', voice: 'passive' });
      } else if ((w = aux('werden', 'Präteritum'))) {
        add(v, 'Präteritum', w.aux.persons, [w.token], p, { note: 'Passiv (passive)', voice: 'passive' });
      }
    }

    // 2. Constructions built on an infinitive (Futur I, würde-form, modal verbs).
    for (const { token: inf, verb: v } of mainInfinitives) {
      if (used.has(inf)) continue;
      let w, m;
      if ((w = aux('werden', 'Präsens'))) add(v, 'Futur I', w.aux.persons, [w.token], inf);
      else if ((w = aux('werden', 'Konjunktiv II'))) add(v, 'würde + Infinitiv', w.aux.persons, [w.token], inf);
      else if ((m = finiteModal(lower, verbsByToken))) add(v, m.tense, m.persons, [m.token], inf, { note: 'with modal verb ' + m.modal, modal: m.modal });
    }

    // The dictionary form on its own or after "zu", rather than "wir planen".
    const isBareInfinitive = (t) => tokens.length === 1 || lower.some((x, i) => i > 0 && x === t && lower[i - 1] === 'zu');

    // 3. Single finite verbs ("plante", "geht", "fange … an").
    for (const [token, verbs] of verbsByToken) {
      if (used.has(token)) continue;
      for (const v of verbs) {
        if (used.has(v.infinitive.toLowerCase())) continue;
        if (token === v.infinitive.toLowerCase() && isBareInfinitive(token)) continue;
        if (results.length && (HELPERS.has(v.infinitive) || MODALS.has(v.infinitive))) continue;
        const match = finiteMatch(token, v, lowerSet);
        if (match) results.push({ verb: v, tenses: match.tenses, persons: narrow(match.persons, lower), form: match.form,
          note: null, voice: 'active', modal: null, helperTokens: new Set(), participleToken: null });
      }
    }

    // 4. Forms without a helper verb: "gemeint" (Partizip II), "meinen" / "zu meinen" (Infinitiv).
    for (const v of allVerbs) {
      const inf = v.infinitive.toLowerCase(), p = WB.verbParticiple(v).toLowerCase();
      const perfect = (WB.verbAuxiliary(v) === 'sein' ? 'ist' : 'hat') + ' ' + WB.verbParticiple(v);
      const isParticiple = !!p && lowerSet.has(p);
      const known = results.find((r) => r.verb.infinitive === v.infinitive);
      if (known) {
        // "besucht" on its own is er besucht (Präsens) or the participle of hat besucht.
        if (tokens.length === 1 && isParticiple) { known.tenses.push('Partizip II'); known.note = 'or as in: ' + perfect; }
        continue;
      }
      if (used.has(inf) || (results.length && HELPERS.has(inf))) continue;
      const isInfinitive = lowerSet.has(inf) && isBareInfinitive(inf);
      if (!isInfinitive && !isParticiple) continue;
      results.push({ verb: v, tenses: [...(isInfinitive ? ['Infinitiv'] : []), ...(isParticiple ? ['Partizip II'] : [])], persons: [],
        form: isInfinitive ? inf : p, note: isParticiple ? 'as in: ' + perfect : 'dictionary form',
        voice: 'active', modal: null, helperTokens: new Set(), participleToken: null });
    }
    return results;
  };

  // ───────────────────────── English meanings of tenses ─────────────────────────

  const IRREGULAR = (() => {
    const list = `be was been|have had had|do did done|go went gone|come came come|see saw seen|get got got|give gave given
take took taken|make made made|know knew known|think thought thought|say said said|tell told told
find found found|leave left left|feel felt felt|bring brought brought|buy bought bought|begin began begun
run ran run|write wrote written|read read read|speak spoke spoken|eat ate eaten|drink drank drunk
sleep slept slept|sit sat sat|stand stood stood|lie lay lain|fall fell fallen|fly flew flown
drive drove driven|ride rode ridden|swim swam swum|sing sang sung|meet met met|keep kept kept
hold held held|put put put|let let let|set set set|cut cut cut|hit hit hit|cost cost cost|hurt hurt hurt
shut shut shut|win won won|lose lost lost|send sent sent|spend spent spent|build built built|pay paid paid
lay laid laid|hear heard heard|understand understood understood|forget forgot forgotten|become became become
break broke broken|choose chose chosen|grow grew grown|throw threw thrown|draw drew drawn|show showed shown
wear wore worn|hang hung hung|catch caught caught|teach taught taught|fight fought fought|seek sought sought
sell sold sold|lend lent lent|bend bent bent|light lit lit|mean meant meant|rise rose risen|shine shone shone
shoot shot shot|sink sank sunk|steal stole stolen|strike struck struck|swear swore sworn|tear tore torn
wake woke woken|bite bit bitten|hide hid hidden|blow blew blown|freeze froze frozen|forgive forgave forgiven
ring rang rung|feed fed fed|lead led led|bleed bled bled|deal dealt dealt|dig dug dug|stick stuck stuck
swing swung swung|bear bore borne|beat beat beaten|bet bet bet|forbid forbade forbidden|spread spread spread
quit quit quit|shake shook shaken|slide slid slid|spin spun spun|split split split|sweep swept swept`;
    const d = {};
    for (const item of list.split(/[|\n]/)) {
      const p = item.trim().split(' ');
      if (p.length === 3) d[p[0]] = [p[1], p[2]];
    }
    return d;
  })();

  const VOWELS = new Set('aeiou');
  function thirdPersonSingular(v) {
    const special = { be: 'is', have: 'has', do: 'does', go: 'goes' };
    if (special[v]) return special[v];
    if (['s', 'x', 'z', 'ch', 'sh', 'o'].some((x) => v.endsWith(x))) return v + 'es';
    if (v.endsWith('y') && v.length > 1 && !VOWELS.has(v[v.length - 2])) return v.slice(0, -1) + 'ies';
    return v + 's';
  }
  function regularPast(v) {
    if (v.endsWith('e')) return v + 'd';
    if (v.endsWith('y') && v.length > 1 && !VOWELS.has(v[v.length - 2])) return v.slice(0, -1) + 'ied';
    const c = [...v];
    let groups = 0;
    for (let i = 0; i < c.length; i++) if (!VOWELS.has(i === 0 ? ' ' : c[i - 1]) && VOWELS.has(c[i])) groups++;
    const n = c.length;
    if (n >= 3 && groups === 1 && !VOWELS.has(c[n - 1]) && VOWELS.has(c[n - 2]) && !VOWELS.has(c[n - 3]) && !'wxy'.includes(c[n - 1])) {
      return v + c[n - 1] + 'ed';
    }
    return v + 'ed';
  }

  /** plan -> planning, make -> making, lie -> lying, see -> seeing */
  function ingForm(v) {
    if (v === 'be') return 'being';
    if (v.endsWith('ie')) return v.slice(0, -2) + 'ying';
    if (v.endsWith('e') && !/(ee|ye|oe)$/.test(v) && v.length > 2) return v.slice(0, -1) + 'ing';
    const doubled = regularPast(v);
    if (doubled.endsWith('ed') && doubled.length === v.length + 3 && !v.endsWith('e')) return doubled.slice(0, -2) + 'ing';
    return v + 'ing';
  }

  /** getting -> get, making -> make, arriving -> arrive, opening -> open, dying -> die */
  function unIng(w) {
    const stem = w.slice(0, -3);
    if (['dy', 'ly', 'ty'].includes(stem)) return stem.slice(0, -1) + 'ie';
    const c = [...stem];
    if (c.length < 2) return stem;
    const last = c[c.length - 1], prev = c[c.length - 2];
    if (last === prev && !VOWELS.has(last) && !'lsfz'.includes(last)) return stem.slice(0, -1);
    if ('vc'.includes(last) || stem.endsWith('dg')) return stem + 'e';
    if (c.length === 2 && VOWELS.has(prev) && !VOWELS.has(last)) return stem + 'e';
    let groups = 0;
    for (let i = 0; i < c.length; i++) if (!VOWELS.has(i === 0 ? ' ' : c[i - 1]) && VOWELS.has(c[i])) groups++;
    if (c.length >= 3 && groups === 1 && !VOWELS.has(last) && VOWELS.has(prev) && !VOWELS.has(c[c.length - 3]) && !'wxy'.includes(last)) return stem + 'e';
    return stem;
  }

  /** A translation cleaned into a bare English verb: "To plan" -> "plan", "I arrive" -> "arrive", "getting started" -> "get started". */
  WB.normalizeEnglishVerb = function (raw) {
    const ws = trimPunct(raw.toLowerCase().trim()).split(/\s+/).filter(Boolean);
    while (ws.length > 1 && ['to', 'i', 'we', 'you', 'they', 'he', 'she', 'it'].includes(ws[0])) ws.shift();
    const keep = ['sing', 'bring', 'ring', 'spring', 'swing', 'sting', 'string', 'cling', 'fling', 'wring', 'king', 'thing'];
    if (ws[0] && ws[0].length > 4 && ws[0].endsWith('ing') && !keep.includes(ws[0])) ws[0] = unIng(ws[0]);
    return ws.join(' ');
  };
  WB.ingForm = ingForm;

  function EnglishVerb(phrase) {
    const ws = phrase.split(' ').filter(Boolean);
    const head = ws[0] || phrase;
    const rest = ws.slice(1).join(' ');
    const irr = IRREGULAR[head];
    const past = irr ? irr[0] : regularPast(head);
    const participle = irr ? irr[1] : past;
    const with_ = (h) => (rest ? h + ' ' + rest : h);
    return {
      base: head, rest,
      b: with_(head), s: with_(thirdPersonSingular(head)), ed: with_(past), en: with_(participle),
      presentI: head === 'be' ? with_('am') : with_(head),
      pastI: head === 'be' ? with_('was') : with_(past),
      ing: with_(ingForm(head)),
    };
  }
  WB.EnglishVerb = EnglishVerb;

  const MODAL_PHRASE = { 'können': 'be able to', 'müssen': 'have to', 'dürfen': 'be allowed to',
    'sollen': 'be supposed to', 'wollen': 'want to', 'mögen': 'like to' };
  const englishCache = new Map();

  /** "planen" -> English verb "plan", via Google Translate (prefers its verb dictionary entry). */
  WB.englishVerb = async function (inf) {
    if (MODAL_PHRASE[inf]) return EnglishVerb(MODAL_PHRASE[inf]);
    if (englishCache.has(inf)) return EnglishVerb(englishCache.get(inf));
    try {
      const r = await WB.translate(inf, 'de', 'en');
      // The main translation when it is one of the verb meanings (meinen: mean), else the first verb meaning.
      const meanings = r.alternatives.filter((a) => a.partOfSpeech === 'verb').map((a) => a.word);
      const main = WB.normalizeEnglishVerb(r.text);
      const phrase = meanings.includes(main) ? main : WB.normalizeEnglishVerb(meanings[0] || r.text);
      if (!phrase) return null;
      englishCache.set(inf, phrase);
      return EnglishVerb(phrase);
    } catch (e) { return null; }
  };

  const MODAL_SIMPLE = {
    'können': { 'Präsens': 'I can', 'Präteritum': 'I could / was able to', 'Konjunktiv II': 'I could' },
    'müssen': { 'Präsens': 'I must / have to', 'Präteritum': 'I had to', 'Konjunktiv II': 'I would have to' },
    'dürfen': { 'Präsens': 'I may / am allowed to', 'Präteritum': 'I was allowed to', 'Konjunktiv II': 'I would be allowed to' },
    'sollen': { 'Präsens': 'I should / am supposed to', 'Präteritum': 'I was supposed to', 'Konjunktiv II': 'I should' },
    'wollen': { 'Präsens': 'I want to', 'Präteritum': 'I wanted to', 'Konjunktiv II': 'I would want to' },
    'mögen': { 'Präsens': 'I like', 'Präteritum': 'I liked', 'Konjunktiv II': 'I would like (möchte)' },
  };

  function glossForI(tense, v, inf) {
    if (MODAL_SIMPLE[inf] && MODAL_SIMPLE[inf][tense]) return MODAL_SIMPLE[inf][tense];
    if (MODAL_SIMPLE[inf] && tense === 'Imperativ') return '(modal verbs have no imperative)';
    switch (tense) {
      case 'Präsens': return 'I ' + v.presentI;
      case 'Präteritum': return 'I ' + v.pastI;
      case 'Perfekt': return 'I have ' + v.en + '  (spoken: I ' + v.pastI + ')';
      case 'Plusquamperfekt': return 'I had ' + v.en;
      case 'Futur I': return 'I will ' + v.b;
      case 'Futur II': return 'I will have ' + v.en;
      case 'Konjunktiv I': return 'he/she ' + v.s + '  (reported speech: “he says he ' + v.s + '”)';
      case 'Konjunktiv II': return 'I would ' + v.b;
      case 'würde + Infinitiv': return 'I would ' + v.b;
      case 'Konjunktiv II Perfekt': return 'I would have ' + v.en;
      case 'Imperativ': return v.b + '!';
      default: return '';
    }
  }

  /** General English meaning of a tense, e.g. Konjunktiv II Perfekt + "plan" -> "I would have planned". */
  WB.gloss = function (tense, v, inf, person = 'ich') {
    const text = glossForI(tense, v, inf);
    if (person === 'ich' || tense === 'Imperativ' || tense === 'Konjunktiv I') return text;
    const subject = { du: 'you', 'er/sie/es': 'he/she', wir: 'we', ihr: 'you', 'sie/Sie': 'they' }[person] || 'I';
    const third = person === 'er/sie/es';
    if (!text.startsWith('I ')) return text;
    let rest = text.slice(2);
    const swaps = [['am ', third ? 'is ' : 'are '], ['have ', third ? 'has ' : 'have '], ['was ', third ? 'was ' : 'were ']];
    for (const [from, to] of swaps) {
      if (rest.startsWith(from) || rest === from.trim()) { rest = (to + rest.slice(from.length)).trim(); break; }
    }
    rest = rest.split('(spoken: I was').join('(spoken: ' + subject + ' ' + (third ? 'was' : 'were'));
    rest = rest.split('(spoken: I ').join('(spoken: ' + subject + ' ');
    rest = rest.split(' / am ').join(third ? ' / is ' : ' / are ');
    rest = rest.split(' / have to').join(third ? ' / has to' : ' / have to');
    if (tense === 'Präsens' && third && rest === v.b && rest) rest = v.s;
    if (tense === 'Präsens' && third && rest.startsWith('want to')) rest = 'wants to';
    if (tense === 'Präsens' && third && rest === 'like') rest = 'likes';
    return subject + ' ' + rest;
  };

  /** English for a verb as used in the text: "ich kann schwimmen" -> "I can swim". */
  WB.describe = function (d, v) {
    const person = d.persons[0] || 'ich';
    const third = person === 'er/sie/es';
    const subject = { ich: 'I', du: 'you', 'er/sie/es': 'he/she/it', wir: 'we', ihr: 'you', 'sie/Sie': 'they' }[person] || 'I';
    const tense = d.tenses[0] || '';
    if (d.modal) {
      const sing = person === 'ich' || third;
      const table = {
        'können': { 'Präsens': 'can', 'Präteritum': 'could', 'Konjunktiv II': 'could' },
        'müssen': { 'Präsens': third ? 'has to' : 'have to', 'Präteritum': 'had to', 'Konjunktiv II': 'would have to' },
        'dürfen': { 'Präsens': 'may', 'Präteritum': sing ? 'was allowed to' : 'were allowed to', 'Konjunktiv II': 'would be allowed to' },
        'sollen': { 'Präsens': 'should', 'Präteritum': sing ? 'was supposed to' : 'were supposed to', 'Konjunktiv II': 'should' },
        'wollen': { 'Präsens': third ? 'wants to' : 'want to', 'Präteritum': 'wanted to', 'Konjunktiv II': 'would want to' },
        'mögen': { 'Präsens': third ? 'likes to' : 'like to', 'Präteritum': 'liked to', 'Konjunktiv II': 'would like to' },
      };
      const m = table[d.modal] && table[d.modal][tense];
      if (m) return subject + ' ' + m + ' ' + v.b;
    }
    if (tense === 'Partizip II') return v.en;
    if (tense === 'Infinitiv') return 'to ' + v.b;
    if (d.voice === 'passive') {
      const be = tense === 'Präteritum' ? (person === 'ich' || third ? 'was' : 'were')
        : (person === 'ich' ? 'am being' : third ? 'is being' : 'are being');
      return subject + ' ' + be + ' ' + v.en;
    }
    if (d.voice === 'statePassive') {
      if (tense === 'Präteritum') return subject + ' ' + (person === 'ich' || third ? 'was' : 'were') + ' ' + v.en;
      if (tense === 'Konjunktiv II') return subject + ' would be ' + v.en;
      return subject + ' ' + (person === 'ich' ? 'am' : third ? 'is' : 'are') + ' ' + v.en;
    }
    return WB.gloss(tense, v, d.verb.infinitive, person);
  };

  // ───────────────────────── Dictionary ─────────────────────────

  WB.germanHeadword = function (s) {
    const parts = s.split(' ').filter(Boolean);
    const arts = new Set(['der', 'die', 'das', 'ein', 'eine', 'einen', 'dem', 'den', 'des']);
    return parts.length === 2 && arts.has(parts[0].toLowerCase()) ? parts[1] : s;
  };

  WB.dictionary = async function (text, language) {
    const word = trimPunct(text.trim());
    if (!word) return { senses: [], synonyms: [], antonyms: [] };
    if (language === 'en') return englishDictionary(word);
    if (language === 'de') {
      const [wiki, thes] = await Promise.all([Wiktionary.dictionary(WB.germanHeadword(word)), openThesaurus(word)]);
      wiki.synonyms = uniq(thes.concat(wiki.synonyms));
      return wiki;
    }
    return enWiktionary(word, language);
  };

  async function englishDictionary(word) {
    const r = { senses: [], synonyms: [], antonyms: [] };
    try {
      const entries = await getJSON('https://api.dictionaryapi.dev/api/v2/entries/en/' + encodeURIComponent(word));
      for (const m of entries.flatMap((e) => e.meanings || [])) {
        for (const d of (m.definitions || []).slice(0, 4)) {
          r.senses.push({ partOfSpeech: m.partOfSpeech, definition: d.definition, example: d.example || null });
          r.synonyms.push(...(d.synonyms || []));
          r.antonyms.push(...(d.antonyms || []));
        }
        r.synonyms.push(...(m.synonyms || []));
        r.antonyms.push(...(m.antonyms || []));
      }
    } catch (e) { /* no entry */ }
    r.synonyms = uniq(r.synonyms); r.antonyms = uniq(r.antonyms);
    return r;
  }

  /** Every synonym OpenThesaurus lists for exactly this word, without notes: "(sich) einrichten (auf)" -> "einrichten". */
  async function germanSynonyms(word) {
    try {
      const r = await getJSON(url('https://www.openthesaurus.de/synonyme/search', [['q', word], ['format', 'application/json']]));
      const sets = r.synsets.map((s) => s.terms.map((t) => t.term.replace(/\([^)]*\)/g, '').trim()));
      return new Set(sets.filter((s) => s.includes(word)).flat().filter((t) => t !== word));
    } catch (e) { return new Set(); }
  }

  // "Other meanings" in the language that was looked up: einstellen -> anpassen, beenden, …

  /** The dictionary form: the typed word if Google lists it, else the word most translations share (lief -> laufen). */
  WB.meaningBase = function (typed, lists) {
    const all = lists.flat();
    const same = all.find((w) => w.toLowerCase() === typed.toLowerCase());
    if (same) return same;
    let best = typed, most = 1;
    for (const w of uniq(all)) { const n = all.filter((x) => x === w).length; if (n > most) { best = w; most = n; } }
    return best;
  };

  /** Google's lists also hold words for unrelated senses (hire -> mieten), so German words must be known synonyms.
   *  Without a synonym list, words shared by several translations count, then those of the main translation. */
  WB.pickMeanings = function (base, typed, lists, synonyms, limit = 6) {
    const skip = [base.toLowerCase(), typed.toLowerCase()];
    const clean = lists.map((l) => l.filter((w) => !skip.includes(w.toLowerCase())));
    // One word per translation first, so that different meanings are covered.
    const mix = (ls) => { const out = []; const n = Math.max(0, ...ls.map((l) => l.length)); for (let i = 0; i < n; i++) for (const l of ls) if (i < l.length) out.push(l[i]); return uniq(out); };
    if (synonyms.size) return mix(clean).filter((w) => synonyms.has(w)).slice(0, limit);
    const shared = mix(clean).filter((w) => clean.filter((l) => l.includes(w)).length > 1);
    return uniq(shared.concat(clean[0] || [])).slice(0, limit);
  };

  /** Synonyms from OpenThesaurus plus Wiktionary's synonyms, related words and broader terms (Haus: Gebäude). */
  async function relatedWords(word) {
    const [thesaurus, page] = await Promise.all([germanSynonyms(word), Wiktionary.wikitext(word)]);
    const section = page ? WikiParse.germanSection(page) : '';
    for (const name of ['Synonyme', 'Sinnverwandte Wörter', 'Oberbegriffe']) WikiParse.block(name, section).flatMap(WikiParse.links).forEach((w) => thesaurus.add(w));
    return thesaurus;
  }

  /** Part of speech -> words to show below the translated meanings. */
  WB.sourceMeanings = async function (text, language, groups) {
    const out = {};
    const typed = WB.germanHeadword(trimPunct(text));
    for (const g of groups || []) {
      const base = WB.meaningBase(typed, g.lists);
      const picked = WB.pickMeanings(base, typed, g.lists, language === 'de' ? await relatedWords(base) : new Set());
      if (!picked.length) continue;
      out[g.partOfSpeech] = language !== 'de' ? picked : await Promise.all(picked.map(async (w) => {
        if (!isUpper(w) || w.includes(' ')) return w;
        const page = await Wiktionary.wikitext(w);
        const n = page && WikiParse.grammarEntries(WikiParse.germanSection(page), w).find((e) => e.type === 'noun' && e.lemma === w);
        return n && n.genders.length ? WB.nounArticles(n)[0] + ' ' + w : w;
      }));
    }
    return out;
  };

  async function openThesaurus(word) {
    try {
      const r = await getJSON(url('https://www.openthesaurus.de/synonyme/search', [['q', word], ['format', 'application/json']]));
      const same = (t) => t.toLowerCase() === word.toLowerCase();
      const exact = r.synsets.filter((s) => s.terms.some((t) => same(t.term)));
      return uniq((exact.length ? exact : r.synsets).slice(0, 6).flatMap((s) => s.terms.map((t) => t.term))
        .filter((t) => !same(t) && !t.endsWith('...')));
    } catch (e) { return []; }
  }

  async function enWiktionary(word, language) {
    const r = { senses: [], synonyms: [], antonyms: [] };
    try {
      const all = await getJSON('https://en.wiktionary.org/api/rest_v1/page/definition/' + encodeURIComponent(word));
      for (const u of all[language.split('-')[0]] || []) {
        for (const d of (u.definitions || []).slice(0, 4)) {
          const plain = d.definition.replace(/<[^>]+>/g, '');
          if (plain) r.senses.push({ partOfSpeech: u.partOfSpeech, definition: plain, example: null });
        }
      }
    } catch (e) { /* none */ }
    return r;
  }

  WB.webLinks = function (word, language) {
    const p = encodeURIComponent(word);
    if (language === 'de') return [
      ['DWDS', 'https://www.dwds.de/wb/' + p], ['Duden', 'https://www.duden.de/suchen/dudenonline/' + p],
      ['Wiktionary', 'https://de.wiktionary.org/wiki/' + p], ['OpenThesaurus', 'https://www.openthesaurus.de/synonyme/' + p]];
    if (language === 'en') return [
      ['Merriam-Webster', 'https://www.merriam-webster.com/dictionary/' + p], ['Thesaurus', 'https://www.thesaurus.com/browse/' + p],
      ['Wiktionary', 'https://en.wiktionary.org/wiki/' + p]];
    return [['Wiktionary', 'https://en.wiktionary.org/wiki/' + p], ['Google', 'https://www.google.com/search?q=define+' + p]];
  };

  // ───────────────────────── Example sentences (Tatoeba) ─────────────────────────

  const ISO3 = { en: 'eng', fr: 'fra', es: 'spa', it: 'ita', pt: 'por', nl: 'nld', pl: 'pol', ru: 'rus', uk: 'ukr',
    tr: 'tur', ar: 'ara', 'zh-CN': 'cmn', ja: 'jpn', ko: 'kor', sv: 'swe', da: 'dan', no: 'nob', fi: 'fin', cs: 'ces', hu: 'hun', el: 'ell' };

  /** Up to `limit` real sentences using `query`, with a human translation. Bolded words in `matches`. */
  WB.examples = async function (query, exact, language, isMatch, limit = 2) {
    const lang3 = ISO3[language] || 'eng';
    let r;
    const u = url('https://api.tatoeba.org/unstable/sentences', [
      ['lang', 'deu'], ['q', exact ? '"' + query + '"' : query], ['trans:lang', lang3],
      ['word_count', '4-14'], ['sort', 'relevance'], ['limit', '20'],
    ]);
    for (let attempt = 0; attempt < 2 && !r; attempt++) {
      try { r = await getJSON(u); } catch (e) {
        if (attempt === 1 || !/\b5\d\d\b/.test(String(e.message))) return [];
        await new Promise((res) => setTimeout(res, 1200));   // Tatoeba is sometimes briefly busy
      }
    }
    const queryWords = new Set(query.toLowerCase().split(' '));
    const stem = query.toLowerCase().slice(0, Math.max(3, query.length - 2));
    const ranked = [];
    (r.data || []).forEach((s, i) => {
      const ts = (s.translations || []).filter((t) => !t.lang || t.lang === lang3);
      const t = ts.find((x) => x.is_direct) || ts[0];
      if (!t) return;
      let score = 0;
      if (t.is_direct) score += 2;
      if (s.is_unapproved) score -= 5;
      if (/\b(Tom|Mary|Maria|John)\b/.test(s.text)) score -= 1;
      const ws = s.text.split(' ').map(trimPunct);
      const matches = ws.filter((w) => {
        if (exact) return queryWords.has(w.toLowerCase());
        if (isMatch) return isMatch(w);
        return w.toLowerCase().startsWith(stem) || queryWords.has(w.toLowerCase());
      }).map((w) => w.toLowerCase());
      if (!matches.length) return;
      ranked.push({ score, i, ex: { german: s.text, translation: t.text, matches } });
    });
    ranked.sort((a, b) => b.score - a.score || a.i - b.i);
    const seen = new Set();
    return ranked.map((x) => x.ex).filter((e) => { const k = e.translation.toLowerCase(); if (seen.has(k)) return false; seen.add(k); return true; }).slice(0, limit);
  };

  /** A word or short phrase (at most 4 words), not a complete sentence. */
  WB.isShortPhrase = function (text) {
    const t = text.trim();
    if (!t) return false;
    if ('.!?'.includes(t[t.length - 1]) && t.split(' ').length > 1) return false;
    return words(t).length <= 4;
  };

  const AUX_WORDS = new Set(['habe', 'hast', 'hat', 'haben', 'habt', 'hatte', 'hattest', 'hatten', 'hattet', 'hätte',
    'hättest', 'hätten', 'hättet', 'bin', 'bist', 'ist', 'sind', 'seid', 'sein', 'war', 'warst', 'waren', 'wart', 'wäre',
    'wärst', 'wären', 'wäret', 'werde', 'wirst', 'wird', 'werden', 'werdet', 'würde', 'würdest', 'würden', 'würdet',
    'sei', 'seiest', 'seien', 'habest', 'werdest']);

  /** Example sentences for the German side of a lookup (word / short phrase only). */
  WB.examplesForLookup = async function (german, searched, analyzed, detected, language) {
    german = (german || '').trim();
    if (!german || !WB.isShortPhrase(searched) || !WB.isShortPhrase(german)) return [];
    const found = analyzed.filter((w) => w.entries.length);
    const verbForms = new Map();
    const nouns = new Set();
    for (const w of found) for (const e of w.entries) {
      if (e.type === 'verb') {
        const forms = new Set([e.infinitive.toLowerCase()]);
        for (const t of WB.tenses(e)) for (const r of t.rows) for (const part of r.form.split(' ')) forms.add(part.toLowerCase().replace(/!/g, ''));
        for (const a of AUX_WORDS) if (a !== e.infinitive.toLowerCase()) forms.delete(a);
        for (const p of ['sie', 'wir', 'ihr']) forms.delete(p);   // from "planen Sie!"
        if (e.infinitive === 'meinen') { forms.delete('meine'); forms.delete('meinen'); }   // almost always "my"
        verbForms.set(e.infinitive, forms);
      } else if (e.type === 'noun') nouns.add(e.lemma);
    }
    const n = german.split(' ').length;
    const lowerG = german.toLowerCase();
    const queries = [];
    if (detected.length === 1 && !WB.NONFINITE[detected[0].tenses[0]] && (found.length <= 2 || n <= 2)) {
      queries.push([detected[0].verb.infinitive, false]);
    } else if (found.length === 1 && (n === 1 || /^(der|die|das) /.test(lowerG))) {
      queries.push([WB.baseForm(found[0].entries[0]) || found[0].word, false]);
    }
    if (n > 1) queries.push([trimPunct(german), true]);
    if (found[0] && WB.baseForm(found[0].entries[0])) queries.push([WB.baseForm(found[0].entries[0]), false]);
    // Last resort for a single word: the form as typed ("gemeint").
    if (n === 1 && queries.length) queries.push([trimPunct(german), true]);
    if (!queries.length) queries.push([german, false]);

    const seen = new Set();
    for (const [q, exact] of queries) {
      const key = q.toLowerCase() + exact;
      if (seen.has(key)) continue;
      seen.add(key);
      const stem = q.slice(0, Math.max(3, q.length - 2));
      let isMatch = null;
      if (!exact && verbForms.has(q)) { const forms = verbForms.get(q); isMatch = (w) => forms.has(w.toLowerCase()); }
      else if (!exact && nouns.has(q)) isMatch = (w) => isUpper(w) && w.startsWith(stem);
      const r = await WB.examples(q, exact, language, isMatch);
      if (r.length) return r;
    }
    return [];
  };

  // ───────────────────────── Opposites (das Gegenteil) ─────────────────────────
  // An opposite is { word, gender, english }; gender and english can be null.

  let oppositePairs = null;
  // Reflexive verbs are filed under the plain infinitive: "sich erinnern" -> "erinnern".
  const key = (word) => word.replace(/^sich /, '');
  /** The built-in textbook pairs, usable in both directions: Map word -> opposites. */
  WB.oppositePairs = function () {
    if (oppositePairs) return oppositePairs;
    const parse = (s) => {
      const [head, english] = s.trim().split(':');
      const m = /^(der|die|das) (\S+)$/.exec(head);
      return { word: m ? m[2] : head, gender: m ? { der: 'm', die: 'f', das: 'n' }[m[1]] : null, english: english || null };
    };
    const forward = new Map(), backward = new Map();
    const add = (map, k, o) => { if (!map.has(k)) map.set(k, []); map.get(k).push(o); };
    for (const line of globalThis.WB_OPPOSITES || []) {
      const [l, r] = line.split(' | ');
      const left = parse(l);
      for (const right of r.split(', ').map(parse)) { add(forward, key(left.word), right); add(backward, key(right.word), left); }
    }
    oppositePairs = new Map();
    for (const k of uniq([...forward.keys(), ...backward.keys()])) {
      const seen = new Set();
      oppositePairs.set(k, [...(forward.get(k) || []), ...(backward.get(k) || [])]
        .filter((o) => { const id = JSON.stringify(o); if (seen.has(id)) return false; seen.add(id); return true; }));
    }
    return oppositePairs;
  };

  const isNegation = (a, b) => ['un', 'miss', 'nicht'].some((p) => a.toLowerCase() === p + b.toLowerCase());
  /** Usable words from a page's "Gegenwörter" (first two meanings). For nouns Wiktionary often lists merely related
   *  things (Tisch: Bett, Stuhl), so those only count for abstract nouns and pairs like Glück/Unglück.
   *  Verbs: only pairs with the same stem (einladen/ausladen); the rest is too loose (essen: erbrechen). */
  WB.usableOpposites = function (lines, word, isVerb) {
    const noun = isUpper(word), abstract = /(heit|keit|ität|mut|tum|ismus|schaft)$/.test(word);
    return uniq(lines.filter((l) => /^\s*\[[12][^0-9]/.test(l) && !l.includes('{{')).flatMap(WikiParse.links)
      .filter((o) => o !== word && !o.includes(' ') && !['nicht', 'nein'].includes(o) && isUpper(o) === noun &&
        (!isVerb || (o.length > 5 && word.length > 5 && o.slice(-5) === word.slice(-5))) &&
        (!noun || abstract || isNegation(o, word) || isNegation(word, o))));
  };

  async function describeOpposite(word) {
    const pairs = WB.oppositePairs();
    for (const o of pairs.get(word) || []) {
      const me = (pairs.get(key(o.word)) || []).find((x) => x.word === word);
      if (me) return me;
    }
    const n = isUpper(word) ? (await Wiktionary.entries(word)).find((e) => e.type === 'noun' && e.lemma === word) : null;
    return { word, gender: n ? n.genders[0] : null, english: null };
  }

  /** Opposites for dictionary forms: [{ word, main, more }]; words without a useful opposite are left out. */
  WB.findOpposites = async function (list, verbs = new Set()) {
    const out = [];
    for (const word of uniq(list)) {
      const known = WB.oppositePairs().get(word) || [];
      const page = await Wiktionary.wikitext(word);
      const lines = page ? WikiParse.block('Gegenwörter', WikiParse.germanSection(page)) : [];
      const more = [];
      for (const w of WB.usableOpposites(lines, word, verbs.has(word))) {
        if (more.length >= 4 || known.some((k) => k.word === w)) continue;
        const o = await describeOpposite(w);
        if (o.gender || !isUpper(w)) more.push(o);   // nouns only with their article
      }
      if (known.length) out.push({ word, main: known.slice(0, 3), more });
      else if (more.length) out.push({ word, main: more.slice(0, 2), more: more.slice(2) });
    }
    return out;
  };

  /** Opposites when the lookup comes down to one German word ("faul", "der Krieg", "hatte geöffnet"). */
  WB.oppositesForLookup = async function (german, searched, analyzed, detected) {
    if (!german || !WB.isShortPhrase(searched) || !WB.isShortPhrase(german)) return [];
    const found = analyzed.map((w) => WB.visibleEntries(w, detected)).filter((e) => e.length);
    const bare = trimPunct(WB.correctedText(german, analyzed)).replace(/^(der|die|das|ein|eine|einen|dem|den|des) (?=\S+$)/i, '');
    let list = found.length === 1 ? found[0].map(WB.baseForm).filter(Boolean) : [];
    if (!found.length && !bare.includes(' ')) list = [bare, bare.toLowerCase()];   // no grammar table: "immer", "oben"
    // Participles used as adjectives lead to their verb on Wiktionary: "abweisend" -> abweisen.
    if (WB.oppositePairs().has(bare)) list.unshift(bare);
    return WB.findOpposites(list, new Set(found.flat().filter((e) => e.type === 'verb').map((e) => e.infinitive)));
  };

  // ───────────────────────── German analysis of a lookup ─────────────────────────

  const SKIP_WORDS = new Set(['der', 'die', 'das', 'den', 'dem', 'des', 'ein', 'eine', 'einen', 'einem', 'einer', 'eines',
    'ich', 'du', 'er', 'sie', 'es', 'wir', 'ihr', 'mich', 'dich', 'sich', 'mir', 'dir', 'uns', 'euch',
    'und', 'oder', 'aber', 'nicht', 'zu', 'in', 'im', 'an', 'am', 'auf', 'mit', 'von', 'vom', 'zum', 'zur',
    'für', 'bei', 'nach', 'aus', 'um', 'so', 'wie', 'als', 'auch', 'noch', 'schon', 'sehr', 'dass', 'ob',
    'mein', 'dein', 'sein', 'kein', 'keine', 'meine', 'deine', 'seine', 'ja', 'nein']);

  /** Wiktionary grammar for the words of a German text (at most 8 words). */
  WB.analyzeGerman = async function (text) {
    if (!text) return [];
    const tokens = letterTokens(text).filter((t) => t.length > 1);
    let ws = tokens.length === 1 ? tokens : tokens.filter((t) => !SKIP_WORDS.has(t.toLowerCase()));
    if (!ws.length) ws = tokens;
    ws = uniq(ws);
    if (ws.length > 8) {
      // Long sentences: keep the last word (often the verb: "… ist … gemeint") and lower-case words before nouns.
      const rest = ws.slice(0, -1);
      const keep = new Set([ws[ws.length - 1], ...rest.filter(isLower), ...rest.filter((w) => !isLower(w))].slice(0, 8));
      ws = ws.filter((w) => keep.has(w));
    }
    const results = await Promise.all(ws.map((w) => Wiktionary.analyze(w)));
    const resolved = await Wiktionary.resolveSeparableVerbs(results, text);
    // Keep corrected words without a grammar table too ("überhaubt" -> the adverb "überhaupt").
    return resolved.filter((w) => w.entries.length || w.correctedFrom);
  };

  /** Applies spelling corrections ("geplannt" -> "geplant") to the German text. */
  WB.correctedText = function (text, analyzed) {
    let t = text || '';
    for (const w of analyzed) if (w.correctedFrom) t = t.split(w.correctedFrom).join(w.word);
    return t;
  };

  /** Entries worth showing for a word: helper verbs inside a compound tense and participle adjectives are hidden. */
  WB.visibleEntries = function (w, detected) {
    const token = w.word.toLowerCase();
    const isHelper = detected.some((d) => d.helperTokens.has(token));
    const isParticiple = detected.some((d) => d.participleToken === token);
    return w.entries.filter((e) => {
      if (e.type === 'verb') {
        if (isHelper && !detected.some((d) => d.verb.infinitive === e.infinitive && !d.helperTokens.has(token))) return false;
        return true;
      }
      if (e.type === 'adjective') return !isParticiple;
      return !isHelper;
    });
  };

  /** The values sent to the Google Sheet for a finished lookup. */
  WB.sheetEntry = function ({ search, fromLang, translation, toLang, german, analyzed, detected }) {
    const all = analyzed.flatMap((w) => WB.visibleEntries(w, detected));
    let article = '';
    if (analyzed.length === 1) { const n = all.find((e) => e.type === 'noun'); if (n) article = WB.nounArticles(n).join('/'); }
    const wordType = (german || '').split(' ').length > 3 ? 'sentence'
      : uniq(all.map((e) => e.type)).join(', ');
    const grammar = all.map((e) => {
      if (e.type === 'noun') {
        const pl = WB.nounPlural(e);
        return WB.nounArticles(e).join('/') + ' ' + e.lemma + (e.genders.join() === 'pl' || !pl ? '' : ' (pl. die ' + pl + ')');
      }
      if (e.type === 'verb') {
        const d = detected.find((x) => x.verb.infinitive === e.infinitive);
        const tense = d ? ' – ' + d.tenses.join(' or ') + ' (' + d.form + ')' : '';
        return e.infinitive + ': ' + WB.principalParts(e).split(' · ').join(', ') + tense;
      }
      return e.positive + ', ' + e.comparative + ', am ' + e.superlative;
    }).join('; ');
    return { date: new Date().toISOString().replace(/\.\d{3}Z$/, 'Z'), search, from: WB.languageName(fromLang),
      translation, to: WB.languageName(toLang), german: german || '', article, wordType, grammar };
  };

  // ───────────────────────── Google Sheet ─────────────────────────

  /** Posts entries to the Apps Script web app. Returns { ok, error, sheet, url }. */
  WB.postToSheet = async function (sheetURL, token, entries) {
    const r = await WB.http.post(sheetURL, JSON.stringify({ token, entries }), 'text/plain;charset=utf-8');
    try { return JSON.parse(r.text); } catch (e) { /* not JSON: work out why */ }
    const t = r.text || '';
    if (r.status === 403 || t.includes('Zugriff verweigert') || t.includes('You need access')) {
      return { ok: false, error: 'Google says access denied (403). The web app\'s access must be “Anyone” (“Jeder”), and the URL must come from that deployment.' };
    }
    if ((r.url || '').includes('accounts.google.com') || t.includes('ServiceLogin')) {
      return { ok: false, error: 'Google asked for sign-in. Set access to “Anyone” (“Jeder”), not “Anyone with Google account”.' };
    }
    if (r.status === 404 || t.includes('Seite nicht gefunden') || t.includes('not found')) {
      return { ok: false, error: 'Script not found (404). Copy the web app URL again from Deploy → Manage deployments.' };
    }
    if (t.includes('doPost') || t.includes('Skriptfunktion') || t.includes('Script function')) {
      return { ok: false, error: 'The deployed script has no doPost. Paste WortBar.gs again and deploy a new version.' };
    }
    if (t.includes('<html') || t.includes('<!DOCTYPE')) {
      return { ok: false, error: 'Google returned a web page instead of the script\'s answer (HTTP ' + r.status + ').' };
    }
    throw new Error('unreadable answer');
  };

  // ───────────────────────── Word & phrase of the day ─────────────────────────

  /** Same formula as the Mac app, so both show the same word on the same day. */
  WB.dayNumber = function (date = new Date()) {
    const start = new Date(date.getFullYear(), date.getMonth(), date.getDate());
    return Math.floor((start.getTime() / 1000 - start.getTimezoneOffset() * 60) / 86400);
  };
  WB.todayKey = function (date = new Date()) {
    const p = (n) => String(n).padStart(2, '0');
    return date.getFullYear() + '-' + p(date.getMonth() + 1) + '-' + p(date.getDate());
  };
  function gcd(a, b) { return b === 0 ? a : gcd(b, a % b); }
  function pick(day, stride, offset, count) {
    const s = gcd(stride, count) === 1 ? stride : 1;
    return (((day % count) * s) + offset) % count;
  }
  WB.dailyPick = function (data, date = new Date()) {
    const d = WB.dayNumber(date);
    return { word: data.words[pick(d, 37, 0, data.words.length)], phrase: data.phrases[pick(d, 41, 7, data.phrases.length)] };
  };

  // ───────────────────────── Versions ─────────────────────────

  WB.isNewer = function (a, b) {
    const pa = a.split('.').map((x) => parseInt(x, 10) || 0), pb = b.split('.').map((x) => parseInt(x, 10) || 0);
    for (let i = 0; i < Math.max(pa.length, pb.length); i++) {
      if ((pa[i] || 0) !== (pb[i] || 0)) return (pa[i] || 0) > (pb[i] || 0);
    }
    return false;
  };

  if (typeof module !== 'undefined' && module.exports) module.exports = WB;
  else root.WB = WB;
})(typeof globalThis !== 'undefined' ? globalThis : this);
