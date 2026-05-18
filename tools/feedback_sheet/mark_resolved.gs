// Apps Script bound to the tester feedback Google Sheet.
// Deployed as a web app so /tf can POST a batch of resolutions and flip
// each row's "Resolved?" column to TRUE + write a "Resolution notes" string
// after a feedback PR ships.
//
// Setup:
//   1. Open the feedback Sheet → Extensions → Apps Script.
//   2. Replace the existing Code.gs with this file's contents and save.
//   3. Deploy → Manage deployments → edit the existing entry → Version: New version → Deploy.
//      (The deployment URL stays the same across versions.)
//   4. Sheet must contain columns named exactly: Timestamp, Resolved?, Resolution notes.
//      Resolution notes is optional — if missing, the script still flips Resolved?
//      but skips the note write silently.
//
// Request:  POST { "updates": [{"timestamp": "5/18/2026 13:56:01", "resolution": "..."}, ...] }
//           Legacy:    { "timestamps": ["5/18/2026 13:56:01", ...] } — still accepted,
//                      flips Resolved? without writing a resolution note.
// Response: { ok: true, updated: [...], notFound: [...] }

function doPost(e) {
  var debug = {receivedAt: new Date().toISOString()};
  try {
    debug.rawBody = (e && e.postData && e.postData.contents) ? e.postData.contents : "<no postData>";
    debug.contentType = (e && e.postData && e.postData.type) ? e.postData.type : "<no type>";

    var body = JSON.parse(e.postData.contents);
    debug.parsedKeys = Object.keys(body);

    var updates = body.updates || [];
    if (updates.length === 0 && body.timestamps) {
      updates = body.timestamps.map(function(t) { return {timestamp: t, resolution: ""}; });
    }
    if (updates.length === 0) {
      _logDebug(debug, "no updates provided");
      return _json({ok: false, error: "No updates provided"});
    }

    var sheet = SpreadsheetApp.getActiveSheet();
    var values = sheet.getDataRange().getValues();
    var header = values[0];
    debug.sheetName = sheet.getName();
    debug.header = header;

    var tsCol = header.indexOf("Timestamp");
    var resolvedCol = header.indexOf("Resolved?");
    var notesCol = header.indexOf("Resolution notes");
    debug.cols = {tsCol: tsCol, resolvedCol: resolvedCol, notesCol: notesCol};

    if (tsCol === -1 || resolvedCol === -1) {
      _logDebug(debug, "missing columns");
      return _json({ok: false, error: "Missing Timestamp or Resolved? column"});
    }

    var tz = sheet.getParent().getSpreadsheetTimeZone();
    var wanted = {};
    for (var i = 0; i < updates.length; i++) {
      wanted[updates[i].timestamp] = updates[i].resolution || "";
    }
    debug.wanted = wanted;

    var updated = [];
    var writeAttempts = [];
    for (var r = 1; r < values.length; r++) {
      var raw = values[r][tsCol];
      // Round Date to nearest second before formatting — CSV export and the sheet UI both
      // round half-up to the displayed second, but Utilities.formatDate truncates. Without
      // this, rows whose underlying Date has ≥500ms sub-second precision miss by 1s.
      var key = (raw instanceof Date)
        ? Utilities.formatDate(new Date(Math.round(raw.getTime() / 1000) * 1000), tz, "M/d/yyyy H:mm:ss")
        : String(raw);
      if (wanted.hasOwnProperty(key)) {
        sheet.getRange(r + 1, resolvedCol + 1).setValue(true);
        var noteWritten = false;
        if (notesCol !== -1 && wanted[key]) {
          sheet.getRange(r + 1, notesCol + 1).setValue(wanted[key]);
          noteWritten = true;
        }
        writeAttempts.push({row: r + 1, key: key, note: wanted[key], noteWritten: noteWritten});
        updated.push(key);
      }
    }
    debug.writeAttempts = writeAttempts;
    debug.updated = updated;

    var notFound = [];
    for (var ts in wanted) {
      if (updated.indexOf(ts) === -1) notFound.push(ts);
    }
    debug.notFound = notFound;
    _logDebug(debug, "ok");
    return _json({ok: true, updated: updated, notFound: notFound});
  } catch (err) {
    debug.error = String(err);
    debug.stack = err && err.stack ? String(err.stack) : "";
    _logDebug(debug, "exception");
    return _json({ok: false, error: String(err)});
  }
}

function doGet(e) {
  if (e && e.parameter && e.parameter.debug === "1") {
    var raw = PropertiesService.getScriptProperties().getProperty("lastDebug") || "{}";
    return ContentService.createTextOutput(raw).setMimeType(ContentService.MimeType.JSON);
  }
  return _json({ok: true, message: "POST { updates: [{timestamp, resolution}, ...] } to mark rows resolved. Append ?debug=1 to GET the last POST's diagnostic log."});
}

function _logDebug(debug, status) {
  debug.status = status;
  PropertiesService.getScriptProperties().setProperty("lastDebug", JSON.stringify(debug));
}

function _json(obj) {
  return ContentService
    .createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}
