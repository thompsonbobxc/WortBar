// Live checks of the core logic against the same cases used for the Mac app.  Run: node test/core.test.js
const WB = require('../src/core.js');
const data = require('../data/daily.json');
require('../data/opposites.js');
const UA = 'WortBar/1.0 (personal Windows tray dictionary; tests)';
let refused = 0;
WB.http.getText = async (u) => { const r = await fetch(u, { headers: { 'User-Agent': UA } }); if (!r.ok) { if (r.status === 429) refused++; console.log('     refused', r.status, r.headers.get('retry-after') || ''); throw new Error('HTTP ' + r.status); } return r.text(); };
const pause = () => new Promise((r) => setTimeout(r, 2500));   // look things up at a human pace
WB.http.post = async (u, body, ct) => { const r = await fetch(u, { method: 'POST', body, headers: { 'Content-Type': ct, 'User-Agent': UA } }); return { status: r.status, url: r.url, text: await r.text() }; };

let fails = 0;
const check = (name, got, want) => { const ok = got === want; if (!ok) fails++; console.log((ok ? 'ok   ' : 'FAIL ') + name + ' → ' + JSON.stringify(got) + (ok ? '' : '  (want ' + JSON.stringify(want) + ')')); };

async function phrase(text) {
  const analyzed = await WB.analyzeGerman(text);
  const det = WB.detectTenses(WB.correctedText(text, analyzed), analyzed);
  const d = det[0];
  let english = '';
  if (d) { const v = await WB.englishVerb(d.verb.infinitive); if (v) english = WB.describe(d, v); }
  return { analyzed, det, d, english };
}

(async () => {
  for (const [text, inf, tense, en] of [
    ['hatte geplant', 'planen', 'Plusquamperfekt', 'I had planned'],
    ['ich hätte geplant', 'planen', 'Konjunktiv II Perfekt', 'I would have planned'],
    ['ich habe das Buch gelesen', 'lesen', 'Perfekt', 'I have read  (spoken: I read)'],
    ['er ist nach Hause gegangen', 'gehen', 'Perfekt', 'he/she has gone  (spoken: he/she went)'],
    ['wir werden gehen', 'gehen', 'Futur I', 'we will go'],
    ['sie würde kommen', 'kommen', 'würde + Infinitiv', null],
    ['ich fange an', 'anfangen', 'Präsens', null],
    ['ich kann schwimmen', 'schwimmen', 'Präsens', 'I can swim'],
    ['es wird geplant', 'planen', 'Präsens', 'he/she/it is being planned'],
  ]) {
    await pause();
    const r = await phrase(text);
    check(text + ': verb', r.d && r.d.verb.infinitive, inf);
    check(text + ': tense', r.d && r.d.tenses[0], tense);
    if (en) check(text + ': English', r.english, en);
  }
  // Every verb form is named, and the tense table opens on it
  for (const [text, inf, tenses, table, en] of [
    ['gemeint', 'meinen', 'Partizip II', 'Perfekt', 'meant'],
    ['meinen', 'meinen', 'Infinitiv', 'Präsens', 'to mean'],
    ['zu planen', 'planen', 'Infinitiv', 'Präsens', null],
    ['wir planen', 'planen', 'Präsens', 'Präsens', 'we plan'],
    ['besucht', 'besuchen', 'Präsens,Imperativ,Partizip II', 'Präsens', null],
    ['gegangen', 'gehen', 'Partizip II', 'Perfekt', 'gone'],
    ['ging', 'gehen', 'Präteritum', 'Präteritum', null],
    ['Damit ist der intensive Einsatz digitaler Technologien in der Arbeitswelt gemeint.', 'meinen', 'Präsens', 'Präsens', 'he/she/it is meant'],
  ]) {
    await pause(); const r = await phrase(text); const d = r.det.find((x) => x.verb.infinitive === inf);
    check(text + ': form', d && d.tenses.join(), tenses); check(text + ': table opens on', WB.tableTense(d), table);
    if (en) check(text + ': English', r.english, en);
    console.log('     ' + r.det.map((x) => x.verb.infinitive + ' | ' + x.form + ' | ' + x.persons + ' | ' + x.note).join(' ;; '));
  }
  await pause(); const gem = await phrase('gemeint');
  const gex = await WB.examplesForLookup('gemeint', 'gemeint', gem.analyzed, gem.det, 'en');
  gex.forEach((e) => console.log('     ' + e.german + ' | ' + e.translation + ' | bold: ' + e.matches));
  check('gemeint examples: not "my"', gex.length > 0 && gex.every((e) => !e.matches.some((m) => /^meinen?$/.test(m))), true);
  await pause(); const haus = await WB.analyzeGerman('Häuser');
  const n = haus[0].entries.find((e) => e.type === 'noun');
  check('Häuser → lemma', n.lemma, 'Haus'); check('Häuser → article', WB.nounArticles(n).join(), 'das'); check('Häuser → plural', WB.nounPlural(n), 'Häuser');
  await pause(); const see = await WB.analyzeGerman('See');
  check('See → both articles', see[0].entries.filter((e) => e.type === 'noun').map((e) => WB.nounArticles(e)[0]).sort().join('/'), 'der/die');
  await pause(); const leute = await WB.analyzeGerman('Leute');
  check('Leute → plural only', leute[0].entries[0].genders.join(), 'pl');
  await pause(); const schoen = await WB.analyzeGerman('schön');
  check('schön → comparative', schoen[0].entries.find((e) => e.type === 'adjective').comparative, 'schöner');
  await pause(); const typo = await WB.analyzeGerman('geplannt');
  check('geplannt → correction', typo[0] && typo[0].word, 'geplant');
  await pause(); const adverb = await WB.analyzeGerman('überhaubt');
  check('überhaubt → correction to an adverb', adverb[0] && adverb[0].correctedFrom + ' → ' + adverb[0].word, 'überhaubt → überhaupt');
  check('überhaupt → no correction', (await WB.analyzeGerman('überhaupt')).length, 0);
  check('existing word → no suggestion', await WB.Wiktionary.spellingSuggestion('überhaupt'), null);
  await pause(); const plan = (await WB.analyzeGerman('planen'))[0].entries[0];
  const k2p = WB.tenses(plan).find((t) => t.name === 'Konjunktiv II Perfekt');
  check('planen Konj II Perf ich', k2p.rows[0].form, 'hätte geplant');
  const ev = await WB.englishVerb('planen');
  check('gloss Konj II Perf', WB.gloss('Konjunktiv II Perfekt', ev, 'planen'), 'I would have planned');
  await pause(); const gehen = (await WB.analyzeGerman('gehen'))[0].entries.find((e) => e.type === 'verb');
  check('gehen principal parts', WB.principalParts(gehen), 'ging · ist gegangen');

  // Translation + examples
  const t = await WB.translate('responsibility', 'auto', 'de');
  check('responsibility → German', t.text, 'Verantwortung');
  console.log('     other meanings:', t.alternatives.map((a) => (a.article ? a.article + ' ' : '') + a.word).join(', '));
  // Other meanings in the looked-up language
  check('inflected base word', WB.meaningBase('lief', [['laufen', 'gehen'], ['gehen', 'laufen', 'wandern'], ['laufen']]), 'laufen');
  check('unrelated senses left out', WB.pickMeanings('einstellen', 'einstellen', [['setzen', 'einstellen'], ['einstellen', 'anpassen'], ['mieten', 'einstellen']], new Set(['anpassen'])).join(), 'anpassen');
  for (const [w, from, to, must, not] of [['einstellen', 'de', 'en', 'anpassen', 'mieten'], ['Haus', 'de', 'en', 'das Gebäude', 'Haus'], ['faul', 'de', 'en', 'träge', 'faul'], ['Häuser', 'de', 'en', 'das Gebäude', 'das Haus'], ['responsibility', 'en', 'de', 'obligation', 'responsibility']]) {
    await pause(); const tr = await WB.translate(w, from, to); const m = await WB.sourceMeanings(w, from, tr.reverse); const all = Object.values(m).flat();
    console.log('     ' + w + ':', JSON.stringify(m)); check('own-language meanings of ' + w, all.includes(must) && !all.includes(not), true);
  }
  const an = await WB.analyzeGerman(t.text);
  const ex = await WB.examplesForLookup(t.text, 'responsibility', an, WB.detectTenses(t.text, an), 'en');
  check('examples found', ex.length, 2); ex.forEach((e) => console.log('     ' + e.german + ' | ' + e.translation + ' | bold: ' + e.matches));
  const hp = await phrase('hatte geplant');
  const ex2 = await WB.examplesForLookup('hatte geplant', 'hatte geplant', hp.analyzed, hp.det, 'en');
  check('hatte geplant examples avoid noun Plan', ex2.every((e) => !/\bPlan\b/.test(e.german)), true);
  check('no examples for a sentence', (await WB.examplesForLookup('Das ist gut.', 'Das ist gut.', [], [], 'en')).length, 0);

  const dict = await WB.dictionary('Haus', 'de');
  check('dictionary Haus has meanings', dict.senses.length > 2, true);
  check('dictionary Haus has synonyms', dict.synonyms.length > 2, true);

  // Word of the day matches the Mac app (day 20804 = 2026-12-17: "damit" / "Wer nicht wagt, der nicht gewinnt.")
  const day = new Date(2026, 11, 17, 9, 0);
  check('day number', WB.dayNumber(day), 20804);
  const p = WB.dailyPick(data, day);
  check('word of the day', p.word.word, 'damit'); check('phrase of the day', p.phrase.german, 'Wer nicht wagt, der nicht gewinnt.');
  check('word count', data.words.length, 1025); check('phrase count', data.phrases.length, 385);

  const entry = WB.sheetEntry({ search: 'hatte geplant', fromLang: 'de', translation: 'had planned', toLang: 'en', german: 'hatte geplant', analyzed: hp.analyzed, detected: hp.det });
  check('sheet grammar', entry.grammar, 'planen: plante, hat geplant – Plusquamperfekt (hatte geplant)');
  // Verbs as adjectives
  const formsOf = async (w) => { await pause(); const v = (await WB.analyzeGerman(w))[0].entries.find((e) => e.type === 'verb'); return WB.adjectiveForms(v, WB.EnglishVerb('plan')).map((f) => f.name + ':' + f.stem).join(', '); };
  check('planen as adjective', await formsOf('planen'), 'Partizip I:planend, Partizip II:geplant, zu + Partizip I:zu planend');
  check('anfangen as adjective', await formsOf('anfangen'), 'Partizip I:anfangend, Partizip II:angefangen, zu + Partizip I:anzufangend');
  check('ankommen as adjective (sein-verb: no zu-form)', await formsOf('ankommen'), 'Partizip I:ankommend, Partizip II:angekommen');
  check('lächeln Partizip I', WB.presentParticiple('lächeln'), 'lächelnd');
  check('tun Partizip I', WB.presentParticiple('tun'), 'tuend');
  check('English clean-up', ['getting started', 'I arrive', 'To plan', 'making', 'arriving', 'going'].map(WB.normalizeEnglishVerb).join('|'), 'get started|arrive|plan|make|arrive|go');
  check('English -ing', ['plan', 'make', 'see', 'lie', 'arrive', 'be'].map(WB.ingForm).join('|'), 'planning|making|seeing|lying|arriving|being');
  // Das Gegenteil: textbook pairs first, then Wiktionary; nothing for things without an opposite
  const opp = async (t) => { await pause(); const a = await WB.analyzeGerman(t); const r = await WB.oppositesForLookup(t, t, a, WB.detectTenses(t, a)); return r.map((s) => s.word + ':' + s.main.map((o) => (o.gender ? WB.articleFor(o.gender) + ' ' : '') + o.word).join(',')).join(' '); };
  for (const [t, want] of [['faul', 'faul:fleißig'], ['abweisend', 'abweisend:freundlich,herzlich'], ['der Krieg', 'Krieg:der Frieden'], ['hatte geöffnet', 'öffnen:schließen'],
    ['immer', 'immer:nie,niemals'], ['Tisch', ''], ['Haus', ''], ['planen', ''], ['das ist ein großes Haus', '']]) check('opposite of ' + t, await opp(t), want);
  check('version compare', WB.isNewer('1.10', '1.9') && !WB.isNewer('1.0', '1.0'), true);
  console.log('Wiktionary refusals (429) during the run:', refused);
  console.log(fails ? fails + ' FAILED' : 'all passed');
  process.exit(fails ? 1 : 0);
})();
