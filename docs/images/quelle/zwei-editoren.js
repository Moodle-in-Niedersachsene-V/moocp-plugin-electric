// Startet zwei Logikeditoren nebeneinander (je in einem eigenen Behälter mit der Option `fuellen`) und je einen Knopf, der
// den Editor mit beende() abbaut. HoererZaehler (zwei-editoren-zaehler.js) hält die Zahl der Hörer an document und window fest.
(function () {
  'use strict';
  const D = window.BILD_DATEN;
  const Z = window.HoererZaehler;
  Z.merke('vor dem Start');

  const optionenA = { fuellen: true, vollbild: true };
  const optionenB = { modus: 'erstellen', fuellen: true, warnungBeimVerlassen: true, beiFertig: async () => {}, beiAbbruch: async () => {} };
  const editoren = {};

  function starte(name, optionen) {
    const behaelter = document.getElementById('editor' + name);
    editoren[name] = LogoEditor.starte(behaelter, D.aufgabe, optionen);
    editoren[name].einpassen();
    document.getElementById('beende' + name).disabled = false;
    document.getElementById('start' + name).disabled = true;
  }

  function beende(name) {
    editoren[name].beende();
    document.getElementById('editor' + name).textContent = '';
    document.getElementById('beende' + name).disabled = true;
    document.getElementById('start' + name).disabled = false;
    Z.merke('nach beende() von ' + name);
  }

  document.getElementById('beendeA').addEventListener('click', () => beende('A'));
  document.getElementById('beendeB').addEventListener('click', () => beende('B'));
  document.getElementById('startA').addEventListener('click', () => { starte('A', optionenA); Z.merke('A neu gestartet'); });
  document.getElementById('startB').addEventListener('click', () => { starte('B', optionenB); Z.merke('B neu gestartet'); });
  starte('A', optionenA);
  starte('B', optionenB);
  window.editorA = editoren.A;
  window.editorB = editoren.B;
  Z.merke('zwei Editoren laufen');
})();
