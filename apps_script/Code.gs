/**
 * Google Sheet -> Supabase product sync (data feed + keep-alive).
 * Reads columns BY HEADER NAME (any order): "Display Name", "Wholesale", "Final Price", "Image".
 * Adds a "SKU" column automatically (TOY-0001, TOY-0002, ...). Never edit or reuse a SKU.
 * Cost sent to the app = Wholesale. Other costs = Landed cost - Wholesale (delivery, buffer). Selling price = Final Price. Image = picture in the Image cell
 * (or a public https link typed there). Other columns are ignored.
 *
 * Setup: see SETUP_SHEET_SYNC.md. Script properties: SYNC_SECRET, FUNCTION_URL.
 */
var EVERY_DAYS = 1; // keep-alive interval. 1 is safest on the free plan; do not go above 2.
var HOUR = 6;       // runs around 6-7 AM in the script's time zone
var SKU_PREFIX = 'TOY-';

var NAMES = {
  name: ['display name', 'name'],
  cost: ['wholesale', 'wholesale cost', 'cost'],
  price: ['final price', 'price'],
  landed: ['landed cost', 'landed'],
  delivery: ['delivery'],
  image: ['image', 'photo', 'picture'],
  sku: ['sku']
};

function sheet_() {
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  return ss.getSheetByName('Products') || ss.getSheets()[0];
}

function col_(headers, list) {
  for (var i = 0; i < headers.length; i++) {
    if (list.indexOf(String(headers[i]).trim().toLowerCase()) >= 0) return i;
  }
  return -1;
}

/** Gives every named row without a SKU a new unique one. Creates the SKU column if missing. */
function ensureSkus_(sh) {
  var lock = LockService.getScriptLock();
  lock.waitLock(20000);
  try {
    var lastCol = sh.getLastColumn();
    var headers = sh.getRange(1, 1, 1, lastCol).getValues()[0];
    var nameCol = col_(headers, NAMES.name);
    if (nameCol < 0) return;
    var skuCol = col_(headers, NAMES.sku);
    if (skuCol < 0) {
      skuCol = lastCol;
      sh.getRange(1, skuCol + 1).setValue('SKU');
    }
    var last = sh.getLastRow();
    if (last < 2) return;
    var names = sh.getRange(2, nameCol + 1, last - 1, 1).getValues();
    var skuRange = sh.getRange(2, skuCol + 1, last - 1, 1);
    var skus = skuRange.getValues();
    var max = 0;
    skus.forEach(function (r) {
      var m = String(r[0]).match(/(\d+)$/);
      if (m) max = Math.max(max, parseInt(m[1], 10));
    });
    var changed = false;
    for (var i = 0; i < skus.length; i++) {
      if (String(names[i][0]).trim() !== '' && String(skus[i][0]).trim() === '') {
        max++;
        skus[i][0] = SKU_PREFIX + ('0000' + max).slice(-4);
        changed = true;
      }
    }
    if (changed) skuRange.setValues(skus);
  } finally {
    lock.releaseLock();
  }
}

function doGet(e) {
  var props = PropertiesService.getScriptProperties();
  var secret = props.getProperty('SYNC_SECRET');
  if (!secret || !e || !e.parameter || e.parameter.token !== secret) return out_({ error: 'forbidden' });
  var sh = sheet_();
  ensureSkus_(sh);
  var last = sh.getLastRow();
  var lastCol = sh.getLastColumn();
  if (last < 2) return out_({ rows: [] });
  var headers = sh.getRange(1, 1, 1, lastCol).getValues()[0];
  var c = {};
  for (var k in NAMES) c[k] = col_(headers, NAMES[k]);
  var missing = ['name', 'cost', 'price', 'sku'].filter(function (k) { return c[k] < 0; });
  if (missing.length) {
    return out_({ error: 'Sheet header not found for: ' + missing.join(', ') + '. Headers seen: ' + headers.join(' | ') });
  }
  var version = props.getProperty('IMAGE_VERSION') || '1';
  var values = sh.getRange(2, 1, last - 1, lastCol).getValues();
  var rows = values.map(function (r) {
    var img = c.image >= 0 ? r[c.image] : '';
    var url = '';
    var key = '';
    if (img && typeof img === 'object' && typeof img.getContentUrl === 'function') {
      url = img.getContentUrl(); // short-lived link; the server downloads it right away
      key = 'cell:' + version;   // changes only when you run "Refresh all images"
    } else {
      url = String(img || '').trim();
    }
    // Other costs per unit = Landed cost - Wholesale (so delivery + buffer as your sheet works it out).
    // If there is no Landed cost column, the Delivery column is used.
    var wholesale = Number(r[c.cost]);
    var other = 0;
    if (c.landed >= 0) other = Number(r[c.landed]) - wholesale;
    else if (c.delivery >= 0) other = Number(r[c.delivery]);
    if (!isFinite(other) || other < 0) other = 0;
    return [r[c.sku], r[c.name], r[c.cost], r[c.price], url, key, Math.round(other * 100) / 100];
  });
  return out_({ rows: rows });
}

function dailySync() {
  var p = PropertiesService.getScriptProperties();
  var res = UrlFetchApp.fetch(p.getProperty('FUNCTION_URL'), {
    method: 'post',
    contentType: 'application/json',
    headers: { 'x-sync-secret': p.getProperty('SYNC_SECRET') },
    payload: '{}',
    muteHttpExceptions: true
  });
  console.log(res.getResponseCode() + ' ' + res.getContentText());
  // A non-200 throws, so Google emails you the failure notice.
  if (res.getResponseCode() !== 200) throw new Error('Sync failed: ' + res.getContentText());
  return res.getContentText();
}

function installTrigger() {
  ScriptApp.getProjectTriggers().forEach(function (t) {
    if (t.getHandlerFunction() === 'dailySync') ScriptApp.deleteTrigger(t);
  });
  ScriptApp.newTrigger('dailySync').timeBased().everyDays(EVERY_DAYS).atHour(HOUR).create();
}

/** Menu in the sheet: Products sync > Sync now / Assign SKUs / Refresh all images. */
function onOpen() {
  SpreadsheetApp.getUi().createMenu('Products sync')
    .addItem('Assign SKUs now', 'assignSkus')
    .addItem('Sync now', 'syncNowMenu')
    .addItem('Refresh all images', 'refreshImages')
    .addToUi();
}
function assignSkus() { ensureSkus_(sheet_()); SpreadsheetApp.getActive().toast('SKUs assigned'); }
function syncNowMenu() {
  try { SpreadsheetApp.getActive().toast(dailySync().slice(0, 200)); }
  catch (e) { SpreadsheetApp.getUi().alert(String(e)); }
}
function refreshImages() {
  var p = PropertiesService.getScriptProperties();
  p.setProperty('IMAGE_VERSION', String(parseInt(p.getProperty('IMAGE_VERSION') || '1', 10) + 1));
  SpreadsheetApp.getActive().toast('Images will be re-uploaded on the next sync (15 per run).');
}

function out_(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj)).setMimeType(ContentService.MimeType.JSON);
}
