/**
 * WortBar → Google Sheet logger.
 * Paste this whole file into Extensions → Apps Script of your word-list spreadsheet,
 * set TOKEN, then Deploy → New deployment → Web app (Execute as: Me, Who has access: Anyone).
 * WortBar POSTs every lookup here; the script adds it to the "words i had to look up" tab.
 */

const TOKEN = 'CHANGE-ME';                    // any secret text; type the same text into WortBar's settings
const SPREADSHEET_ID = ''; // only needed if you made the script at script.google.com instead of from the sheet:
                           // paste the long ID from the sheet's address (…/spreadsheets/d/THIS-PART/edit)
const SHEET_GID = null;                       // optional: the tab's number from the address (…#gid=123456)
const SHEET_NAME = 'words i had to look up';  // the tab to write to; created if it doesn't exist

// Columns WortBar fills. Existing columns with these names (any capitalisation) are reused;
// missing ones are added after your last column, so your own columns are never touched.
const COLUMNS = [
  'First looked up', 'Search', 'From', 'Translation', 'To',
  'German', 'Article', 'Word type', 'Grammar', 'Times looked up', 'Last looked up',
];

function doPost(e) {
  try {
    const body = JSON.parse(e.postData.contents);
    if (body.token !== TOKEN) return json({ ok: false, error: 'Wrong token: check WortBar settings' });

    const lock = LockService.getScriptLock();
    lock.waitLock(15000);
    try {
      const sheet = getSheet();
      const cols = ensureHeaders(sheet);
      let added = 0, updated = 0;
      for (const entry of body.entries || []) {
        if (upsert(sheet, cols, entry)) updated++; else added++;
      }
      return json({ ok: true, added: added, updated: updated, sheet: sheet.getName(),
                   url: getSpreadsheet().getUrl() + '#gid=' + sheet.getSheetId() });
    } finally {
      lock.releaseLock();
    }
  } catch (err) {
    return json({ ok: false, error: String(err) });
  }
}

// Visiting the web-app URL in a browser shows this, handy for checking the deployment.
function doGet() {
  const sheet = getSheet();
  return json({ ok: true, message: 'WortBar logger is running', sheet: sheet.getName(),
                url: getSpreadsheet().getUrl() + '#gid=' + sheet.getSheetId() });
}

function getSpreadsheet() {
  const ss = SpreadsheetApp.getActiveSpreadsheet() || (SPREADSHEET_ID && SpreadsheetApp.openById(SPREADSHEET_ID));
  if (!ss) throw new Error('Set SPREADSHEET_ID at the top of the script, or create the script from the sheet (Extensions → Apps Script).');
  return ss;
}

function getSheet() {
  // Works whether the script was made from the sheet (Extensions → Apps Script) or on its own at script.google.com.
  const ss = getSpreadsheet();
  return (SHEET_GID !== null && ss.getSheets().find(s => s.getSheetId() === SHEET_GID))
      || ss.getSheetByName(SHEET_NAME)
      || ss.insertSheet(SHEET_NAME);
}

/** Returns { columnName: columnNumber }, creating any missing header cells. */
function ensureHeaders(sheet) {
  const width = Math.max(sheet.getLastColumn(), 1);
  const header = sheet.getRange(1, 1, 1, width).getValues()[0].map(v => String(v).trim());
  const cols = {};

  if (header.every(h => h === '')) {
    sheet.getRange(1, 1, 1, COLUMNS.length).setValues([COLUMNS]).setFontWeight('bold');
    sheet.setFrozenRows(1);
    COLUMNS.forEach((c, i) => { cols[c] = i + 1; });
    return cols;
  }

  let next = header.length;
  while (next > 0 && header[next - 1] === '') next--;
  next++;
  for (const c of COLUMNS) {
    const i = header.findIndex(h => h.toLowerCase() === c.toLowerCase());
    if (i >= 0) {
      cols[c] = i + 1;
    } else {
      sheet.getRange(1, next).setValue(c).setFontWeight('bold');
      cols[c] = next++;
    }
  }
  return cols;
}

/** Adds a row for a new search, or bumps the counter if it was looked up before. Returns true if updated. */
function upsert(sheet, cols, e) {
  const when = e.date ? new Date(e.date) : new Date();
  const search = String(e.search || '').trim();
  if (!search) return false;

  const lastRow = sheet.getLastRow();
  if (lastRow >= 2) {
    const searches = sheet.getRange(2, cols['Search'], lastRow - 1, 1).getValues();
    const idx = searches.findIndex(r => String(r[0]).trim().toLowerCase() === search.toLowerCase());
    if (idx >= 0) {
      const row = idx + 2;
      const countCell = sheet.getRange(row, cols['Times looked up']);
      countCell.setValue((Number(countCell.getValue()) || 1) + 1);
      sheet.getRange(row, cols['Last looked up']).setValue(when);
      return true;
    }
  }

  const values = {
    'First looked up': when,
    'Search': search,
    'From': e.from || '',
    'Translation': e.translation || '',
    'To': e.to || '',
    'German': e.german || '',
    'Article': e.article || '',
    'Word type': e.wordType || '',
    'Grammar': e.grammar || '',
    'Times looked up': 1,
    'Last looked up': when,
  };
  const width = Math.max(...Object.values(cols));
  const row = new Array(width).fill('');
  for (const c of COLUMNS) row[cols[c] - 1] = values[c];
  sheet.appendRow(row);
  return false;
}

function json(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj)).setMimeType(ContentService.MimeType.JSON);
}
