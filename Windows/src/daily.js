// Word & phrase of the day window. Same lists and same daily pick as the Mac app.
'use strict';
/* global WB, WB_DAILY, api */
(function () {
  const $ = (id) => document.getElementById(id);
  const now = new Date();
  const { word, phrase } = WB.dailyPick(WB_DAILY, now);
  const gender = { der: 'm', die: 'f', das: 'n' }[word.article];

  $('date').textContent = now.toLocaleDateString('de-DE', { weekday: 'long', day: 'numeric', month: 'long' });
  $('word').innerHTML = (word.article ? `<span class="art-${gender}">${word.article}</span> ` : '') + escapeHTML(word.word);
  $('forms').textContent = word.forms ? word.kind + ' · ' + word.forms : word.kind;
  $('wordEn').textContent = word.english;
  $('ex').textContent = word.example;
  $('exEn').textContent = word.exampleEnglish;
  $('phrase').textContent = phrase.german;
  $('phraseEn').textContent = phrase.english;
  $('phraseNote').textContent = phrase.note || '';

  $('lookWord').addEventListener('click', () => api.dailyLookup(word.lookupText));
  $('lookPhrase').addEventListener('click', () => api.dailyLookup(phrase.german));
  $('dismiss').addEventListener('click', () => api.dailyClose());
  document.addEventListener('keydown', (e) => { if (e.key === 'Escape' || e.key === 'Enter') api.dailyClose(); });
  $('dismiss').focus();

  function escapeHTML(s) { return s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])); }
  requestAnimationFrame(() => api.dailyResize(document.getElementById('daily').offsetHeight));
})();
