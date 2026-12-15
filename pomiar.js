/* TEKTORIA – pomiar kliknięć (Umami, bez cookies).
   Jak to działa: nasłuchuje kliknięć na całej stronie. Jeśli kliknięty link
   to pobranie pliku, mail albo profil społecznościowy, wysyła do Umami
   nazwane zdarzenie. Nie blokuje kliknięcia i nie zmienia działania linku.
   Gdy Umami się nie wczyta (np. blokada w przeglądarce), skrypt nic nie robi. */
(function () {
  function plik(href) { return href.split('?')[0].split('/').pop(); }
  document.addEventListener('click', function (e) {
    if (!window.umami || typeof window.umami.track !== 'function') return;
    var a = e.target && e.target.closest ? e.target.closest('a[href]') : null;
    if (!a) return;
    var h = a.getAttribute('href') || '';
    var strona = location.pathname;
    if (/\.lsp(\?|$)/i.test(h)) window.umami.track('pobranie-lsp', { plik: plik(h), strona: strona });
    else if (/\.pdf(\?|$)/i.test(h)) window.umami.track('pobranie-pdf', { plik: plik(h), strona: strona });
    else if (/^mailto:/i.test(h)) window.umami.track('klik-email', { strona: strona });
    else if (/facebook\.com/i.test(h)) window.umami.track('klik-facebook', { strona: strona });
    else if (/linkedin\.com/i.test(h)) window.umami.track('klik-linkedin', { strona: strona });
    else if (/#zamow/.test(h)) window.umami.track('klik-zapytaj', { strona: strona });
  });
  var form = document.getElementById('orderForm');
  if (form) form.addEventListener('submit', function () {
    if (window.umami && typeof window.umami.track === 'function') window.umami.track('wyslanie-formularza');
  });
})();
