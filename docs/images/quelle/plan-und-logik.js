// Startet links einen Stromlaufplan-Editor und rechts einen Logikeditor (je mit der Option `fuellen`) und je einen Knopf, der
// den Editor mit beende() abbaut. HoererZaehler (zwei-editoren-zaehler.js) hält die Zahl der Hörer an document und window fest.
(function () {
  'use strict';
  const D = window.BILD_DATEN;
  const Z = window.HoererZaehler;
  const PLAN = '../../../test/stromlaufplan/beispiele/selbsthaltung/aufgabe.json';
  const editoren = {};
  let planAufgabe = null;
  Z.merke('vor dem Start');

  function starte(name) {
    const behaelter = document.getElementById('editor' + name);
    if (name === 'A') editoren.A = window.PlanEditor.starte(behaelter, JSON.parse(JSON.stringify(planAufgabe)), { fuellen: true, vollbild: true });
    else editoren.B = window.LogoEditor.starte(behaelter, D.aufgabe, { fuellen: true });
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

  ['A', 'B'].forEach((n) => {
    document.getElementById('beende' + n).addEventListener('click', () => beende(n));
    document.getElementById('start' + n).addEventListener('click', () => { starte(n); Z.merke(n + ' neu gestartet'); });
  });
  const r = new XMLHttpRequest();
  r.open('GET', PLAN);
  r.onload = () => {
    planAufgabe = JSON.parse(r.responseText);
    starte('A');
    starte('B');
    window.editorA = editoren.A;
    window.editorB = editoren.B;
    Z.merke('zwei Editoren laufen');
  };
  r.send();
})();
