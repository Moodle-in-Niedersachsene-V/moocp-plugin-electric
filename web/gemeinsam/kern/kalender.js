/*
 * Kalender der Simulationszeit.
 *
 * Läuft unverändert in Node (require) und im Browser und in QuickJS (global ElektroKalender).
 * Kalenderzeit ist die Zahl der Millisekunden seit 2000-01-01T00:00:00, ohne Zeitzone und Sommerzeit: Schaltuhren
 * sollen auf jedem Rechner und in jeder Prüfung dasselbe rechnen. Date dient deshalb nur als Kalenderrechner in UTC;
 * die Uhr des Rechners wird hier nie gelesen.
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) module.exports = fabrik();
  else wurzel.ElektroKalender = fabrik();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  const NULLPUNKT = Date.UTC(2000, 0, 1);
  /** Erster und letzter Zeitpunkt, den man eingeben kann: 2000-01-01T00:00:00 bis 2099-12-31T23:59:59.999. */
  const MIN = 0;
  const MAX = Date.UTC(2100, 0, 1) - NULLPUNKT - 1;
  const TAGE = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
  const FELDER = ['jahr', 'monat', 'tag', 'stunde', 'minute', 'sekunde'];

  const zwei = (n) => String(n).padStart(2, '0');
  const uhrzeit = (t) => zwei(t.stunde) + ':' + zwei(t.minute) + ':' + zwei(t.sekunde);

  /** Zeitpunkt → {jahr, monat, tag, stunde, minute, sekunde, wochentag (1 = Montag)}; Bruchteile einer Sekunde entfallen. */
  function teile(ms) {
    const d = new Date(NULLPUNKT + ms);
    return {
      jahr: d.getUTCFullYear(), monat: d.getUTCMonth() + 1, tag: d.getUTCDate(),
      stunde: d.getUTCHours(), minute: d.getUTCMinutes(), sekunde: d.getUTCSeconds(),
      wochentag: ((d.getUTCDay() + 6) % 7) + 1,
    };
  }

  /** Teile wie von `teile` (ohne Wochentag) → Zeitpunkt, oder null, wenn es ihn zwischen MIN und MAX nicht gibt. */
  function ausTeilen(t) {
    if (!t || !FELDER.every((f) => Number.isInteger(t[f]))) return null;
    const ms = Date.UTC(t.jahr, t.monat - 1, t.tag, t.stunde, t.minute, t.sekunde) - NULLPUNKT;
    if (!(ms >= MIN && ms <= MAX)) return null;
    // Date.UTC rollt Überläufe weiter (31.02. → März): Nur unverändert zurückgelesene Teile gibt es wirklich.
    const zurueck = teile(ms);
    return FELDER.every((f) => zurueck[f] === t[f]) ? ms : null;
  }

  /** 'JJJJ-MM-TTTHH:MM:SS' → Zeitpunkt oder null. */
  function ausText(text) {
    const m = typeof text === 'string' && /^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d):(\d\d)$/.exec(text);
    if (!m) return null;
    const [jahr, monat, tag, stunde, minute, sekunde] = m.slice(1).map(Number);
    return ausTeilen({ jahr, monat, tag, stunde, minute, sekunde });
  }

  /** Zeitpunkt → 'JJJJ-MM-TTTHH:MM:SS' (Gegenstück zu ausText). */
  function alsText(ms) {
    const t = teile(ms);
    return t.jahr + '-' + zwei(t.monat) + '-' + zwei(t.tag) + 'T' + uhrzeit(t);
  }

  /** Zeitpunkt für Menschen: 'Mo 02.03.2026 07:59:50'. */
  function anzeige(ms) {
    const t = teile(ms);
    return TAGE[t.wochentag - 1] + ' ' + zwei(t.tag) + '.' + zwei(t.monat) + '.' + t.jahr + ' ' + uhrzeit(t);
  }

  /** Die Ortszeit eines Date-Objekts als Kalenderzeit (mit Millisekunden), auf MIN bis MAX begrenzt. */
  function vonOrtszeit(date) {
    const ms = Date.UTC(date.getFullYear(), date.getMonth(), date.getDate(),
      date.getHours(), date.getMinutes(), date.getSeconds(), date.getMilliseconds()) - NULLPUNKT;
    return Math.min(MAX, Math.max(MIN, ms));
  }

  return { MIN, MAX, ausText, alsText, teile, ausTeilen, anzeige, vonOrtszeit };
});
