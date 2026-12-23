/* TEKTORIA – pomiar kliknięć (Umami, bez cookies).
   Jak to działa: skrypt nasłuchuje kliknięć na całej stronie. Jeśli kliknięty
   link to plik do pobrania, mail albo profil społecznościowy, wysyła do Umami
   nazwane zdarzenie. Nie blokuje kliknięcia i nie zmienia działania linku.
   Gdy Umami się nie wczyta (np. blokada w przeglądarce), skrypt nic nie robi.

   LICZNIK POBRAŃ: każda aplikacja ma własne zdarzenie, np.
   "pobranie-tek-printall". Liczby widać tylko po zalogowaniu do Umami
   (zakładka Events). Żeby policzyć nową aplikację, wystarczy do linku
   pobierania dopisać atrybut data-app, np.
     <a href="darmowe/tek-stal-demo.zip" download data-app="tek-stal">
   Nazwa w data-app zostaje taka sama przy nowych wersjach pliku.

   WŁASNE KLIKNIĘCIA: tektoria.pl/?licznik=wyl wyłącza liczenie w tej
   przeglądarce, tektoria.pl/?licznik=wl włącza je z powrotem. */
(function () {
  function plik(href) { return href.split(/[?#]/)[0].split('/').pop(); }

  document.addEventListener('click', function (e) {
    if (!window.umami || typeof window.umami.track !== 'function') return;
    var a = e.target && e.target.closest ? e.target.closest('a[href]') : null;
    if (!a) return;
    var h = a.getAttribute('href') || '';
    var app = a.getAttribute('data-app');
    var strona = location.pathname;
    /* Umami przyjmuje nazwy zdarzeń do 50 znaków */
    if (app) window.umami.track(('pobranie-' + app).slice(0, 50), { plik: plik(h), strona: strona });
    else if (/\.pdf([?#]|$)/i.test(h)) window.umami.track('pobranie-pdf', { plik: plik(h), strona: strona });
    else if (/^mailto:/i.test(h)) window.umami.track('klik-email', { strona: strona });
    else if (/facebook\.com/i.test(h)) window.umami.track('klik-facebook', { strona: strona });
    else if (/linkedin\.com/i.test(h)) window.umami.track('klik-linkedin', { strona: strona });
    else if (/#zamow/.test(h)) window.umami.track('klik-zapytaj', { strona: strona });
  });

  var form = document.getElementById('orderForm');
  if (form) form.addEventListener('submit', function () {
    if (window.umami && typeof window.umami.track === 'function') window.umami.track('wyslanie-formularza');
  });

  /* przełącznik liczenia – "umami.disabled" to nazwa z dokumentacji Umami */
  var m = /[?&]licznik=(wyl|wl)(&|$)/.exec(location.search);
  if (!m) return;
  var tekst;
  try {
    if (m[1] === 'wyl') localStorage.setItem('umami.disabled', '1');
    else localStorage.removeItem('umami.disabled');
    tekst = m[1] === 'wyl'
      ? 'Liczenie odwiedzin i pobrań jest wyłączone w tej przeglądarce.'
      : 'Liczenie odwiedzin i pobrań jest włączone w tej przeglądarce.';
  } catch (err) {
    tekst = 'Przeglądarka nie pozwoliła zapisać tego ustawienia.';
  }
  var pasek = document.createElement('div');
  pasek.setAttribute('role', 'status');
  pasek.style.cssText = 'padding:12px 24px;background:#22c3e6;color:#0a1016;font:600 15px sans-serif;text-align:center;';
  pasek.textContent = tekst;
  document.body.insertBefore(pasek, document.body.firstChild);
})();
