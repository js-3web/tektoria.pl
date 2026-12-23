;;; ============================================================
;;; TEK-STAL FREE  v1.9  (TEKTORIA)
;;; Wersja darmowa: do 20 pozycji w jednym zestawieniu (ZESTPRC, ZESTPRX, SUMAPR).
;;; ------------------------------------------------------------
;;; DARMOWE: mozna uzywac bez ograniczen, takze w pracy zawodowej.
;;; Prosze nie zmieniac programu i go nie sprzedawac.
;;; Wyniki sprawdza projektant. Uwagi: kontakt@tektoria.pl
;;; Autor: Jaroslaw Sarafin, TEKTORIA, https://tektoria.pl
;;; ------------------------------------------------------------
;;; dawne nazwy pliku: k-tools_stal.lsp, wczesniej STAL_JS.LSP
;;;  v0.9.1: obsluga polowek dwuteownikow 1/2 IPN/IPE/HEA/HEB/HEM
;;;  v0.9.2: FIXPR (przepiecie skopiowanych ZPR/OPR do najblizszego NPR) + autonumeracja NPR
;;;          (masa = profil macierzysty / 2, oznaczenie "1/2 IPE 300")
;;;  v0.9.4: SKALAPR - mnoznik skali wstawianych blokow (sesyjny, domyslnie 1.0)
;;;  v1.0:   zmiana nazwy pliku na k-tools_stal.lsp (bez zmian funkcjonalnych)
;;;  v1.1:   autogeneracja blokow STAL_JS_* przy pierwszym uzyciu komendy
;;;          (szablon DWG zbedny); nowa komenda STALVER
;;;  v1.2:   SUMAPR - opis "SUMA CALKOWITA (...)" z width factor 0.6
;;;  v1.3:   KTMENU - wspolne menu K-Tools (PROFIL + STAL) w pasku menu
;;;  v1.4:   KTMENU - dodatkowo pasek narzedzi z ikonami (BMP w %APPDATA%\K-Tools)
;;;  v1.5:   ikony wbudowane w skrypt (auto-generacja BMP, bez pytania o plik)
;;;  v1.6:   zapis ikon binarnie przez COM ADODB.Stream (fix: builidy gubiace bajt 0)
;;;  v1.7:   fix COM: kroki wykonywane osobno - cytowana lambda z lokalnymi
;;;          ( / stm sa) nie dziala w vl-catch-all-apply na ZWCAD 2022
;;;  v1.8:   menu i pasek dynamiczne - pozycje tylko dla zaladowanych komend
;;;  v1.9:   SUMAPR nie liczy juz tabel usunietych z rysunku;
;;;          poprawiona baza mas (IPE 330/600, IPN 280/320/380, HEM 650, UPN,
;;;          teowniki); rury prostokatne wg EN 10219-2 zal. B
;;; System polautomatycznego opisu profili stalowych + zestawienie
;;; Zgodnosc: ZWCAD 2022 (build 2023.10+)
;;; ------------------------------------------------------------
;;; KOMENDY:
;;;   NPR     - wstaw blok glowny STAL_JS_NPR (zrodlo danych)
;;;   OPR     - wstaw opis (sam numer) - klik w NPR, potem punkty
;;;   ZPR     - wstaw wiersz zestawienia - klik w NPR
;;;   REGPR   - odswiez wszystkie ZPR/OPR wg ich zrodlowych NPR
;;;   ZESTPRC - generuj tabele stali w rysunku (CAD)
;;;   ZESTPRX - generuj tabele stali w Excelu (COM, fallback CSV)
;;;   SKALAPR - ustaw mnoznik skali wstawianych blokow (np. 0,5 dla 1:10)
;;; ------------------------------------------------------------
;;; Bloki STAL_JS_* tworza sie automatycznie przy pierwszym uzyciu
;;; komendy (entmake); istniejace definicje w rysunku maja pierwszenstwo.
;;; Powiazanie ZPR/OPR -> NPR po HANDLE (atrybut ukryty _SRC).
;;; ============================================================

(vl-load-com)

;;; --- Stale globalne ---
(setq *PS-WAR*   "K-OPISY")     ;; warstwa opisow
(setq *PS-WAR-TAB* "K-STAL-TAB");; warstwa tabel zestawien (ZESTPRC + SUMAPR)
;; wersja darmowa: najwieksza liczba pozycji w jednym zestawieniu
(setq *PS-LIMIT* 20)
(setq *PS-RHO*   7850.0)        ;; gestosc stali [kg/m3]
(setq *PS-B-NPR* "STAL_JS_NPR")
(setq *PS-B-OPR* "STAL_JS_OPR")
(setq *PS-B-ZPR* "STAL_JS_ZPR")

;; Stempel SUMAPR: ukryty TEXT z surowymi danymi tabeli (mnoznik, %, prety).
;; Prefiks znacznika + separatory bezpieczne (nie wystepuja w symbolach profili
;; ani nie sa znakami sterujacymi CAD): @ = sekcje, $ = prety, ! = pola preta.
(setq *PS-STEMP-PFX* "#SUMAPR#v1@")   ;; prefiks + wersja formatu
(setq *PS-TYT-ZBIOR* "ZESTAWIENIE ZBIORCZE STALI")  ;; tytul tabeli zbiorczej (do pomijania)

;; Mnoznik skali wstawianych blokow profili (NPR/OPR/ZPR).
;; 1.0 = wielkosc bazowa bloku. Ustawiana komenda SKALAPR.
;; Sesyjna: po ponownym wczytaniu skryptu / otwarciu CAD wraca na 1.0.
(if (not *PS-SCALE*) (setq *PS-SCALE* 1.0))

(setq *PS-MASY* (list
  (cons "C100" 10.6) (cons "C120" 13.4) (cons "C140" 16.0) (cons "C160" 18.8) 
  (cons "C180" 22.0) (cons "C200" 25.3) (cons "C220" 29.4) (cons "C240" 33.2) 
  (cons "C260" 37.9) (cons "C280" 41.8) (cons "C30" 4.27) (cons "C300" 46.2) 
  (cons "C320" 59.5) (cons "C350" 60.6) (cons "C380" 63.1) (cons "C40" 4.88) 
  (cons "C400" 71.8) (cons "C50" 5.59) (cons "C65" 7.09) (cons "C80" 8.64) 
  (cons "HEA100" 16.7) (cons "HEA1000" 272.0) (cons "HEA120" 19.9) 
  (cons "HEA140" 24.7) (cons "HEA160" 30.4) (cons "HEA180" 35.5) 
  (cons "HEA200" 42.3) (cons "HEA220" 50.5) (cons "HEA240" 60.3) 
  (cons "HEA260" 68.2) (cons "HEA280" 76.4) (cons "HEA300" 88.3) 
  (cons "HEA320" 97.6) (cons "HEA340" 105.0) (cons "HEA360" 112.0) 
  (cons "HEA400" 125.0) (cons "HEA450" 140.0) (cons "HEA500" 155.0) 
  (cons "HEA550" 166.0) (cons "HEA600" 178.0) (cons "HEA650" 190.0) 
  (cons "HEA700" 204.0) (cons "HEA800" 224.0) (cons "HEA900" 252.0) 
  (cons "HEB100" 20.4) (cons "HEB1000" 314.0) (cons "HEB120" 26.7) 
  (cons "HEB140" 33.7) (cons "HEB160" 42.6) (cons "HEB180" 51.2) 
  (cons "HEB200" 61.3) (cons "HEB220" 71.5) (cons "HEB240" 83.2) 
  (cons "HEB260" 93.0) (cons "HEB280" 103.0) (cons "HEB300" 117.0) 
  (cons "HEB320" 127.0) (cons "HEB340" 134.0) (cons "HEB360" 142.0) 
  (cons "HEB400" 155.0) (cons "HEB450" 171.0) (cons "HEB500" 187.0) 
  (cons "HEB550" 199.0) (cons "HEB600" 212.0) (cons "HEB650" 225.0) 
  (cons "HEB700" 241.0) (cons "HEB800" 262.0) (cons "HEB900" 291.0) 
  (cons "HEM100" 41.8) (cons "HEM1000" 348.7) (cons "HEM120" 52.1) 
  (cons "HEM140" 63.2) (cons "HEM160" 76.2) (cons "HEM180" 88.9) 
  (cons "HEM200" 103.0) (cons "HEM220" 117.0) (cons "HEM240" 157.0) 
  (cons "HEM260" 172.0) (cons "HEM280" 189.0) (cons "HEM300" 238.0) 
  (cons "HEM320" 245.0) (cons "HEM340" 248.0) (cons "HEM360" 251.0) 
  (cons "HEM400" 256.0) (cons "HEM450" 263.0) (cons "HEM500" 270.3) 
  (cons "HEM550" 278.2) (cons "HEM600" 285.5) (cons "HEM700" 300.7) 
  (cons "HEM800" 317.4) (cons "HEM900" 332.5) (cons "IPE100" 8.1) 
  (cons "IPE120" 10.4) (cons "IPE140" 12.9) (cons "IPE160" 15.8) 
  (cons "IPE180" 18.8) (cons "IPE200" 22.4) (cons "IPE220" 26.2) 
  (cons "IPE240" 30.7) (cons "IPE270" 36.1) (cons "IPE300" 42.2) 
  (cons "IPE330" 49.1) (cons "IPE360" 57.1) (cons "IPE400" 66.3) 
  (cons "IPE450" 77.6) (cons "IPE500" 90.7) (cons "IPE550" 106.0) 
  (cons "IPE80" 6.0) (cons "IPN100" 8.34) (cons "IPN120" 11.1) 
  (cons "IPN140" 14.3) (cons "IPN160" 17.9) (cons "IPN180" 21.9) 
  (cons "IPN200" 26.2) (cons "IPN220" 31.1) (cons "IPN240" 36.2) 
  (cons "IPN260" 41.9) (cons "IPN300" 54.2) (cons "IPN340" 68.0) 
  (cons "IPN360" 76.1) (cons "IPN400" 92.4) (cons "IPN450" 115.0) 
  (cons "IPN500" 141.0) (cons "IPN550" 167.0) (cons "IPN80" 5.94)
  (cons "IPN280" 47.9) (cons "IPN320" 61) (cons "IPN380" 83.98) (cons "IPE600" 122.4) (cons "HEM650" 293.4) 
  (cons "L100X10" 15.04) (cons "L100X12" 17.83) (cons "L100X8" 12.18) 
  (cons "L120X10" 18.2) (cons "L120X12" 21.62) (cons "L120X8" 14.71) 
  (cons "L150X10" 22.98) (cons "L150X12" 27.35) (cons "L150X15" 33.77) 
  (cons "L200X16" 48.5) (cons "L200X20" 59.93) (cons "L20X3" 0.8785) 
  (cons "L25X3" 1.114) (cons "L30X3" 1.363) (cons "L30X4" 1.779) 
  (cons "L35X4" 2.093) (cons "L40X4" 2.417) (cons "L40X5" 2.974) 
  (cons "L45X4" 2.742) (cons "L45X5" 3.378) (cons "L50X5" 3.77) 
  (cons "L50X6" 4.469) (cons "L60X5" 4.568) (cons "L60X6" 5.423) 
  (cons "L60X8" 7.088) (cons "L65X7" 6.827) (cons "L70X6" 6.38) 
  (cons "L70X7" 7.377) (cons "L75X6" 6.867) (cons "L75X8" 9.002) 
  (cons "L80X10" 11.86) (cons "L80X6" 7.338) (cons "L80X8" 9.63) 
  (cons "L90X7" 9.608) (cons "L90X9" 12.18) (cons "LU100X50X6" 6.851) 
  (cons "LU100X50X7" 7.926) (cons "LU100X50X8" 8.986) (cons "LU100X65X7" 8.766) 
  (cons "LU100X65X8" 9.944) (cons "LU100X65X9" 11.11) (cons "LU100X75X10" 13.04) 
  (cons "LU100X75X7" 9.316) (cons "LU100X75X8" 10.57) (cons "LU100X75X9" 11.81) 
  (cons "LU120X80X10" 15.02) (cons "LU120X80X12" 17.81) 
  (cons "LU120X80X8" 12.16) (cons "LU125X75X10" 15.0) (cons "LU125X75X8" 12.14) 
  (cons "LU125X75X9" 13.58) (cons "LU130X65X10" 14.59) (cons "LU130X65X8" 11.81) 
  (cons "LU130X65X9" 13.21) (cons "LU150X100X10" 18.96) 
  (cons "LU150X100X12" 22.54) (cons "LU150X75X10" 16.96) 
  (cons "LU150X75X12" 20.15) (cons "LU150X75X9" 15.34) 
  (cons "LU150X90X10" 18.16) (cons "LU150X90X12" 21.58) 
  (cons "LU150X90X9" 16.42) (cons "LU200X100X10" 22.95) 
  (cons "LU200X100X12" 27.32) (cons "LU200X100X15" 33.75) 
  (cons "LU200X150X12" 32.03) (cons "LU200X150X15" 39.64) 
  (cons "LU45X30X4" 2.25) (cons "LU45X30X5" 2.769) (cons "LU60X30X5" 3.367) 
  (cons "LU60X30X6" 3.987) (cons "LU60X40X5" 3.77) (cons "LU60X40X6" 4.469) 
  (cons "LU65X50X5" 4.359) (cons "LU65X50X6" 5.175) (cons "LU65X50X8" 6.761) 
  (cons "LU75X50X6" 5.659) (cons "LU75X50X7" 6.538) (cons "LU75X50X8" 7.402) 
  (cons "LU80X60X6" 6.365) (cons "LU80X60X7" 7.362) (cons "LU80X60X8" 8.344) 
  (cons "PK10" 0.78) (cons "PK12" 1.13) (cons "PK14" 1.54) (cons "PK16" 2.01) 
  (cons "PK18" 2.54) (cons "PK20" 3.14) (cons "PK22" 3.8) (cons "PK25" 4.91) 
  (cons "PK28" 6.15) (cons "PK30" 7.06) (cons "PK32" 8.04) (cons "PK35" 9.62) 
  (cons "PK40" 12.56) (cons "PK45" 15.9) (cons "PK50" 19.62) 
  (cons "PK55" 23.75) (cons "PK60" 28.26) (cons "PK65" 33.17) 
  (cons "PK70" 38.46) (cons "PK75" 44.16) (cons "PK8" 0.5) 
  (cons "PK80" 50.24) (cons "PL100X10" 7.85) (cons "PL100X12" 9.42) 
  (cons "PL100X15" 11.78) (cons "PL100X20" 15.7) (cons "PL100X6" 4.71) 
  (cons "PL100X8" 6.28) (cons "PL120X10" 9.42) (cons "PL120X12" 11.3) 
  (cons "PL120X15" 14.13) (cons "PL120X20" 18.84) (cons "PL120X8" 7.54) 
  (cons "PL150X10" 11.78) (cons "PL150X12" 14.13) (cons "PL150X15" 17.66) 
  (cons "PL150X20" 23.55) (cons "PL150X25" 29.44) (cons "PL150X8" 9.42) 
  (cons "PL200X10" 15.7) (cons "PL200X12" 18.84) (cons "PL200X15" 23.55) 
  (cons "PL200X20" 31.4) (cons "PL200X25" 39.25) (cons "PL200X30" 47.1) 
  (cons "PL20X4" 0.63) (cons "PL20X5" 0.78) (cons "PL20X6" 0.94) 
  (cons "PL25X4" 0.78) (cons "PL25X5" 0.98) (cons "PL25X6" 1.18) 
  (cons "PL30X4" 0.94) (cons "PL30X5" 1.18) (cons "PL30X6" 1.41) 
  (cons "PL30X8" 1.88) (cons "PL40X10" 3.14) (cons "PL40X4" 1.26) 
  (cons "PL40X5" 1.57) (cons "PL40X6" 1.88) (cons "PL40X8" 2.51) 
  (cons "PL50X10" 3.93) (cons "PL50X12" 4.71) (cons "PL50X5" 1.96) 
  (cons "PL50X6" 2.35) (cons "PL50X8" 3.14) (cons "PL60X10" 4.71) 
  (cons "PL60X12" 5.65) (cons "PL60X6" 2.83) (cons "PL60X8" 3.77) 
  (cons "PL70X10" 5.5) (cons "PL70X12" 6.59) (cons "PL70X6" 3.3) 
  (cons "PL70X8" 4.4) (cons "PL80X10" 6.28) (cons "PL80X12" 7.54) 
  (cons "PL80X15" 9.42) (cons "PL80X6" 3.77) (cons "PL80X8" 5.02) 
  ;; --- PRETY OKRAGLE GLADKIE (PO) wg tabeli konsorcjumstali.pl ---
  ;;     50 srednic Ø10-Ø130. Symbol %%c<d> (Ø<d>) mapuje sie na "PO<d>".
  (cons "PO10" 0.62) (cons "PO12" 0.88) (cons "PO13" 1.04) (cons "PO14" 1.21)
  (cons "PO15" 1.39) (cons "PO16" 1.58) (cons "PO18" 2.0) (cons "PO20" 2.47)
  (cons "PO22" 2.98) (cons "PO24" 3.55) (cons "PO25" 3.85) (cons "PO26" 4.17)
  (cons "PO27" 4.49) (cons "PO28" 4.83) (cons "PO30" 5.55) (cons "PO32" 6.31)
  (cons "PO33" 6.71) (cons "PO34" 7.13) (cons "PO35" 7.55) (cons "PO36" 7.99)
  (cons "PO37" 8.44) (cons "PO38" 8.9) (cons "PO40" 9.87) (cons "PO42" 10.9)
  (cons "PO43" 11.4) (cons "PO45" 12.5) (cons "PO46" 13.0) (cons "PO47" 13.6)
  (cons "PO48" 14.2) (cons "PO50" 15.4) (cons "PO52" 16.7) (cons "PO53" 17.3)
  (cons "PO55" 18.7) (cons "PO58" 20.7) (cons "PO60" 22.2) (cons "PO63" 24.4)
  (cons "PO65" 26.0) (cons "PO70" 30.2) (cons "PO73" 32.8) (cons "PO75" 34.6)
  (cons "PO78" 37.4) (cons "PO80" 39.4) (cons "PO85" 44.5) (cons "PO90" 49.9)
  (cons "PO95" 55.6) (cons "PO100" 61.7) (cons "PO105" 68.0) (cons "PO110" 74.6)
  (cons "PO120" 88.8) (cons "PO130" 104)
  (cons "R114.3X4.0" 10.88) (cons "R114.3X5.0" 13.48) (cons "R114.3X6.3" 16.78) 
  (cons "R139.7X5.0" 16.61) (cons "R139.7X6.3" 20.73) (cons "R168.3X5.0" 20.14) 
  (cons "R168.3X6.3" 25.17) (cons "R168.3X8.0" 31.63) (cons "R21.3X2.0" 0.9519) 
  (cons "R21.3X2.6" 1.199) (cons "R21.3X3.2" 1.428) (cons "R219.1X10.0" 51.57) 
  (cons "R219.1X6.3" 33.06) (cons "R219.1X8.0" 41.65) (cons "R26.9X2.0" 1.228) 
  (cons "R26.9X2.6" 1.558) (cons "R26.9X3.2" 1.87) (cons "R273.0X10.0" 64.86) 
  (cons "R273.0X6.3" 41.44) (cons "R273.0X8.0" 52.28) (cons "R323.9X10.0" 77.41) 
  (cons "R323.9X8.0" 62.32) (cons "R33.7X2.6" 1.994) (cons "R33.7X3.2" 2.407) 
  (cons "R33.7X4.0" 2.93) (cons "R355.6X10.0" 85.23) (cons "R355.6X8.0" 68.58) 
  (cons "R406.4X10.0" 97.76) (cons "R42.4X2.6" 2.552) (cons "R42.4X3.2" 3.094) 
  (cons "R42.4X4.0" 3.788) (cons "R457.0X10.0" 110.2) (cons "R48.3X2.6" 2.93) 
  (cons "R48.3X3.2" 3.559) (cons "R48.3X4.0" 4.37) (cons "R508.0X10.0" 122.8) 
  (cons "R60.3X3.2" 4.506) (cons "R60.3X4.0" 5.554) (cons "R60.3X5.0" 6.819) 
  (cons "R76.1X3.2" 5.753) (cons "R76.1X4.0" 7.112) (cons "R76.1X5.0" 8.767) 
  (cons "R88.9X3.6" 7.573) (cons "R88.9X4.0" 8.375) (cons "R88.9X5.0" 10.35) 
  (cons "RBS101.6X10.0" 22.59) (cons "RBS101.6X5.0" 11.91) 
  (cons "RBS101.6X6.3" 14.81) (cons "RBS101.6X8.0" 18.47) 
  (cons "RBS114.3X10.0" 25.72) (cons "RBS114.3X12.5" 31.38) 
  (cons "RBS114.3X5.0" 13.48) (cons "RBS114.3X6.3" 16.78) 
  (cons "RBS114.3X8.0" 20.97) (cons "RBS139.7X10.0" 31.99) 
  (cons "RBS139.7X12.5" 39.21) (cons "RBS139.7X5.0" 16.61) 
  (cons "RBS139.7X6.3" 20.73) (cons "RBS139.7X8.0" 25.98) 
  (cons "RBS168.3X10.0" 39.04) (cons "RBS168.3X12.5" 48.03) 
  (cons "RBS168.3X6.3" 25.17) (cons "RBS168.3X8.0" 31.63) 
  (cons "RBS193.7X10.0" 45.3) (cons "RBS193.7X6.3" 29.12) 
  (cons "RBS193.7X8.0" 36.64) (cons "RBS21.3X3.2" 1.43) 
  (cons "RBS21.3X4.0" 1.71) (cons "RBS219.1X10.0" 51.57) 
  (cons "RBS219.1X12.5" 63.69) (cons "RBS219.1X6.3" 33.06) 
  (cons "RBS219.1X8.0" 41.65) (cons "RBS244.5X10.0" 57.83) 
  (cons "RBS244.5X12.5" 71.52) (cons "RBS244.5X8.0" 46.66) 
  (cons "RBS26.9X3.2" 1.87) (cons "RBS26.9X4.0" 2.26) 
  (cons "RBS26.9X5.0" 2.7) (cons "RBS273.0X10.0" 64.86) 
  (cons "RBS273.0X12.5" 80.3) (cons "RBS273.0X8.0" 52.28) 
  (cons "RBS323.9X10.0" 77.41) (cons "RBS323.9X12.5" 95.99) 
  (cons "RBS323.9X8.0" 62.32) (cons "RBS33.7X3.2" 2.41) 
  (cons "RBS33.7X4.0" 2.93) (cons "RBS33.7X5.0" 3.54) 
  (cons "RBS33.7X6.3" 4.26) (cons "RBS355.6X10.0" 85.23) 
  (cons "RBS355.6X12.5" 105.77) (cons "RBS406.4X10.0" 97.76) 
  (cons "RBS406.4X12.5" 121.43) (cons "RBS42.4X3.6" 3.44) 
  (cons "RBS42.4X4.0" 3.79) (cons "RBS42.4X5.0" 4.61) 
  (cons "RBS42.4X6.3" 5.61) (cons "RBS457.0X10.0" 110.24) 
  (cons "RBS457.0X12.5" 137.03) (cons "RBS48.3X3.6" 3.97) 
  (cons "RBS48.3X4.0" 4.37) (cons "RBS48.3X5.0" 5.34) 
  (cons "RBS48.3X6.3" 6.53) (cons "RBS508.0X10.0" 122.81) 
  (cons "RBS508.0X12.5" 152.75) (cons "RBS60.3X4.0" 5.55) 
  (cons "RBS60.3X5.0" 6.82) (cons "RBS60.3X6.3" 8.39) 
  (cons "RBS60.3X8.0" 10.32) (cons "RBS76.1X4.0" 7.11) 
  (cons "RBS76.1X5.0" 8.77) (cons "RBS76.1X6.3" 10.84) 
  (cons "RBS76.1X8.0" 13.44) (cons "RBS88.9X10.0" 19.46) 
  (cons "RBS88.9X4.0" 8.38) (cons "RBS88.9X5.0" 10.35) 
  (cons "RBS88.9X6.3" 12.83) (cons "RBS88.9X8.0" 15.96) 
  (cons "RHS100X30X3.0" 5.658) (cons "RHS100X30X4.0" 7.338) 
  (cons "RHS100X40X3.0" 6.129) (cons "RHS100X40X4.0" 7.966) 
  (cons "RHS100X40X5.0" 9.7) (cons "RHS100X50X3.0" 6.6) 
  (cons "RHS100X50X4.0" 8.594) (cons "RHS100X50X5.0" 10.48) 
  (cons "RHS100X60X4.0" 9.222) (cons "RHS100X60X5.0" 11.27) 
  (cons "RHS100X80X4.0" 10.48) (cons "RHS100X80X5.0" 12.84) 
  (cons "RHS100X80X6.0" 15.1) (cons "RHS100X80X8.0" 18.87) 
  (cons "RHS120X40X3.0" 7.071) (cons "RHS120X40X4.0" 9.222) 
  (cons "RHS120X40X5.0" 11.27) (cons "RHS120X50X3.0" 7.542) 
  (cons "RHS120X50X4.0" 9.85) (cons "RHS120X50X5.0" 12.05) 
  (cons "RHS120X60X4.0" 10.48) (cons "RHS120X60X5.0" 12.84) 
  (cons "RHS120X80X4.0" 11.73) (cons "RHS120X80X5.0" 14.41) 
  (cons "RHS120X80X6.0" 16.98) (cons "RHS140X100X5.0" 17.55) 
  (cons "RHS140X100X6.0" 20.75) (cons "RHS140X100X8.0" 26.41) 
  (cons "RHS140X60X4.0" 11.73) (cons "RHS140X60X5.0" 14.41) 
  (cons "RHS140X60X6.0" 16.98) (cons "RHS140X80X4.0" 12.99) 
  (cons "RHS140X80X5.0" 15.98) (cons "RHS140X80X6.0" 18.87) 
  (cons "RHS140X80X8.0" 23.9) (cons "RHS150X100X10.0" 33.41) 
  (cons "RHS150X100X4.0" 14.87) (cons "RHS150X100X5.0" 18.33) 
  (cons "RHS150X100X6.0" 21.69) (cons "RHS150X100X8.0" 27.67) 
  (cons "RHS150X50X4.0" 11.73) (cons "RHS150X50X5.0" 14.41) 
  (cons "RHS150X75X5.0" 16.37) (cons "RHS150X75X6.0" 19.34) 
  (cons "RHS150X75X8.0" 24.53) (cons "RHS160X80X4.0" 14.25) 
  (cons "RHS160X80X5.0" 17.55) (cons "RHS160X80X6.0" 20.75) 
  (cons "RHS160X90X5.0" 18.33) (cons "RHS160X90X6.0" 21.69) 
  (cons "RHS160X90X8.0" 27.67) (cons "RHS180X100X10.0" 38.12) 
  (cons "RHS180X100X5.0" 20.69) (cons "RHS180X100X6.0" 24.52) 
  (cons "RHS180X100X8.0" 31.43) (cons "RHS180X80X5.0" 19.12) 
  (cons "RHS180X80X6.0" 22.63) (cons "RHS180X80X8.0" 28.92) 
  (cons "RHS200X100X10.0" 41.26) (cons "RHS200X100X5.0" 22.26) 
  (cons "RHS200X100X6.0" 26.4) (cons "RHS200X100X8.0" 33.95) 
  (cons "RHS200X120X6.0" 28.29) (cons "RHS200X120X8.0" 36.46) 
  (cons "RHS200X150X10.0" 49.11) (cons "RHS200X150X6.0" 31.11) 
  (cons "RHS200X150X8.0" 40.23) (cons "RHS200X70X5.0" 19.9) 
  (cons "RHS200X70X6.0" 23.58) (cons "RHS200X80X5.0" 20.69) 
  (cons "RHS200X80X6.0" 24.52) (cons "RHS200X80X8.0" 31.43) 
  (cons "RHS250X100X10.0" 49.11) (cons "RHS250X100X6.0" 31.11) 
  (cons "RHS250X100X8.0" 40.23) (cons "RHS250X150X10.0" 56.96) 
  (cons "RHS250X150X6.0" 35.82) (cons "RHS250X150X8.0" 46.51) 
  (cons "RHS250X200X10.0" 64.81) (cons "RHS250X200X8.0" 52.79) 
  (cons "RHS300X100X10.0" 56.96) (cons "RHS300X150X10.0" 64.81) 
  (cons "RHS300X150X8.0" 52.79) (cons "RHS300X200X10.0" 72.66) 
  (cons "RHS300X200X8.0" 59.07) (cons "RHS30X15X2.0" 1.207) 
  (cons "RHS30X20X2.0" 1.364) (cons "RHS30X20X2.5" 1.64) 
  (cons "RHS350X150X10.0" 72.66) (cons "RHS350X200X10.0" 80.51) 
  (cons "RHS400X200X10.0" 88.36) (cons "RHS400X200X12.0" 103.7) 
  (cons "RHS400X200X8.0" 71.63) (cons "RHS40X20X2.0" 1.678) 
  (cons "RHS40X20X2.5" 2.032) (cons "RHS40X20X3.0" 2.361) 
  (cons "RHS40X25X2.5" 2.229) (cons "RHS40X25X3.0" 2.597) 
  (cons "RHS40X30X2.5" 2.425) (cons "RHS40X30X3.0" 2.832) 
  (cons "RHS40X30X4.0" 3.57) (cons "RHS450X200X10.0" 96.21) 
  (cons "RHS500X200X10.0" 104.1) (cons "RHS500X300X10.0" 119.8) 
  (cons "RHS50X20X2.5" 2.425) (cons "RHS50X20X3.0" 2.832) 
  (cons "RHS50X25X2.5" 2.621) (cons "RHS50X25X3.0" 3.068) 
  (cons "RHS50X30X2.5" 2.817) (cons "RHS50X30X3.0" 3.303) 
  (cons "RHS60X30X2.5" 3.21) (cons "RHS60X30X3.0" 3.774) 
  (cons "RHS60X30X4.0" 4.826) (cons "RHS60X40X2.5" 3.602) 
  (cons "RHS60X40X3.0" 4.245) (cons "RHS60X40X4.0" 5.454) 
  (cons "RHS70X30X3.0" 4.245) (cons "RHS70X30X4.0" 5.454) 
  (cons "RHS70X40X3.0" 4.716) (cons "RHS70X40X4.0" 6.082) 
  (cons "RHS70X40X5.0" 7.345) (cons "RHS80X20X2.5" 3.602) 
  (cons "RHS80X20X3.0" 4.245) (cons "RHS80X40X3.0" 5.187) 
  (cons "RHS80X40X4.0" 6.71) (cons "RHS80X40X5.0" 8.13) 
  (cons "RHS80X40X6.0" 9.446) (cons "RHS80X60X3.0" 6.129) 
  (cons "RHS80X60X4.0" 7.966) (cons "RHS80X60X5.0" 9.7) 
  (cons "RHS90X50X3.0" 6.129) (cons "RHS90X50X4.0" 7.966) 
  (cons "RHS90X50X5.0" 9.7) (cons "RHS90X50X6.0" 11.33) 
  (cons "SHS100X10.0" 25.56) (cons "SHS100X4.0" 11.73) 
  (cons "SHS100X5.0" 14.41) (cons "SHS100X6.0" 16.98) (cons "SHS100X8.0" 21.39) 
  (cons "SHS120X10.0" 31.84) (cons "SHS120X3.0" 10.84) 
  (cons "SHS120X5.0" 17.55) (cons "SHS120X6.0" 20.75) (cons "SHS120X8.0" 26.41) 
  (cons "SHS140X10.0" 38.12) (cons "SHS140X12.0" 43.38) 
  (cons "SHS140X4.0" 16.76) (cons "SHS140X5.0" 20.69) (cons "SHS140X6.0" 24.52) 
  (cons "SHS140X8.0" 31.43) (cons "SHS150X10.0" 41.26) 
  (cons "SHS150X12.0" 47.15) (cons "SHS150X5.0" 22.26) (cons "SHS150X6.0" 26.4) 
  (cons "SHS150X8.0" 33.95) (cons "SHS160X10.0" 44.4) 
  (cons "SHS160X12.0" 50.91) (cons "SHS160X6.0" 28.29) 
  (cons "SHS160X8.0" 36.46) (cons "SHS16X1.5" 0.6375) (cons "SHS16X2.0" 0.7983) 
  (cons "SHS175X10.0" 49.11) (cons "SHS175X12.0" 56.57) 
  (cons "SHS175X5.0" 26.18) (cons "SHS175X6.0" 31.11) 
  (cons "SHS175X8.0" 40.23) (cons "SHS180X10.0" 50.68) 
  (cons "SHS180X12.0" 58.45) (cons "SHS180X6.0" 32.05) (cons "SHS180X8.0" 41.48) 
  (cons "SHS200X10.0" 56.96) (cons "SHS200X12.0" 65.99) 
  (cons "SHS200X16.0" 83.82) (cons "SHS200X6.0" 35.82) 
  (cons "SHS200X8.0" 46.51) (cons "SHS20X1.5" 0.8259) (cons "SHS20X2.0" 1.05) 
  (cons "SHS20X2.5" 1.247) (cons "SHS220X10.0" 63.24) 
  (cons "SHS220X12.0" 73.52) (cons "SHS220X16.0" 93.86) 
  (cons "SHS220X6.0" 39.59) (cons "SHS220X8.0" 51.53) 
  (cons "SHS250X10.0" 72.66) (cons "SHS250X12.0" 84.83) 
  (cons "SHS250X16.0" 108.9) (cons "SHS250X8.0" 59.07) 
  (cons "SHS25X1.5" 1.061) (cons "SHS25X2.0" 1.364) (cons "SHS25X2.5" 1.64) 
  (cons "SHS25X3.0" 1.89) (cons "SHS260X10.0" 75.8) 
  (cons "SHS260X12.0" 88.59) (cons "SHS260X16.0" 114.0) 
  (cons "SHS260X8.0" 61.58) (cons "SHS300X10.0" 88.36) 
  (cons "SHS300X12.0" 103.7) (cons "SHS300X14.0" 119.1) 
  (cons "SHS300X16.0" 134.1) (cons "SHS300X8.0" 71.63) (cons "SHS30X1.5" 1.297) 
  (cons "SHS30X2.0" 1.678) (cons "SHS30X2.5" 2.032) (cons "SHS30X3.0" 2.361) 
  (cons "SHS350X10.0" 104.1) (cons "SHS350X12.0" 122.5) 
  (cons "SHS350X14.0" 141.1) (cons "SHS350X16.0" 159.2) 
  (cons "SHS35X2.0" 1.992) (cons "SHS35X2.5" 2.425) (cons "SHS35X3.0" 2.832) 
  (cons "SHS35X4.0" 3.57) (cons "SHS400X10.0" 119.8) 
  (cons "SHS400X12.0" 141.3) (cons "SHS400X16.0" 184.3) 
  (cons "SHS40X2.5" 2.817) (cons "SHS40X3.0" 3.303) (cons "SHS40X4.0" 4.198) 
  (cons "SHS45X2.5" 3.21) (cons "SHS45X3.0" 3.774) (cons "SHS45X4.0" 4.826) 
  (cons "SHS45X5.0" 5.775) (cons "SHS50X2.5" 3.602) (cons "SHS50X3.0" 4.245) 
  (cons "SHS50X4.0" 5.454) (cons "SHS50X5.0" 6.56) (cons "SHS60X2.5" 4.387) 
  (cons "SHS60X3.0" 5.187) (cons "SHS60X4.0" 6.71) (cons "SHS60X5.0" 8.13) 
  (cons "SHS70X4.0" 7.966) (cons "SHS70X5.0" 9.7) (cons "SHS80X4.0" 9.222) 
  (cons "SHS80X5.0" 11.27) (cons "SHS80X6.0" 13.21) (cons "SHS90X3.0" 8.013) 
  (cons "SHS90X4.0" 10.48) (cons "SHS90X5.0" 12.84) (cons "SHS90X6.0" 15.1) 
  (cons "SHS90X8.0" 18.87) (cons "T100" 16.4) (cons "T120" 23.2) 
  (cons "T140" 31.3) (cons "T20" 0.88) (cons "T25" 1.29) (cons "T30" 1.77) 
  (cons "T35" 2.33) (cons "T40" 2.96) (cons "T45" 3.67) (cons "T50" 4.44) 
  (cons "T60" 6.23) (cons "T70" 8.32) (cons "T80" 10.7) (cons "T90" 13.4) 
  (cons "UPE100" 9.82) (cons "UPE120" 12.1) (cons "UPE140" 14.5) 
  (cons "UPE160" 17.0) (cons "UPE180" 19.7) (cons "UPE200" 22.8) 
  (cons "UPE220" 26.6) (cons "UPE240" 30.2) (cons "UPE270" 35.2) 
  (cons "UPE300" 44.4) (cons "UPE330" 53.2) (cons "UPE360" 61.2) 
  (cons "UPE400" 72.2) (cons "UPE80" 7.9) 
))

;;; ============================================================
;;; FUNKCJE POMOCNICZE (definiowane PRZED komendami)
;;; ============================================================

;;; --- Odetnij od poczatku ciag cyfr/kropki (16MM -> 16), reszte porzuc ---
(defun ps:tnk-mm (s / i c out)
  (setq out "" i 1)
  (while (and (<= i (strlen s))
              (wcmatch (setq c (substr s i 1)) "[0-9.]"))
    (setq out (strcat out c))
    (setq i (1+ i)))
  out)

;;; --- Normalizacja symbolu: wielkie litery, bez spacji, przecinek->kropka ---
;;;     Dodatkowo: pret okragly gladki zapisany jako %%c<d> / Ø<d> / FI<d> / FI <d>
;;;     mapowany na klucz "PO<d>" (pret okragly) - tozsamy z baza PO.
;;;     Odcina koncowke jednostkowa "MM" (np. %%c16mm -> PO16).
(defun ps:norm (s / i c out)
  (setq out "" i 1)
  (while (<= i (strlen s))
    (setq c (substr s i 1))
    (cond ((= c " ") nil)
          ((= c ",") (setq out (strcat out ".")))
          (t (setq out (strcat out c))))
    (setq i (1+ i)))
  (setq out (strcase out))
  ;; --- rozpoznanie preta okraglego gladkiego -> prefiks "PO" ---
  ;; Wyzwalacze: %%C<d> (tak wpisuje uzytkownik, CAD wyswietla Ø) oraz FI<d>.
  ;; Nie dopasowujemy literalu "Ø" (zawodny w wcmatch przy roznym kodowaniu) -
  ;; %%C jest i tak zapisem zrodlowym w atrybucie.
  (cond
    ((wcmatch out "%%C[0-9]*") (setq out (strcat "PO" (ps:tnk-mm (substr out 4)))))
    ((wcmatch out "FI[0-9]*")  (setq out (strcat "PO" (ps:tnk-mm (substr out 3)))))
  )
  out)

;;; --- Zamiana przecinka na kropke (do parsowania liczb) ---
(defun ps:c2d (s / i c out)
  (setq out "" i 1)
  (while (<= i (strlen s))
    (setq c (substr s i 1))
    (setq out (strcat out (if (= c ",") "." c)))
    (setq i (1+ i)))
  out)

;;; --- Zamiana kropki na przecinek (do wyswietlania PL) ---
(defun ps:d2c (s / i c out)
  (setq out "" i 1)
  (while (<= i (strlen s))
    (setq c (substr s i 1))
    (setq out (strcat out (if (= c ".") "," c)))
    (setq i (1+ i)))
  out)

;;; --- String -> liczba (uwzglednia przecinek, "-"/"?"/"" -> nil) ---
(defun ps:num (s)
  (if (null s) nil
    (progn
      (setq s (ps:c2d s))
      (if (or (= s "") (= s "-") (= s "?")) nil (atof s)))))

;;; --- Liczba -> string PL z n miejscami po przecinku ---
(defun ps:fmt (x n)
  (ps:d2c (rtos x 2 n)))

;;; --- Rozbij string na liste podstringow wg 1-znakowego separatora ---
(defun ps:split (s sep / out i c cur)
  (setq out '() cur "" i 1)
  (while (<= i (strlen s))
    (setq c (substr s i 1))
    (if (= c sep)
      (progn (setq out (cons cur out)) (setq cur ""))
      (setq cur (strcat cur c)))
    (setq i (1+ i)))
  (setq out (cons cur out))
  (reverse out))

;;; --- Budowa stempla SUMAPR: dane tabeli -> jeden string ---
;;; rows = lista (NR SYMBOL DLUGOSC ILOSC MMB M1 MC STAL) - surowe stringi z atrybutow.
;;; Format: #SUMAPR#v1@ilz@proc@ NR!SYM!DL!IL!MMB!M1!MC!STAL $ NR!... $ ...
(defun ps:stempel-buduj (ilz proc rows / body pret)
  (setq body "")
  (foreach r rows
    (setq pret (strcat (ps:s (nth 0 r)) "!" (ps:s (nth 1 r)) "!"
                       (ps:s (nth 2 r)) "!" (ps:s (nth 3 r)) "!"
                       (ps:s (nth 4 r)) "!" (ps:s (nth 5 r)) "!"
                       (ps:s (nth 6 r)) "!" (ps:s (nth 7 r))))
    (setq body (if (= body "") pret (strcat body "$" pret))))
  (strcat *PS-STEMP-PFX* (itoa ilz) "@" (rtos proc 2 2) "@" body))

;;; --- pomocnik: cokolwiek -> string (nil -> "") ---
(defun ps:s (x)
  (cond ((null x) "") ((= (type x) 'STR) x) ((= (type x) 'INT) (itoa x))
        ((= (type x) 'REAL) (rtos x 2 4)) (t (vl-princ-to-string x))))

;;; --- Czy string s zaczyna sie od prefiksu pfx (odporne na znaki specjalne) ---
;;; NIE uzywamy wcmatch: prefiks stempla zawiera # i @, ktore w wcmatch sa
;;; znakami specjalnymi (#=cyfra, @=litera) i psuja dopasowanie.
(defun ps:pfx? (s pfx)
  (and s (>= (strlen s) (strlen pfx))
       (= (substr s 1 (strlen pfx)) pfx)))

;;; --- Parsowanie stempla: string -> (ilz proc rows) lub nil ---
(defun ps:stempel-parsuj (s / body sek ilz proc rows)
  (if (ps:pfx? s *PS-STEMP-PFX*)
    (progn
      (setq body (substr s (1+ (strlen *PS-STEMP-PFX*))))  ;; po prefiksie
      (setq sek (ps:split body "@"))   ;; (ilz proc prety)
      (setq ilz (atoi (nth 0 sek)))
      (setq proc (atof (ps:c2d (nth 1 sek))))
      (setq rows '())
      (if (and (nth 2 sek) (/= (nth 2 sek) ""))
        (foreach chunk (ps:split (nth 2 sek) "$")
          (setq rows (cons (ps:split chunk "!") rows))))
      (list ilz proc (reverse rows)))
    nil))

;;; --- Substring od pierwszej cyfry (odcina prefiks literowy) ---
(defun ps:od-cyfry (s / i)
  (setq i 1)
  (while (and (<= i (strlen s))
              (not (wcmatch (substr s i 1) "[0-9]")))
    (setq i (1+ i)))
  (substr s i))

;;; --- Rozbij string "100X3.0" na liste liczb wg "X" ---
(defun ps:split-x (s / out cur i c)
  (setq out '() cur "" i 1)
  (while (<= i (strlen s))
    (setq c (substr s i 1))
    (if (= c "X")
      (progn (if (/= cur "") (setq out (append out (list (atof cur))))) (setq cur ""))
      (setq cur (strcat cur c)))
    (setq i (1+ i)))
  (if (/= cur "") (setq out (append out (list (atof cur)))))
  out)

;;; --- Masa rury zamknietej SHS/RHS wg EN 10219 (Ro=2t, Ri=t) [kg/m] ---
;; narozniki wg EN 10219-2 zal. B: r zewn. 2,0t (t<=6), 2,5t (6<t<=10), 3,0t (t>10); r wewn. = r zewn. - t
(defun ps:g-hss (h b t / a k)
  (setq k (cond ((<= t 6.0) 3.0) ((<= t 10.0) 4.0) (T 5.0)))
  (setq a (- (- (* 2.0 t (+ h b)) (* 4.0 t t)) (* (- 4.0 pi) k t t)))
  (* a 1e-6 *PS-RHO*))

;;; --- Masa rury okraglej Dxt [kg/m] ---
(defun ps:g-ro (d t / a)
  (setq a (* (/ pi 4.0) (- (* d d) (* (- d (* 2.0 t)) (- d (* 2.0 t))))))
  (* a 1e-6 *PS-RHO*))

;;; --- Lookup masy [kg/m] z bazy (z aliasem UPN->C) ---
(defun ps:g-baza (norm / g rdz)
  (setq g (cdr (assoc norm *PS-MASY*)))
  (if (and (null g) (wcmatch norm "UPN*"))
    (setq g (cdr (assoc (strcat "C" (substr norm 4)) *PS-MASY*))))
  ;; POLOWKA dwuteownika: "1/2IPE300" -> masa IPE300 z bazy / 2
  (if (and (null g) (wcmatch norm "1/2*"))
    (progn
      (setq rdz (substr norm 4))            ; odetnij prefiks "1/2"
      (setq g (cdr (assoc rdz *PS-MASY*)))
      (if g (setq g (/ g 2.0)))))
  g)

;;; --- Fallback: policz mase [kg/m] ze wzoru wg typu, nil gdy sie nie da ---
(defun ps:g-wzor (norm / rdz d)
  (cond
    ((wcmatch norm "SHS*")
      (setq d (ps:split-x (ps:od-cyfry norm)))
      (if (= (length d) 2) (ps:g-hss (car d) (car d) (cadr d))))
    ((wcmatch norm "RHS*")
      (setq d (ps:split-x (ps:od-cyfry norm)))
      (if (= (length d) 3) (ps:g-hss (car d) (cadr d) (caddr d))))
    ((or (wcmatch norm "RBS*") (wcmatch norm "R[0-9]*"))
      (setq d (ps:split-x (ps:od-cyfry norm)))
      (if (= (length d) 2) (ps:g-ro (car d) (cadr d))))
    ((wcmatch norm "PL*")
      (setq d (ps:split-x (ps:od-cyfry norm)))
      (if (= (length d) 2) (* (car d) (cadr d) 1e-6 *PS-RHO*)))
    ((wcmatch norm "PO*")
      (setq d (ps:split-x (ps:od-cyfry norm)))
      (if (= (length d) 1) (* (/ pi 4.0) (car d) (car d) 1e-6 *PS-RHO*)))
    ((wcmatch norm "PK*")
      (setq d (ps:split-x (ps:od-cyfry norm)))
      (if (= (length d) 1) (* (car d) (car d) 1e-6 *PS-RHO*)))
    (t nil)))

;;; --- Glowny solver mas ---
;;; Zwraca liste: (mmb-str m1-str mc-str flaga)
;;; flaga: "OK" baza | "CALC" wzor | "BL" blacha | "?" nieznany
(defun ps:masy (symbol dlugosc ilosc / norm g L m1 mc d)
  (setq norm (ps:norm symbol))
  (cond
    ;; --- BLACHA: bl.AxBxC -> masa 1 szt z 3 wymiarow ---
    ((wcmatch norm "BL*")
      (setq d (ps:split-x (ps:od-cyfry norm)))
      (if (= (length d) 3)
        (progn
          (setq m1 (* (car d) (cadr d) (caddr d) 1e-9 *PS-RHO*))
          (setq mc (* m1 ilosc))
          (list "-" (ps:fmt m1 2) (ps:fmt mc 2) "BL"))
        (list "?" "?" "?" "?")))
    ;; --- PROFIL: masa [kg/m] z bazy lub wzoru ---
    (t
      (setq g (ps:g-baza norm))
      (if (null g) (setq g (ps:g-wzor norm)))
      (if g
        (progn
          (setq L (ps:num dlugosc))
          (if L
            (progn
              (setq m1 (* g (/ L 1000.0)))
              (setq mc (* m1 ilosc))
              (list (ps:fmt g 2) (ps:fmt m1 2) (ps:fmt mc 2)
                    (if (ps:g-baza norm) "OK" "CALC")))
            ;; brak dlugosci dla profilu liczonego na mb -> ostrzezenie
            (list (ps:fmt g 2) "?" "?" "?")))
        (list "?" "?" "?" "?")))))

;;; --- Zalozenie warstwy (entmake + tblsearch) ---
(defun ps:layer (nm col)
  (if (not (tblsearch "LAYER" nm))
    (entmake (list '(0 . "LAYER") '(100 . "AcDbSymbolTableRecord")
                   '(100 . "AcDbLayerTableRecord") (cons 2 nm)
                   (cons 70 0) (cons 62 col) '(6 . "Continuous"))))
  nm)

;;; --- Dynamiczny dobor stylu tekstu (preferuj ISO dla tabeli) ---
(defun ps:style ()
  (cond ((tblsearch "STYLE" "ISO") "ISO")
        ((tblsearch "STYLE" "Standard") "Standard")
        ((tblsearch "STYLE" "STANDARD") "STANDARD")
        (t "")))

;;; ============================================================
;;; AUTOGENERACJA BLOKOW (v1.1) - bloki STAL_JS_* tworza sie
;;; same przy pierwszym uzyciu komendy; szablon DWG zbedny.
;;; Geometria odtworzona 1:1 ze zrzutu SPRAWDZBLK (2026-07-14).
;;; ============================================================

;;; --- Styl tekstu: zapewnij istnienie (utworz z fontem), fallback ps:style ---
(defun ps:blk-styl (nm fnt)
  (if (tblsearch "STYLE" nm)
    nm
    (progn
      (entmake (list '(0 . "STYLE") '(100 . "AcDbSymbolTableRecord")
                     '(100 . "AcDbTextStyleTableRecord")
                     (cons 2 nm) (cons 3 fnt)
                     '(70 . 0) '(40 . 0.0) '(41 . 1.0)
                     '(50 . 0.0) '(71 . 0) '(42 . 2.5)))
      (if (tblsearch "STYLE" nm) nm (ps:style)))))

;;; --- Elementy skladowe definicji bloku ---
(defun ps:blk-circ (cx cy r)
  (entmake (list '(0 . "CIRCLE") '(8 . "0")
                 (list 10 cx cy 0.0) (cons 40 r))))

(defun ps:blk-pline2 (x1 y1 x2 y2)
  (entmake (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") '(8 . "0")
                 '(100 . "AcDbPolyline") '(90 . 2) '(70 . 0) '(43 . 0.0)
                 (list 10 x1 y1) (list 10 x2 y2))))

(defun ps:blk-txt (tx x y h st wf)
  (entmake (list '(0 . "TEXT") '(8 . "0")
                 (list 10 x y 0.0) (cons 40 h) (cons 1 tx)
                 (cons 7 (ps:blk-styl st (if (= st "ARIAL") "arial.ttf" "isocp.shx")))
                 (cons 41 wf) '(50 . 0.0) '(72 . 0) '(73 . 0)
                 (list 11 0.0 0.0 0.0))))

(defun ps:blk-att (tag pr df lay col x y ax ay h st jh jv fl wf / el)
  (setq el (list '(0 . "ATTDEF") (cons 8 lay)
                 (list 10 x y 0.0) (cons 40 h) (cons 1 df)
                 (cons 3 pr) (cons 2 tag) (cons 70 fl)
                 (cons 41 wf)
                 (cons 7 (ps:blk-styl st (if (= st "ARIAL") "arial.ttf" "isocp.shx")))
                 (cons 72 jh) (cons 74 jv)
                 (list 11 ax ay 0.0)))
  (if col (setq el (append el (list (cons 62 col)))))
  (entmake el))

;;; --- Wspolna grafika NPR/OPR: okrag + 4 znaczniki cwiartek ---
(defun ps:blk-kolko ()
  (ps:blk-pline2 0.0 0.0 0.0 0.0)
  (ps:blk-circ -5.76 0.0 5.76)
  (ps:blk-pline2 -11.52 0.0 -11.52 0.0)
  (ps:blk-pline2 -5.76 5.76 -5.76 5.76)
  (ps:blk-pline2 -5.76 -5.76 -5.76 -5.76))

;;; --- Definicje blokow (dane ze zrzutu SPRAWDZBLK) ---
(defun ps:make-blok (nm)
  (ps:layer "DEFPOINTS" 7)
  (cond
    ((= nm *PS-B-NPR*)
     (entmake (list '(0 . "BLOCK") (cons 2 nm) '(70 . 2) '(10 0.0 0.0 0.0)))
     (ps:blk-kolko)
     (ps:blk-att "NR" "Numer profilu" "1" "0" 3
                 -7.6247 -3.0 -5.76 0.0 6.0 "ARIAL" 1 2 0 0.8)
     (ps:blk-att "SYMBOL" "Opis profilu" "SHS100x3,0" "DEFPOINTS" nil
                 -28.4596 4.9962 -13.1023 4.9962 3.0 "ISO" 2 0 0 0.7)
     (ps:blk-att "DLUGOSC" "Dlugosc [mm] blacha [-]" "1000" "DEFPOINTS" nil
                 -19.4453 0.4978 -13.1383 0.4978 3.0 "ISO" 2 0 0 0.7)
     (ps:blk-att "ILOSC" "Sztuk [szt]" "1" "DEFPOINTS" nil
                 -14.715 -3.3811 -13.1383 -3.3811 3.0 "ISO" 2 0 0 0.7)
     (ps:blk-att "STAL" "Gatunek stali" "S235JR" "DEFPOINTS" nil
                 -22.4733 -7.7628 -13.1383 -7.7628 3.0 "ISO" 2 0 0 0.7)
     (entmake '((0 . "ENDBLK") (8 . "0"))))
    ((= nm *PS-B-OPR*)
     (entmake (list '(0 . "BLOCK") (cons 2 nm) '(70 . 2) '(10 0.0 0.0 0.0)))
     (ps:blk-kolko)
     (ps:blk-att "NR" "Numer profilu" "1" "0" nil
                 -7.6247 -3.0 -5.76 0.0 6.0 "ARIAL" 1 2 0 0.8)
     (ps:blk-att "_SRC" "" "" "DEFPOINTS" nil
                 -12.7805 -1.3289 -12.7805 -1.3289 3.0 "ISO" 2 0 1 0.7)
     (entmake '((0 . "ENDBLK") (8 . "0"))))
    ((= nm *PS-B-ZPR*)
     (entmake (list '(0 . "BLOCK") (cons 2 nm) '(70 . 2) '(10 0.0 0.0 0.0)))
     (ps:blk-circ -5.76 0.0 5.76)
     (ps:blk-att "NR" "Kopia z NPR" "1" "0" nil
                 -7.6247 -3.0 -5.76 0.0 6.0 "ARIAL" 1 2 0 0.8)
     (ps:blk-pline2 55.1626 0.0 0.0 0.0)
     (ps:blk-att "SYMBOL" "Kopia z NPR" "SHS100x3,0" "0" nil
                 17.4091 1.4411 41.9806 1.4411 4.8 "ISO" 2 0 0 0.7)
     (ps:blk-att "DLUGOSC" "Kopia z NPR" "1000" "0" nil
                 9.6243 -5.7981 0.0 0.0 4.8 "ISO" 0 0 0 0.7)
     (ps:blk-att "ILOSC" "Kopia z NPR" "1" "0" nil
                 41.8065 -5.7797 0.0 0.0 4.8 "ISO" 0 0 0 0.7)
     (ps:blk-att "MMB" "Liczy LISP (masa kg/mb lub -)" "4,50" "DEFPOINTS" nil
                 -17.9903 4.3224 -12.3856 4.3224 3.0 "ISO" 2 0 0 0.7)
     (ps:blk-att "M1" "Liczy LISP (masa 1szt)" "9,00" "DEFPOINTS" nil
                 -17.9579 0.3645 -12.3532 0.3645 3.0 "ISO" 2 0 0 0.7)
     (ps:blk-att "MC" "Liczy LISP (masa calk)" "9,00" "DEFPOINTS" nil
                 -17.9355 -3.5431 -12.3308 -3.5431 3.0 "ISO" 2 0 0 0.7)
     (ps:blk-att "STAL" "Kopia z NPR" "S235JR" "DEFPOINTS" nil
                 -21.5312 -7.4435 -12.1961 -7.4435 3.0 "ISO" 2 0 0 0.7)
     (ps:blk-att "_SRC" "Handle NPR" "" "DEFPOINTS" nil
                 -12.223 -11.4661 -12.223 -11.4661 3.0 "ISO" 2 0 1 0.7)
     (ps:blk-txt "L=" 2.5382 -5.7854 4.8 "ISO" 0.7)
     (ps:blk-txt "szt." 33.167 -5.7854 4.8 "ISO" 0.7)
     (entmake '((0 . "ENDBLK") (8 . "0"))))))

;;; --- Zapewnij istnienie bloku: jest -> T, nie ma -> utworz ---
(defun ps:blk-ensure (nm)
  (if (not (tblsearch "BLOCK" nm))
    (ps:make-blok nm))
  (if (tblsearch "BLOCK" nm) T nil))

;;; --- Odczyt wartosci atrybutu po TAG ---
(defun ps:get-att (en tag / sub sed v)
  (setq v nil tag (strcase tag) sub (entnext en))
  (while (and sub (not v)
              (/= (cdr (assoc 0 (setq sed (entget sub)))) "SEQEND"))
    (if (and (= (cdr (assoc 0 sed)) "ATTRIB")
             (= (strcase (cdr (assoc 2 sed))) tag))
      (setq v (cdr (assoc 1 sed))))
    (setq sub (entnext sub)))
  v)

;;; --- Zapis wartosci atrybutu po TAG ---
(defun ps:set-att (en tag val / sub sed done)
  (setq tag (strcase tag) done nil sub (entnext en))
  (while (and sub (not done)
              (/= (cdr (assoc 0 (setq sed (entget sub)))) "SEQEND"))
    (if (and (= (cdr (assoc 0 sed)) "ATTRIB")
             (= (strcase (cdr (assoc 2 sed))) tag))
      (progn
        (setq sed (subst (cons 1 val) (assoc 1 sed) sed))
        (entmod sed) (entupd sub) (setq done t)))
    (setq sub (entnext sub)))
  done)

;;; --- Wstaw blok na warstwe K-OPISY, zwroc ename INSERT ---
(defun ps:insert (name pt / oda orq ocl en)
  (if (not (ps:blk-ensure name))
    (progn
      (alert (strcat "Nie udalo sie utworzyc definicji bloku " name "!\n"
                     "Zglos problem lub wczytaj szablon z blokami STAL_JS_*."))
      nil)
    (progn
      (ps:layer *PS-WAR* 7)
      (setq oda (getvar "ATTDIA") orq (getvar "ATTREQ") ocl (getvar "CLAYER"))
      (setvar "ATTDIA" 0) (setvar "ATTREQ" 0) (setvar "CLAYER" *PS-WAR*)
      (command "_.-INSERT" name pt *PS-SCALE* *PS-SCALE* 0.0)
      (setvar "ATTDIA" oda) (setvar "ATTREQ" orq) (setvar "CLAYER" ocl)
      (entlast))))

;;; --- Pytanie tekstowe z wartoscia domyslna ---
(defun ps:ask (p def / s)
  (setq s (getstring t
            (strcat "\n" p
              (if (and def (/= def "")) (strcat " <" def ">") "") ": ")))
  (if (= s "") def s))

;;; --- Weryfikacja: czy wskazany ename to blok NPR ---
(defun ps:is-npr (en / ed)
  (and en (setq ed (entget en))
       (= (cdr (assoc 0 ed)) "INSERT")
       (= (strcase (cdr (assoc 2 ed))) (strcase *PS-B-NPR*))))

;;; --- pomocnicze Excel COM (Range "A1" + Value2 + wariant) ---
(defun ps:xlcol (c) (chr (+ 64 c)))            ;; 1->A ... 8->H
(defun ps:xladr (r c) (strcat (ps:xlcol c) (itoa r)))
(defun ps:xlput (ws r c v)
  (vlax-put-property
    (vlax-get-property ws "Range" (ps:xladr r c))
    "Value2"
    (vlax-make-variant (if (null v) "" v))))
;; v jako string -> jesli liczbowy zwroc liczbe (przecinek OK), inaczej string
(defun ps:val (s / n)
  (if (and s (setq n (ps:num s))) n (if s s "")))
;; ustaw format komorek - probuje 4 metody (Local/zwykly x wariant/string)
;; us = kod z kropka ("0.00"), loc = kod z przecinkiem ("0,00")
(defun ps:xlfmt (ws rng us loc / r)
  (setq r (vlax-get-property ws "Range" rng))
  (vl-catch-all-apply (function (lambda () (vlax-put-property r "NumberFormatLocal" (vlax-make-variant loc)))))
  (vl-catch-all-apply (function (lambda () (vlax-put-property r "NumberFormat" (vlax-make-variant us)))))
  (vl-catch-all-apply (function (lambda () (vlax-put-property r "NumberFormatLocal" loc))))
  (vl-catch-all-apply (function (lambda () (vlax-put-property r "NumberFormat" us)))))
;; generyczny put wlasciwosci jako wariant, non-fatal
(defun ps:xlsetp (obj prop v)
  (vl-catch-all-apply
    (function (lambda () (vlax-put-property obj prop (vlax-make-variant v))))))
;; wyrownanie poziome / pionowe na zakresie (xlCenter = -4108)
(defun ps:xlalign (ws rng h v)
  (ps:xlsetp (vlax-get-property ws "Range" rng) "HorizontalAlignment" h)
  (ps:xlsetp (vlax-get-property ws "Range" rng) "VerticalAlignment" v))
;; pogrubienie czcionki na zakresie
(defun ps:xlbold (ws rng)
  (vl-catch-all-apply
    (function (lambda ()
      (ps:xlsetp (vlax-get-property (vlax-get-property ws "Range" rng) "Font") "Bold" -1)))))
;; siatka (wszystkie krawedzie) na zakresie (xlContinuous = 1)
(defun ps:xlgrid (ws rng)
  (vl-catch-all-apply
    (function (lambda ()
      (ps:xlsetp (vlax-get-property (vlax-get-property ws "Range" rng) "Borders") "LineStyle" 1)))))
;; autofit wszystkich kolumn
(defun ps:xlautofit (ws)
  (vl-catch-all-apply
    (function (lambda ()
      (vlax-invoke-method (vlax-get-property ws "Columns") "AutoFit")))))
;; szerokosc kolumny (col np. "B")
(defun ps:xlwidth (ws col w)
  (ps:xlsetp (vlax-get-property ws "Range" (strcat col ":" col)) "ColumnWidth" w))
;; zawijanie tekstu na zakresie
(defun ps:xlwrap (ws rng)
  (ps:xlsetp (vlax-get-property ws "Range" rng) "WrapText" -1))
(defun ps:xlmerge (ws rng)
  (vlax-invoke-method (vlax-get-property ws "Range" rng) "Merge" :vlax-false))

;;; ============================================================
;;; KOMENDA: NPR  - wstaw blok zrodlowy
;;; ============================================================
;;; --- Autonumeracja: najwyzszy numer NR wsrod blokow NPR + 1 ---
(defun ps:next-nr ( / ss i en v n mx)
  (setq mx 0)
  (setq ss (ssget "_X" (list (cons 0 "INSERT") (cons 2 *PS-B-NPR*))))
  (if ss
    (progn
      (setq i 0)
      (while (< i (sslength ss))
        (setq en (ssname ss i))
        (setq v (ps:get-att en "NR"))
        (if (and v (setq n (ps:str->int v)) (> n mx)) (setq mx n))
        (setq i (1+ i)))))
  (itoa (1+ mx)))

;;; --- String -> int (tylko gdy czysta liczba calkowita; inaczej nil) ---
(defun ps:str->int (s / i c ok)
  (setq ok (> (strlen s) 0) i 1)
  (while (and ok (<= i (strlen s)))
    (setq c (substr s i 1))
    (if (not (wcmatch c "[0-9]")) (setq ok nil))
    (setq i (1+ i)))
  (if ok (atoi s) nil))

;; --- SKALAPR: ustaw mnoznik skali wstawianych blokow profili -------------
;; Trzyma wartosc na czas sesji CAD (po zamknieciu CAD wraca na 1.0).
;; Przyklad: dla rysunku w skali 1:10 wpisz 0,5 (przecinek lub kropka).
(defun c:SKALAPR ( / wpis nowa)
  (setvar "CMDECHO" 0)
  (princ (strcat "\nAktualny mnoznik skali blokow: " (ps:d2c (rtos *PS-SCALE* 2 4))))
  (setq wpis (getstring (strcat "\nNowy mnoznik skali <"
                                (ps:d2c (rtos *PS-SCALE* 2 4))
                                ">: ")))
  (if (= wpis "")
    (princ (strcat "\nBez zmian. Mnoznik pozostaje: " (ps:d2c (rtos *PS-SCALE* 2 4))))
    (progn
      (setq nowa (ps:num wpis))
      (cond
        ((null nowa)
         (princ "\nBlad: nie rozpoznano liczby. Mnoznik bez zmian."))
        ((<= nowa 0.0)
         (princ "\nBlad: mnoznik musi byc wiekszy od zera. Mnoznik bez zmian."))
        (T
         (setq *PS-SCALE* nowa)
         (princ (strcat "\nUstawiono mnoznik skali blokow profili: "
                        (ps:d2c (rtos *PS-SCALE* 2 4))
                        "  (obowiazuje do zmiany lub zamkniecia CAD)"))))))
  (setvar "CMDECHO" 1)
  (princ))

(defun c:NPR ( / pt en vNR vSYM vDL vIL vST)
  (setvar "CMDECHO" 0)
  (if (not (ps:blk-ensure *PS-B-NPR*))
    (progn (alert (strcat "Nie udalo sie utworzyc bloku " *PS-B-NPR* "."))
           (setvar "CMDECHO" 1) (exit)))
  (setq pt (getpoint "\nPunkt wstawienia NPR: "))
  (if (null pt) (progn (princ "\nAnulowano.") (setvar "CMDECHO" 1) (exit)))
  (setq vNR  (ps:ask "Numer pozycji" (ps:next-nr)))
  (setq vSYM (ps:ask "Symbol (np. SHS100x3,0 lub bl.200x100x10,0)" ""))
  (setq vDL  (ps:ask "Dlugosc [mm] (blacha = -)" "-"))
  (setq vIL  (ps:ask "Ilosc szt" "1"))
  (setq vST  (ps:ask "Gatunek stali" "S355JR"))
  (setq en (ps:insert *PS-B-NPR* pt))
  (if en
    (progn
      (ps:set-att en "NR" vNR)
      (ps:set-att en "SYMBOL" vSYM)
      (ps:set-att en "DLUGOSC" vDL)
      (ps:set-att en "ILOSC" vIL)
      (ps:set-att en "STAL" vST)
      (entupd en)
      (princ (strcat "\n>> NPR wstawiony: poz." vNR " " vSYM))))
  (setvar "CMDECHO" 1)
  (princ))

;;; ============================================================
;;; KOMENDA: OPR  - opis (sam numer), powiazany z NPR
;;; ============================================================
(defun c:OPR ( / sel src hnd vNR pt en n)
  (setvar "CMDECHO" 0)
  (if (not (ps:blk-ensure *PS-B-OPR*))
    (progn (alert (strcat "Nie udalo sie utworzyc bloku " *PS-B-OPR* "."))
           (setvar "CMDECHO" 1) (exit)))
  (prompt "\nWskaz blok NPR do opisania: ")
  (setq sel (entsel))
  (if (or (null sel) (not (ps:is-npr (car sel))))
    (progn (princ "\nTo nie jest blok NPR.") (setvar "CMDECHO" 1) (exit)))
  (setq src (car sel))
  (setq hnd (cdr (assoc 5 (entget src))))
  (setq vNR (ps:get-att src "NR"))
  (setq n 0)
  (princ (strcat "\nWstawiam opisy dla poz." vNR ". Wskazuj punkty (Enter = koniec)."))
  (while (setq pt (getpoint "\nPunkt opisu OPR <Enter=koniec>: "))
    (setq en (ps:insert *PS-B-OPR* pt))
    (if en
      (progn
        (ps:set-att en "NR" vNR)
        (ps:set-att en "_SRC" hnd)
        (entupd en)
        (setq n (1+ n)))))
  (princ (strcat "\n>> Wstawiono opisow OPR: " (itoa n)))
  (setvar "CMDECHO" 1)
  (princ))

;;; ============================================================
;;; KOMENDA: ZPR  - wiersz zestawienia, powiazany z NPR
;;; ============================================================
(defun c:ZPR ( / sel src hnd vNR vSYM vDL vIL vST masy pt en)
  (setvar "CMDECHO" 0)
  (if (not (ps:blk-ensure *PS-B-ZPR*))
    (progn (alert (strcat "Nie udalo sie utworzyc bloku " *PS-B-ZPR* "."))
           (setvar "CMDECHO" 1) (exit)))
  (prompt "\nWskaz blok NPR do zestawienia: ")
  (setq sel (entsel))
  (if (or (null sel) (not (ps:is-npr (car sel))))
    (progn (princ "\nTo nie jest blok NPR.") (setvar "CMDECHO" 1) (exit)))
  (setq src (car sel))
  (setq hnd  (cdr (assoc 5 (entget src))))
  (setq vNR  (ps:get-att src "NR"))
  (setq vSYM (ps:get-att src "SYMBOL"))
  (setq vDL  (ps:get-att src "DLUGOSC"))
  (setq vIL  (ps:get-att src "ILOSC"))
  (setq vST  (ps:get-att src "STAL"))
  (setq masy (ps:masy vSYM vDL (cond ((ps:num vIL)) (1.0))))
  (if (= (nth 3 masy) "?")
    (princ (strcat "\n!! UWAGA: profil \"" vSYM
                   "\" nieznany lub brak dlugosci - uzupelnij mase recznie.")))
  (setq pt (getpoint "\nPunkt wstawienia wiersza ZPR: "))
  (if (null pt) (progn (princ "\nAnulowano.") (setvar "CMDECHO" 1) (exit)))
  ;; stale przesuniecie 55.1626 w lewo (os X), skalowane przez *PS-SCALE*
  (setq pt (list (- (car pt) (* 55.1626 *PS-SCALE*))
                 (cadr pt)
                 (if (caddr pt) (caddr pt) 0.0)))
  (setq en (ps:insert *PS-B-ZPR* pt))
  (if en
    (progn
      (ps:set-att en "NR" vNR)
      (ps:set-att en "SYMBOL" vSYM)
      (ps:set-att en "DLUGOSC" vDL)
      (ps:set-att en "ILOSC" vIL)
      (ps:set-att en "STAL" vST)
      (ps:set-att en "MMB" (nth 0 masy))
      (ps:set-att en "M1"  (nth 1 masy))
      (ps:set-att en "MC"  (nth 2 masy))
      (ps:set-att en "_SRC" hnd)
      (entupd en)
      (princ (strcat "\n>> ZPR wstawiony: poz." vNR " " vSYM
                     "  MC=" (nth 2 masy) " kg"))))
  (setvar "CMDECHO" 1)
  (princ))

;;; ============================================================
;;; KOMENDA: REGPR  - odswiez wszystkie ZPR/OPR wg zrodel NPR
;;; ============================================================
(defun c:REGPR ( / ss i en hnd src vNR vSYM vDL vIL vST masy nz no nb orf)
  (setvar "CMDECHO" 0)
  (setq nz 0 no 0 nb 0 orf '())
  ;; --- ZPR ---
  (setq ss (ssget "_X" (list '(0 . "INSERT") (cons 2 *PS-B-ZPR*))))
  (if ss
    (progn
      (setq i 0)
      (while (< i (sslength ss))
        (setq en (ssname ss i))
        (setq hnd (ps:get-att en "_SRC"))
        (setq src (if (and hnd (/= hnd "")) (handent hnd) nil))
        (if (ps:is-npr src)
          (progn
            (setq vNR  (ps:get-att src "NR")
                  vSYM (ps:get-att src "SYMBOL")
                  vDL  (ps:get-att src "DLUGOSC")
                  vIL  (ps:get-att src "ILOSC")
                  vST  (ps:get-att src "STAL"))
            (setq masy (ps:masy vSYM vDL (cond ((ps:num vIL)) (1.0))))
            (ps:set-att en "NR" vNR)   (ps:set-att en "SYMBOL" vSYM)
            (ps:set-att en "DLUGOSC" vDL) (ps:set-att en "ILOSC" vIL)
            (ps:set-att en "STAL" vST)
            (ps:set-att en "MMB" (nth 0 masy)) (ps:set-att en "M1" (nth 1 masy))
            (ps:set-att en "MC" (nth 2 masy))
            (entupd en) (setq nz (1+ nz)))
          (progn (setq nb (1+ nb))
                 (setq orf (cons (cdr (assoc 5 (entget en))) orf))))
        (setq i (1+ i)))))
  ;; --- OPR ---
  (setq ss (ssget "_X" (list '(0 . "INSERT") (cons 2 *PS-B-OPR*))))
  (if ss
    (progn
      (setq i 0)
      (while (< i (sslength ss))
        (setq en (ssname ss i))
        (setq hnd (ps:get-att en "_SRC"))
        (setq src (if (and hnd (/= hnd "")) (handent hnd) nil))
        (if (ps:is-npr src)
          (progn
            (ps:set-att en "NR" (ps:get-att src "NR"))
            (entupd en) (setq no (1+ no)))
          (progn (setq nb (1+ nb))
                 (setq orf (cons (cdr (assoc 5 (entget en))) orf))))
        (setq i (1+ i)))))
  (princ (strcat "\n=== REGPR: zaktualizowano ZPR=" (itoa nz)
                 ", OPR=" (itoa no) ", osieroconych=" (itoa nb) " ==="))
  (if orf
    (progn
      (princ "\n!! Osierocone bloki (brak zrodlowego NPR), handle:")
      (foreach h orf (princ (strcat " " h)))))
  (setvar "CMDECHO" 1)
  (princ))

;;; ============================================================
;;; ZBIERANIE DANYCH ZPR + sumy (wspolne dla ZESTPRC/ZESTPRX)
;;; ============================================================
;;; Zwraca liste: (rows suma dodatek lacznie ilzest total proc)
;;; rows = lista wierszy (NR SYMBOL DLUGOSC ILOSC MMB M1 MC STAL)
(defun ps:zbierz ( / ss i en rows suma proc dod lacz ilz tot)
  (prompt "\nZaznacz bloki ZPR (mozna oknem z innymi obiektami): ")
  (setq ss (ssget (list '(0 . "INSERT") (cons 2 *PS-B-ZPR*))))
  (if (null ss) (progn (princ "\nNie zaznaczono blokow ZPR.") (exit)))
  (ps:limit (sslength ss) "Zaznacz mniej wierszy ZPR.")
  (setq rows '() suma 0.0 i 0)
  (while (< i (sslength ss))
    (setq en (ssname ss i))
    (setq rows
      (cons (list (ps:get-att en "NR")    (ps:get-att en "SYMBOL")
                  (ps:get-att en "DLUGOSC") (ps:get-att en "ILOSC")
                  (ps:get-att en "MMB")   (ps:get-att en "M1")
                  (ps:get-att en "MC")    (ps:get-att en "STAL"))
            rows))
    (if (ps:num (ps:get-att en "MC"))
      (setq suma (+ suma (ps:num (ps:get-att en "MC")))))
    (setq i (1+ i)))
  ;; sortuj wg NR numerycznie
  (setq rows (vl-sort rows
    (function (lambda (a b)
      (< (cond ((ps:num (car a))) (0)) (cond ((ps:num (car b))) (0)))))))
  (initget 4)
  (setq proc (getreal "\nDodatek na spoiny [%] <1.8>: "))
  (if (null proc) (setq proc 1.8))
  (initget 6)
  (setq ilz (getint "\nIlosc zestawow [szt] <1>: "))
  (if (null ilz) (setq ilz 1))
  (setq dod  (* suma (/ proc 100.0)))
  (setq lacz (+ suma dod))
  (setq tot  (* lacz ilz))
  (list rows suma dod lacz ilz tot proc))

;;; --- Limit wersji darmowej: za duze zestawienie nie powstaje (bez obcinania wierszy, zeby suma nie byla zanizona) ---
(defun ps:limit (n rada)
  (if (> n *PS-LIMIT*)
    (progn
      (alert (strcat "Wybrano pozycji: " (itoa n) ".\nWersja darmowa TEK-STAL tworzy zestawienia do "
                     (itoa *PS-LIMIT*) " pozycji.\n" rada " Tabela nie powstala."))
      (setvar "CMDECHO" 1)
      (exit))))

;;; --- Rysowanie: linia ---
(defun ps:line (x1 y1 x2 y2 lay)
  (entmake (list '(0 . "LINE") (cons 8 lay)
                 (cons 10 (list x1 y1 0.0)) (cons 11 (list x2 y2 0.0)))))

;;; --- Rysowanie: tekst (just: 0=lewo,1=srodek,2=prawo) ---
(defun ps:txtw (str x y h lay just sty wf)
  (entmake (list '(0 . "TEXT") (cons 8 lay) (cons 7 sty)
                 (cons 10 (list x y 0.0)) (cons 11 (list x y 0.0))
                 (cons 40 h) (cons 41 wf) (cons 1 str)
                 (cons 72 just) (cons 73 2))))   ;; 41=width factor, 73=2 srodek

(defun ps:txt (str x y h lay just sty)
  (ps:txtw str x y h lay just sty 0.75))

;;; ============================================================
;;; KOMENDA: ZESTPRC  - tabela stali w rysunku (CAD)
;;; ============================================================
(defun c:ZESTPRC ( / dat rows suma dod lacz ilz tot proc
                     S sty lay p0 th rh cw colx ncol top y y2 r row
                     xL xR xpod pr hTyt)
  (setvar "CMDECHO" 0)
  (setq dat (ps:zbierz))
  (setq rows (nth 0 dat) suma (nth 1 dat) dod (nth 2 dat)
        lacz (nth 3 dat) ilz (nth 4 dat) tot (nth 5 dat) proc (nth 6 dat))
  (regapp "TEKSTAL")
  (initget 6)
  (setq S (getreal "\nSkala rysunku (mianownik, np. 20 dla 1:20) <20>: "))
  (if (null S) (setq S 20.0))
  (setq S (/ S 10.0))   ;; korekta rozmiaru: tabela 10x mniejsza (1:20 -> wpisz 20)
  (setq sty (ps:style))
  (setq lay (ps:layer *PS-WAR-TAB* 7))   ;; tabela na warstwie tabel K-STAL-TAB
  (setq p0 (getpoint "\nLewy-gorny rog tabeli: "))
  (if (null p0) (progn (princ "\nAnulowano.") (setvar "CMDECHO" 1) (exit)))
  (setq th (* 2.5 S))          ;; wysokosc tekstu
  (setq rh (* 2.0 th))         ;; wysokosc wiersza
  ;; szerokosci kolumn [mm na papierze] * S
  (setq cw (list (* 12 S)(* 36 S)(* 22 S)(* 16 S)(* 22 S)(* 22 S)(* 24 S)(* 22 S)))
  (setq ncol 8)
  ;; pozycje X krawedzi kolumn
  (setq colx (list (car p0)))
  (foreach w cw (setq colx (append colx (list (+ (last colx) w)))))
  (setq xL (car colx) xR (last colx))
  (setq top (cadr p0))
  ;; --- Tytul ---
  (ps:line xL top xR top lay)
  (setq y (- top rh))
  (ps:line xL y xR y lay)
  (ps:line xL top xL y lay) (ps:line xR top xR y lay)
  (ps:txt "ZESTAWIENIE STALI KSZTALTOWEJ" (/ (+ xL xR) 2.0) (- top (/ rh 2.0))
          (* th 1.2) lay 1 sty)
  (setq hTyt (cdr (assoc 5 (entget (entlast)))))   ;; handle tytulu - wiaze stempel z tabela
  ;; --- Naglowek - 2 wiersze ---
  (setq r (- y rh))            ;; dolna krawedz wiersza 1 naglowka
  (setq y2 (- r rh))           ;; dolna krawedz wiersza 2 naglowka
  ;; pionowe linie naglowka
  (foreach cx colx (ps:line cx y cx y2 lay))
  (ps:line xL y xR y lay) (ps:line xL y2 xR y2 lay)
  ;; linie pod grupami (oddzielaja etykiete grupy od podkolumn)
  (ps:line (nth 1 colx) r (nth 3 colx) r lay)   ;; pod "Profil"
  (ps:line (nth 4 colx) r (nth 7 colx) r lay)   ;; pod "Masa"
  ;; "Profil" nad kol.2-3 ; "Masa" nad kol.5-6-7  (gorny pasek naglowka)
  (ps:txt "Profil" (/ (+ (nth 1 colx) (nth 3 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
  (ps:txt "Masa"   (/ (+ (nth 4 colx) (nth 7 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
  ;; podkolumny grup (dolny pasek)
  (mapcar
    (function (lambda (s idx)
      (ps:txt s (/ (+ (nth idx colx) (nth (1+ idx) colx)) 2.0)
              (- r (/ rh 2.0)) (* th 0.85) lay 1 sty)))
    (list "Oznacz." "Dlug.[mm]" "Jedn.[kg/mb]" "1szt.[kg]" "Calk.[kg]")
    (list 1 2 4 5 6))
  ;; kolumny scalone pionowo (srodek calego naglowka = poziom r)
  (ps:txt "L.p." (/ (+ (nth 0 colx)(nth 1 colx)) 2.0) r th lay 1 sty)
  (ps:txt "Il.[szt]" (/ (+ (nth 3 colx)(nth 4 colx)) 2.0) r (* th 0.85) lay 1 sty)
  (ps:txt "Stal" (/ (+ (nth 7 colx)(nth 8 colx)) 2.0) r th lay 1 sty)
  ;; --- Wiersze danych ---
  (setq y y2)
  (foreach row rows
    (setq r (- y rh))
    (foreach cx colx (ps:line cx y cx r lay))
    (ps:line xL r xR r lay)
    ;; wartosci: NR(c0,srodek) SYMBOL(c1,lewo) DLUG(c2) IL(c3) MMB(c4) M1(c5) MC(c6) STAL(c7)
    (ps:txt (nth 0 row) (/ (+ (nth 0 colx)(nth 1 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
    (ps:txt (nth 1 row) (+ (nth 1 colx) (* 0.5 S)) (- y (/ rh 2.0)) th lay 0 sty)
    (ps:txt (nth 2 row) (/ (+ (nth 2 colx)(nth 3 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
    (ps:txt (nth 3 row) (/ (+ (nth 3 colx)(nth 4 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
    (ps:txt (nth 4 row) (/ (+ (nth 4 colx)(nth 5 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
    (ps:txt (nth 5 row) (/ (+ (nth 5 colx)(nth 6 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
    (ps:txt (nth 6 row) (/ (+ (nth 6 colx)(nth 7 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
    (ps:txt (nth 7 row) (/ (+ (nth 7 colx)(nth 8 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
    (setq y r))
  ;; --- Blok podsumowania (prawa strona, wartosc w kolumnie Calkow.) ---
  (setq xpod (nth 4 colx))    ;; lewa krawedz etykiety
  (foreach pr (list
        (list "Suma [kg]:" (ps:fmt suma 2) nil)
        (list (strcat "Dodatek na spoiny (" (ps:d2c (rtos proc 2 1)) "%) [kg]:") (ps:fmt dod 2) nil)
        (list "Lacznie [kg]:" (ps:fmt lacz 2) nil)
        (list "Ilosc [szt]:" (itoa ilz) nil)
        (list "SUMA CALKOWITA [kg]:" (ps:fmt tot 2) t))
    (setq r (- y rh))
    ;; ramka: etykieta xpod..nth6 , wartosc nth6..nth7
    (ps:line xpod y (nth 7 colx) y lay) (ps:line xpod r (nth 7 colx) r lay)
    (ps:line xpod y xpod r lay)
    (ps:line (nth 6 colx) y (nth 6 colx) r lay)
    (ps:line (nth 7 colx) y (nth 7 colx) r lay)
    (ps:txt (car pr) (- (nth 6 colx) (* 0.5 S)) (- y (/ rh 2.0))
            (if (caddr pr) th (* th 0.9)) lay 2 sty)
    (ps:txt (cadr pr) (/ (+ (nth 6 colx) (nth 7 colx)) 2.0) (- y (/ rh 2.0))
            (if (caddr pr) (* th 1.15) th) lay 1 sty)
    (setq y r))
  ;; --- Niewidoczny stempel z surowymi danymi (dla SUMAPR) ---
  ;; TEXT z flaga 60=1 (Invisible) -> niewidoczny na ekranie I na wydruku,
  ;; ale ssget (tryb _X oraz oknem) nadal go znajduje. Warstwa K-STAL-TAB,
  ;; zeby SUMAPR filtrowal go tym samym kryterium co tabele. Niesie: ilz, proc,
  ;; wszystkie wiersze (surowe wartosci z atrybutow ZPR).
  (entmake (list (cons 0 "TEXT") (cons 8 *PS-WAR-TAB*)
                 (cons 10 (list (car p0) (+ (cadr p0) (* 2.0 th)) 0.0))
                 (cons 40 (* 0.5 th))
                 (cons 1 (ps:stempel-buduj ilz proc rows))
                 (cons 60 1)
                 (list -3 (list "TEKSTAL" (cons 1000 hTyt)))))    ;; 60=1 -> obiekt niewidoczny (nie rysuje, nie drukuje)
  (princ (strcat "\n>> Tabela CAD: pozycji=" (itoa (length rows))
                 ", suma calkowita=" (ps:fmt tot 2) " kg"))
  (setvar "CMDECHO" 1)
  (princ))

;;; ============================================================
;;; SUMAPR - zbiorcze zestawienie stali z wielu tabelek (stempli)
;;; ============================================================

;;; Zbierz stemple SUMAPR z calego pliku (jedyny tryb).
;;; Zwraca liste ename tekstow-stempli z calego pliku (bez tabeli zbiorczej).
;;; ssget "_X" znajduje takze obiekty niewidoczne (flaga 60=1).
;;; Stempla nie widac, wiec przy kasowaniu tabeli oknem zostaje w rysunku.
;;; Zywy = tytul jego tabeli nadal istnieje (stare stemple bez powiazania uznajemy).
(defun ps:stempel-zywy (en / xd h t0)
  (setq xd (cdr (assoc -3 (entget en '("TEKSTAL")))))
  (if (null xd)
    T
    (progn
      (setq h (cdr (assoc 1000 (cdar xd))))
      (setq t0 (if h (handent h)))
      (if (and t0 (entget t0)) T nil))))

(defun ps:stemple-ss ( / ss lst i en ed txt nus)
  (setq nus 0)
  (setq lst '())
  (setq ss (ssget "_X" (list (cons 0 "TEXT") (cons 8 *PS-WAR-TAB*))))
  (if ss
    (progn
      (setq i 0)
      (while (< i (sslength ss))
        (setq en (ssname ss i))
        (setq ed (entget en))
        (setq txt (cdr (assoc 1 ed)))
        ;; tylko stemple (prefiks); zwykle teksty tabeli pomijamy
        (if (ps:pfx? txt *PS-STEMP-PFX*)
          (if (ps:stempel-zywy en)
            (setq lst (cons en lst))
            (setq nus (1+ nus))))
        (setq i (1+ i)))))
  (if (> nus 0)
    (princ (strcat "\nPominieto dane usunietych tabel: " (itoa nus))))
  (reverse lst))

;;; Z listy stempli zbuduj zbiorcza pule wierszy (po mnozniku per tabela)
;;; oraz zsumowana mase calkowita (dodatek na spoiny liczony per tabela).
;;; Zwraca (rows-zbior suma-mc tot-z-dodatkiem ile-tabel).
(defun ps:sumapr-zbierz (stemple / rows-all suma tot ntab
                          p ilz proc prety mult r nr sym dl il mmb m1 mc stal
                          mc-num il-num suma-tab)
  (setq rows-all '() suma 0.0 tot 0.0 ntab 0)
  (foreach en stemple
    (setq p (ps:stempel-parsuj (cdr (assoc 1 (entget en)))))
    (if p
      (progn
        (setq ilz (nth 0 p) proc (nth 1 p) prety (nth 2 p))
        (setq mult ilz)
        (setq suma-tab 0.0)
        (foreach pr prety
          (setq nr  (nth 0 pr) sym (nth 1 pr) dl (nth 2 pr) il (nth 3 pr)
                mmb (nth 4 pr) m1 (nth 5 pr) mc (nth 6 pr) stal (nth 7 pr))
          (setq mc-num (ps:num mc) il-num (ps:num il))
          (if (null mc-num) (setq mc-num 0.0))
          (if (null il-num) (setq il-num 0.0))
          ;; wartosci pomnozone przez mnoznik tabeli
          (setq r (list nr sym dl
                        (itoa (fix (+ 0.5 (* il-num mult))))   ;; ilosc * mnoznik
                        mmb m1
                        (ps:fmt (* mc-num mult) 2)              ;; masa calk * mnoznik
                        stal
                        (atoi nr)))                            ;; klucz sortowania (9-ty el.)
          (setq rows-all (cons r rows-all))
          (setq suma-tab (+ suma-tab (* mc-num mult))))
        (setq suma (+ suma suma-tab))
        (setq tot  (+ tot (* suma-tab (+ 1.0 (/ proc 100.0)))))  ;; dodatek per tabela
        (setq ntab (1+ ntab)))))
  ;; sort po NR (klucz w 9-tym elemencie); Wariant A - bez sumowania
  (setq rows-all (vl-sort rows-all
                   (function (lambda (a b) (< (nth 8 a) (nth 8 b))))))
  (list rows-all suma tot ntab))

;;; Rysuj tabele zbiorcza (analogiczna do ZESTPRC, tytul zbiorczy, suma z dodatkiem)
(defun ps:sumapr-rysuj (rows suma tot ntab S p0 / sty lay th rh cw colx ncol
                         top y y2 r row xL xR xpod)
  (setq sty (ps:style))
  (setq lay (ps:layer *PS-WAR-TAB* 7))
  (setq th (* 2.5 S) rh (* 2.0 (* 2.5 S)))
  (setq cw (list (* 12 S)(* 36 S)(* 22 S)(* 16 S)(* 22 S)(* 22 S)(* 24 S)(* 22 S)))
  (setq colx (list (car p0)))
  (foreach w cw (setq colx (append colx (list (+ (last colx) w)))))
  (setq xL (car colx) xR (last colx) top (cadr p0))
  ;; tytul
  (ps:line xL top xR top lay)
  (setq y (- top rh))
  (ps:line xL y xR y lay) (ps:line xL top xL y lay) (ps:line xR top xR y lay)
  (ps:txt *PS-TYT-ZBIOR* (/ (+ xL xR) 2.0) (- top (/ rh 2.0)) (* th 1.2) lay 1 sty)
  ;; naglowek 2-wierszowy (jak ZESTPRC)
  (setq r (- y rh) y2 (- (- y rh) rh))
  (foreach cx colx (ps:line cx y cx y2 lay))
  (ps:line xL y xR y lay) (ps:line xL y2 xR y2 lay)
  (ps:line (nth 1 colx) r (nth 3 colx) r lay)
  (ps:line (nth 4 colx) r (nth 7 colx) r lay)
  (ps:txt "Profil" (/ (+ (nth 1 colx) (nth 3 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
  (ps:txt "Masa"   (/ (+ (nth 4 colx) (nth 7 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
  (mapcar
    (function (lambda (s idx)
      (ps:txt s (/ (+ (nth idx colx) (nth (1+ idx) colx)) 2.0)
              (- r (/ rh 2.0)) (* th 0.85) lay 1 sty)))
    (list "Oznacz." "Dlug.[mm]" "Jedn.[kg/mb]" "1szt.[kg]" "Calk.[kg]")
    (list 1 2 4 5 6))
  (ps:txt "L.p." (/ (+ (nth 0 colx)(nth 1 colx)) 2.0) r th lay 1 sty)
  (ps:txt "Il.[szt]" (/ (+ (nth 3 colx)(nth 4 colx)) 2.0) r (* th 0.85) lay 1 sty)
  (ps:txt "Stal" (/ (+ (nth 7 colx)(nth 8 colx)) 2.0) r th lay 1 sty)
  ;; wiersze
  (setq y y2)
  (foreach row rows
    (setq r (- y rh))
    (foreach cx colx (ps:line cx y cx r lay))
    (ps:line xL r xR r lay)
    (ps:txt (nth 0 row) (/ (+ (nth 0 colx)(nth 1 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
    (ps:txt (nth 1 row) (+ (nth 1 colx) (* 0.5 S)) (- y (/ rh 2.0)) th lay 0 sty)
    (ps:txt (nth 2 row) (/ (+ (nth 2 colx)(nth 3 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
    (ps:txt (nth 3 row) (/ (+ (nth 3 colx)(nth 4 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
    (ps:txt (nth 4 row) (/ (+ (nth 4 colx)(nth 5 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
    (ps:txt (nth 5 row) (/ (+ (nth 5 colx)(nth 6 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
    (ps:txt (nth 6 row) (/ (+ (nth 6 colx)(nth 7 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
    (ps:txt (nth 7 row) (/ (+ (nth 7 colx)(nth 8 colx)) 2.0) (- y (/ rh 2.0)) th lay 1 sty)
    (setq y r))
  ;; podsumowanie: suma bez dodatku + suma calkowita z dodatkiem (per tabela)
  (setq xpod (nth 4 colx))
  (foreach pr (list
        (list "Suma [kg]:" (ps:fmt suma 2) nil)
        (list (strcat "SUMA CALKOWITA (" (itoa ntab) " tab., z dodatk.) [kg]:")
              (ps:fmt tot 2) t))
    (setq r (- y rh))
    (ps:line xpod y (nth 7 colx) y lay) (ps:line xpod r (nth 7 colx) r lay)
    (ps:line xpod y xpod r lay)
    (ps:line (nth 6 colx) y (nth 6 colx) r lay)
    (ps:line (nth 7 colx) y (nth 7 colx) r lay)
    (ps:txtw (car pr) (- (nth 6 colx) (* 0.5 S)) (- y (/ rh 2.0))
             (if (caddr pr) th (* th 0.9)) lay 2 sty
             (if (caddr pr) 0.6 0.75))   ;; SUMA CALKOWITA: wf=0.6
    (ps:txt (cadr pr) (/ (+ (nth 6 colx) (nth 7 colx)) 2.0) (- y (/ rh 2.0))
            (if (caddr pr) (* th 1.15) th) lay 1 sty)
    (setq y r)))

(defun c:SUMAPR ( / stemple dane rows suma tot ntab S p0)
  (setvar "CMDECHO" 0)
  (setq stemple (ps:stemple-ss))
  (if (null stemple)
    (progn (princ "\nNie znaleziono stempli SUMAPR na warstwie K-STAL-TAB.")
           (princ "\n(Tabelki musza byc wygenerowane nowym ZESTPRC - ze stemplem.)")
           (setvar "CMDECHO" 1) (exit)))
  (setq dane (ps:sumapr-zbierz stemple))
  (setq rows (nth 0 dane) suma (nth 1 dane) tot (nth 2 dane) ntab (nth 3 dane))
  (if (= (length rows) 0)
    (progn (princ "\nStemple bez danych - anulowano.") (setvar "CMDECHO" 1) (exit)))
  (ps:limit (length rows) "SUMAPR zbiera wszystkie tabele z rysunku.")
  (initget 6)
  (setq S (getreal "\nSkala rysunku (mianownik, np. 20 dla 1:20) <20>: "))
  (if (null S) (setq S 20.0))
  (setq S (/ S 10.0))
  (setq p0 (getpoint "\nLewy-gorny rog tabeli zbiorczej: "))
  (if (null p0) (progn (princ "\nAnulowano.") (setvar "CMDECHO" 1) (exit)))
  (ps:sumapr-rysuj rows suma tot ntab S p0)
  (princ (strcat "\n>> ZBIORCZE: tabel=" (itoa ntab)
                 ", pozycji=" (itoa (length rows))
                 ", suma calkowita=" (ps:fmt tot 2) " kg"))
  (setvar "CMDECHO" 1)
  (princ))


(defun ps:csv (rows suma dod lacz ilz tot proc / f path)
  (setq path (strcat (getenv "TEMP") "\\zestawienie_stali.csv"))
  (setq f (open path "w"))
  (if (null f) (progn (alert "Brak dostepu do pliku CSV!") (exit)))
  (write-line "Lp;Oznaczenie;Dlugosc[mm];Ilosc[szt];Jedn[kg/mb];1szt[kg];Calk[kg];Stal" f)
  (foreach row rows
    (write-line (strcat (nth 0 row) ";" (nth 1 row) ";" (nth 2 row) ";"
                        (nth 3 row) ";" (nth 4 row) ";" (nth 5 row) ";"
                        (nth 6 row) ";" (nth 7 row)) f))
  (write-line (strcat "Suma [kg];;;;;;" (ps:fmt suma 2) ";") f)
  (write-line (strcat "Dodatek na spoiny (" (ps:d2c (rtos proc 2 1)) "%) [kg];;;;;;"
                      (ps:fmt dod 2) ";") f)
  (write-line (strcat "Lacznie [kg];;;;;;" (ps:fmt lacz 2) ";") f)
  (write-line (strcat "Ilosc [szt];;;;;;" (itoa ilz) ";") f)
  (write-line (strcat "SUMA CALKOWITA [kg];;;;;;" (ps:fmt tot 2) ";") f)
  (close f)
  path)

;;; ============================================================
;;; KOMENDA: ZESTPRX  - tabela stali w Excelu (COM, fallback CSV)
;;; ============================================================
(defun c:ZESTPRX ( / dat rows suma dod lacz ilz tot proc
                     xl wbs wb ws res rr row path lastdata totrow)
  (setvar "CMDECHO" 0)
  (setq dat (ps:zbierz))
  (setq rows (nth 0 dat) suma (nth 1 dat) dod (nth 2 dat)
        lacz (nth 3 dat) ilz (nth 4 dat) tot (nth 5 dat) proc (nth 6 dat))
  (setq res (vl-catch-all-apply
    (function (lambda ()
      (setq xl (vlax-get-or-create-object "Excel.Application"))
      (vlax-put-property xl "Visible" :vlax-true)
      (setq wbs (vlax-get-property xl "Workbooks"))
      (setq wb  (vlax-invoke-method wbs "Add"))
      (setq ws  (vlax-get-property wb "ActiveSheet"))
      ;; tytul
      (ps:xlput ws 1 1 "ZESTAWIENIE STALI KSZTALTOWEJ")
      (ps:xlmerge ws "A1:H1")
      ;; naglowki - wiersz 2 i 3
      (ps:xlput ws 2 1 "L.p.") (ps:xlput ws 2 2 "Profil") (ps:xlput ws 2 5 "Masa")
      (ps:xlput ws 2 8 "Stal")
      (ps:xlmerge ws "A2:A3") (ps:xlmerge ws "B2:C2")
      (ps:xlmerge ws "E2:G2") (ps:xlmerge ws "H2:H3")
      (ps:xlput ws 3 2 "Oznacz.") (ps:xlput ws 3 3 "Dl. [mm]")
      (ps:xlput ws 2 4 "Il. razem [szt]")
      (ps:xlput ws 3 5 "Jedn. [kg/mb]") (ps:xlput ws 3 6 "1 szt. [kg]")
      (ps:xlput ws 3 7 "Calkow. [kg]")
      (ps:xlmerge ws "D2:D3")
      ;; dane
      (setq rr 4)
      (foreach row rows
        (ps:xlput ws rr 1 (ps:val (nth 0 row))) (ps:xlput ws rr 2 (nth 1 row))
        (ps:xlput ws rr 3 (ps:val (nth 2 row))) (ps:xlput ws rr 4 (ps:val (nth 3 row)))
        (ps:xlput ws rr 5 (ps:val (nth 4 row))) (ps:xlput ws rr 6 (ps:val (nth 5 row)))
        (ps:xlput ws rr 7 (ps:val (nth 6 row))) (ps:xlput ws rr 8 (nth 7 row))
        (setq rr (1+ rr)))
      ;; podsumowanie (etykiety w kol. F, wartosci w kol. G)
      (ps:xlput ws rr 6 "Suma [kg]:") (ps:xlput ws rr 7 suma) (setq rr (1+ rr))
      (ps:xlput ws rr 6 (strcat "Dodatek na spoiny (" (ps:d2c (rtos proc 2 1)) "%) [kg]:"))
      (ps:xlput ws rr 7 dod) (setq rr (1+ rr))
      (ps:xlput ws rr 6 "Lacznie [kg]:") (ps:xlput ws rr 7 lacz) (setq rr (1+ rr))
      (ps:xlput ws rr 6 "Ilosc [szt]:") (ps:xlput ws rr 7 ilz) (setq rr (1+ rr))
      (ps:xlput ws rr 6 "SUMA CALKOWITA [kg]:") (ps:xlput ws rr 7 tot)
      ;; --- FORMATOWANIE (best-effort, kazdy krok w catchu) ---
      (setq lastdata (+ 3 (length rows)) totrow (+ lastdata 5))
      ;; wyrownanie pionowe calej tabeli
      (ps:xlalign ws (strcat "A1:H" (itoa totrow)) -4108 -4108)
      ;; poziome: naglowki + L.p./Ilosc/Stal (liczby zostaja do prawej)
      (ps:xlalign ws "A1:H3" -4108 -4108)
      (ps:xlalign ws (strcat "A4:A" (itoa lastdata)) -4108 -4108)
      (ps:xlalign ws (strcat "D4:D" (itoa lastdata)) -4108 -4108)
      (ps:xlalign ws (strcat "H4:H" (itoa lastdata)) -4108 -4108)
      ;; kolumna B (oznaczenie) do lewej
      (ps:xlalign ws (strcat "B4:B" (itoa lastdata)) -4131 -4108)
      ;; etykiety podsumowania (kol. F) do prawej
      (ps:xlalign ws (strcat "F" (itoa (1+ lastdata)) ":F" (itoa totrow)) -4152 -4108)
      ;; zawijaj tekst w scalonym naglowku Il. razem
      (ps:xlwrap ws "D2:D3")
      ;; pogrubienia: tytul, naglowek, wiersz sumy calkowitej
      (ps:xlbold ws "A1:H1")
      (ps:xlbold ws "A2:H3")
      (ps:xlbold ws (strcat "F" (itoa totrow) ":G" (itoa totrow)))
      ;; siatka: tylko naglowek + dane (blok podsumowania bez ramki)
      (ps:xlgrid ws (strcat "A2:H" (itoa lastdata)))
      ;; format liczbowy 0,00 na E-G/4-100, oprocz komorki ilosci zestawow
      (ps:xlfmt ws "E4:G100" "0.00" "0,00")
      (ps:xlfmt ws (strcat "G" (itoa (+ lastdata 4))) "0" "0")
      ;; autofit, potem wymuszone szerokosci B=15, C=8
      (ps:xlautofit ws)
      (ps:xlwidth ws "B" 15)
      (ps:xlwidth ws "C" 8)
      (ps:xlwidth ws "D" 7.5)
      (ps:xlwidth ws "F" 8)
      (vlax-release-object ws) (vlax-release-object wb)
      (vlax-release-object wbs) (vlax-release-object xl)
      T))))
  (if (vl-catch-all-error-p res)
    (progn
      (setq path (ps:csv rows suma dod lacz ilz tot proc))
      (princ (strcat "\n!! Excel niedostepny (" (vl-catch-all-error-message res)
                     ").\n>> Zapisano CSV: " path)))
    (princ (strcat "\n>> Excel: pozycji=" (itoa (length rows))
                   ", suma calkowita=" (ps:fmt tot 2) " kg")))
  (setvar "CMDECHO" 1)
  (princ))

;;; ============================================================
;;; KOMENDA: FIXPR - przepnij skopiowane ZPR/OPR do NAJBLIZSZEGO NPR
;;; Uzycie: po skopiowaniu calego zestawu (NPR+ZPR+OPR) uruchom FIXPR,
;;; aby kopie "zaczely zyc wlasnym zyciem" - kazdy opis/zestawienie
;;; zostaje powiazany z najblizszym blokiem zrodlowym NPR.
;;; ============================================================
(defun ps:inspt (en) (cdr (assoc 10 (entget en))))   ; punkt wstawienia INSERT
(defun ps:dist2 (a b)                                 ; kwadrat odleglosci 2D
  (+ (expt (- (car a) (car b)) 2) (expt (- (cadr a) (cadr b)) 2)))

;; lista wszystkich NPR jako (handle . punkt)
(defun ps:lista-npr ( / ss i en out)
  (setq out '())
  (setq ss (ssget "_X" (list (cons 0 "INSERT") (cons 2 *PS-B-NPR*))))
  (if ss
    (progn (setq i 0)
      (while (< i (sslength ss))
        (setq en (ssname ss i))
        (setq out (cons (cons (cdr (assoc 5 (entget en))) (ps:inspt en)) out))
        (setq i (1+ i)))))
  out)

;; znajdz handle najblizszego NPR do punktu pt
(defun ps:najblizszy-npr (pt npry / best bd d r)
  (setq best nil bd nil)
  (foreach r npry
    (setq d (ps:dist2 pt (cdr r)))
    (if (or (null bd) (< d bd)) (setq bd d best (car r))))
  best)

(defun c:FIXPR ( / npry ss i en pt h nfix nskip typ)
  (setvar "CMDECHO" 0)
  ;; NPR (zrodla) bierzemy z CALEGO rysunku - najblizszy moze byc poza zaznaczeniem
  (setq npry (ps:lista-npr))
  (if (null npry)
    (progn (princ "\n!! Brak blokow NPR na rysunku.") (setvar "CMDECHO" 1) (princ) (exit)))
  ;; ZPR/OPR do przepiecia - z ZAZNACZENIA uzytkownika
  (princ "\n[FIXPR] Zaznacz bloki ZPR/OPR do przepiecia (najlepiej skopiowany detal)...")
  (setq ss (ssget (list (cons 0 "INSERT")
                        (cons 2 (strcat *PS-B-ZPR* "," *PS-B-OPR*)))))
  (if (null ss)
    (progn (princ "\n!! Nie zaznaczono blokow ZPR/OPR.") (setvar "CMDECHO" 1) (princ) (exit)))
  (setq i 0 nfix 0 nskip 0)
  (while (< i (sslength ss))
    (setq en (ssname ss i))
    (setq pt (ps:inspt en))
    (setq h (ps:najblizszy-npr pt npry))
    (if h
      (progn (ps:set-att en "_SRC" h) (entupd en) (setq nfix (1+ nfix)))
      (setq nskip (1+ nskip)))
    (setq i (1+ i)))
  (princ (strcat "\n>> FIXPR: przepieto " (itoa nfix) " zaznaczonych blokow do najblizszych NPR."))
  ;; odswiez dane wg nowych powiazan
  (princ "\n>> Odswiezam dane (REGPR)...")
  (c:REGPR)
  (setvar "CMDECHO" 1)
  (princ))

;;; ============================================================
;;; MENU + PASEK IKON TEKTORIA (v1.4) - wspolne dla calej stali
;;; (PROFIL + STAL). Menu generowane do %TEMP%\k-tools.mnu,
;;; ikony BMP kopiowane do %APPDATA%\K-Tools (trwale). KTMENU
;;; przeladowuje grupe KTOOLS, wiec aktualizacje wchodza same.
;;; Identyczna sekcja jest w tek-profil.lsp.
;;; ============================================================
(defun ps:kt-dir ( / d)
  (setq d (strcat (getenv "APPDATA") "\\K-Tools"))
  (if (not (vl-file-directory-p d)) (vl-mkdir d))
  d)

(defun ps:kt-ikony ()
  '("kt_profil" "kt_npr" "kt_opr" "kt_zpr" "kt_regpr"
    "kt_fixpr" "kt_zestprc" "kt_zestprx" "kt_sumapr" "kt_skalapr"))

(defun ps:kt-icons-ok (dir / ok)
  (setq ok T)
  (foreach n (ps:kt-ikony)
    (if (not (findfile (strcat dir "\\" n ".bmp"))) (setq ok nil)))
  ok)

;;; Ikony wbudowane w skrypt: paleta RGB + RLE pikseli
;;; (wiersze BMP od dolu, w wierszu od lewej; 24x24, 24-bit).
;;; Kolory dobrane bez skladowej 10 (tryb tekstowy zapisu).
(setq *KT-ICO* '(
 ("kt_profil"
  ((192 192 192)(20 60 100))
  ((76 . 0)(16 . 1)(8 . 0)(16 . 1)(8 . 0)(16 . 1)(8 . 0)(16 . 1)(14 . 0)(4 . 1)(20 . 0)(4 . 1)
   (20 . 0)(4 . 1)(20 . 0)(4 . 1)(20 . 0)(4 . 1)(20 . 0)(4 . 1)(20 . 0)(4 . 1)(20 . 0)(4 . 1)
   (20 . 0)(4 . 1)(20 . 0)(4 . 1)(14 . 0)(16 . 1)(8 . 0)(16 . 1)(8 . 0)(16 . 1)(8 . 0)(16 . 1)
   (76 . 0)))
 ("kt_npr"
  ((192 192 192)(20 60 100)(180 70 20))
  ((81 . 0)(6 . 1)(16 . 0)(10 . 1)(13 . 0)(3 . 1)(6 . 0)(3 . 1)(11 . 0)(3 . 1)(8 . 0)(3 . 1)
   (9 . 0)(3 . 1)(4 . 0)(3 . 2)(3 . 0)(3 . 1)(8 . 0)(2 . 1)(5 . 0)(3 . 2)(4 . 0)(2 . 1)(7 . 0)
   (2 . 1)(6 . 0)(3 . 2)(5 . 0)(2 . 1)(6 . 0)(2 . 1)(6 . 0)(3 . 2)(5 . 0)(2 . 1)(6 . 0)(2 . 1)
   (6 . 0)(3 . 2)(5 . 0)(2 . 1)(6 . 0)(2 . 1)(6 . 0)(3 . 2)(5 . 0)(2 . 1)(6 . 0)(2 . 1)(3 . 0)
   (1 . 2)(2 . 0)(3 . 2)(5 . 0)(2 . 1)(6 . 0)(2 . 1)(4 . 0)(5 . 2)(5 . 0)(2 . 1)(7 . 0)(2 . 1)
   (4 . 0)(4 . 2)(4 . 0)(2 . 1)(8 . 0)(3 . 1)(4 . 0)(3 . 2)(3 . 0)(3 . 1)(9 . 0)(3 . 1)(8 . 0)
   (3 . 1)(11 . 0)(3 . 1)(6 . 0)(3 . 1)(13 . 0)(10 . 1)(16 . 0)(6 . 1)(81 . 0)))
 ("kt_opr"
  ((192 192 192)(0 110 110))
  ((81 . 0)(6 . 1)(16 . 0)(10 . 1)(13 . 0)(3 . 1)(6 . 0)(3 . 1)(11 . 0)(3 . 1)(8 . 0)(3 . 1)
   (9 . 0)(3 . 1)(10 . 0)(3 . 1)(8 . 0)(2 . 1)(4 . 0)(4 . 1)(4 . 0)(2 . 1)(7 . 0)(2 . 1)(4 . 0)
   (1 . 1)(4 . 0)(1 . 1)(4 . 0)(2 . 1)(6 . 0)(2 . 1)(3 . 0)(1 . 1)(6 . 0)(1 . 1)(3 . 0)(2 . 1)
   (6 . 0)(2 . 1)(3 . 0)(1 . 1)(6 . 0)(1 . 1)(3 . 0)(2 . 1)(6 . 0)(2 . 1)(3 . 0)(1 . 1)(6 . 0)
   (1 . 1)(3 . 0)(2 . 1)(6 . 0)(2 . 1)(3 . 0)(1 . 1)(6 . 0)(1 . 1)(3 . 0)(2 . 1)(6 . 0)(2 . 1)
   (4 . 0)(1 . 1)(4 . 0)(1 . 1)(4 . 0)(2 . 1)(7 . 0)(2 . 1)(4 . 0)(4 . 1)(4 . 0)(2 . 1)(8 . 0)
   (3 . 1)(10 . 0)(3 . 1)(9 . 0)(3 . 1)(8 . 0)(3 . 1)(11 . 0)(3 . 1)(6 . 0)(3 . 1)(13 . 0)
   (10 . 1)(16 . 0)(6 . 1)(81 . 0)))
 ("kt_zpr"
  ((192 192 192)(180 70 20)(20 60 100))
  ((156 . 0)(9 . 1)(15 . 0)(9 . 1)(7 . 0)(4 . 2)(19 . 0)(6 . 2)(17 . 0)(3 . 2)(2 . 0)(3 . 2)
   (16 . 0)(2 . 2)(4 . 0)(14 . 2)(4 . 0)(2 . 2)(4 . 0)(14 . 2)(4 . 0)(3 . 2)(2 . 0)(3 . 2)
   (17 . 0)(6 . 2)(19 . 0)(4 . 2)(28 . 0)(9 . 1)(15 . 0)(9 . 1)(147 . 0)))
 ("kt_regpr"
  ((192 192 192)(20 110 40))
  ((100 . 0)(1 . 1)(4 . 0)(6 . 1)(13 . 0)(2 . 1)(2 . 0)(8 . 1)(11 . 0)(7 . 1)(4 . 0)(4 . 1)
   (9 . 0)(5 . 1)(8 . 0)(2 . 1)(9 . 0)(6 . 1)(8 . 0)(2 . 1)(7 . 0)(5 . 1)(10 . 0)(3 . 1)(6 . 0)
   (1 . 1)(1 . 0)(2 . 1)(12 . 0)(2 . 1)(8 . 0)(2 . 1)(12 . 0)(2 . 1)(8 . 0)(2 . 1)(12 . 0)
   (2 . 1)(8 . 0)(2 . 1)(12 . 0)(2 . 1)(1 . 0)(1 . 1)(6 . 0)(3 . 1)(10 . 0)(5 . 1)(7 . 0)
   (2 . 1)(8 . 0)(6 . 1)(9 . 0)(2 . 1)(8 . 0)(5 . 1)(9 . 0)(4 . 1)(4 . 0)(7 . 1)(11 . 0)(8 . 1)
   (2 . 0)(2 . 1)(13 . 0)(6 . 1)(4 . 0)(1 . 1)(100 . 0)))
 ("kt_fixpr"
  ((192 192 192)(20 60 100)(180 70 20))
  ((125 . 0)(5 . 1)(18 . 0)(7 . 1)(16 . 0)(3 . 1)(3 . 0)(3 . 1)(14 . 0)(3 . 1)(5 . 0)(3 . 1)
   (1 . 0)(5 . 2)(7 . 0)(2 . 1)(7 . 0)(2 . 1)(7 . 2)(6 . 0)(2 . 1)(7 . 0)(1 . 1)(3 . 2)(3 . 0)
   (3 . 2)(5 . 0)(2 . 1)(7 . 0)(3 . 2)(5 . 0)(3 . 2)(4 . 0)(3 . 1)(5 . 0)(1 . 1)(2 . 2)(7 . 0)
   (2 . 2)(5 . 0)(3 . 1)(3 . 0)(2 . 1)(2 . 2)(7 . 0)(2 . 2)(6 . 0)(7 . 1)(2 . 2)(7 . 0)(2 . 2)
   (7 . 0)(5 . 1)(1 . 0)(3 . 2)(5 . 0)(3 . 2)(14 . 0)(3 . 2)(3 . 0)(3 . 2)(16 . 0)(7 . 2)
   (18 . 0)(5 . 2)(125 . 0)))
 ("kt_zestprc"
  ((192 192 192)(20 60 100)(150 170 190))
  ((99 . 0)(18 . 1)(6 . 0)(1 . 1)(5 . 0)(1 . 1)(10 . 0)(1 . 1)(6 . 0)(1 . 1)(5 . 0)(1 . 1)
   (10 . 0)(1 . 1)(6 . 0)(1 . 1)(5 . 0)(1 . 1)(10 . 0)(1 . 1)(6 . 0)(1 . 1)(5 . 0)(1 . 1)
   (10 . 0)(1 . 1)(6 . 0)(18 . 1)(6 . 0)(1 . 1)(5 . 0)(1 . 1)(10 . 0)(1 . 1)(6 . 0)(1 . 1)
   (5 . 0)(1 . 1)(10 . 0)(1 . 1)(6 . 0)(1 . 1)(5 . 0)(1 . 1)(10 . 0)(1 . 1)(6 . 0)(1 . 1)
   (5 . 0)(1 . 1)(10 . 0)(1 . 1)(6 . 0)(18 . 1)(6 . 0)(18 . 1)(6 . 0)(1 . 1)(16 . 2)(1 . 1)
   (6 . 0)(1 . 1)(16 . 2)(1 . 1)(6 . 0)(1 . 1)(16 . 2)(1 . 1)(6 . 0)(18 . 1)(99 . 0)))
 ("kt_zestprx"
  ((192 192 192)(20 110 40)(20 60 100))
  ((62 . 0)(1 . 1)(5 . 0)(1 . 1)(16 . 0)(3 . 1)(3 . 0)(3 . 1)(14 . 0)(5 . 1)(1 . 0)(5 . 1)
   (14 . 0)(9 . 1)(16 . 0)(7 . 1)(5 . 0)(13 . 2)(5 . 1)(6 . 0)(1 . 2)(5 . 0)(1 . 2)(5 . 0)
   (7 . 1)(5 . 0)(1 . 2)(5 . 0)(1 . 2)(4 . 0)(9 . 1)(4 . 0)(1 . 2)(5 . 0)(1 . 2)(3 . 0)(5 . 1)
   (1 . 0)(5 . 1)(3 . 0)(1 . 2)(5 . 0)(1 . 2)(4 . 0)(3 . 1)(3 . 0)(3 . 1)(4 . 0)(1 . 2)(5 . 0)
   (1 . 2)(5 . 0)(1 . 1)(1 . 2)(4 . 0)(1 . 1)(5 . 0)(1 . 2)(5 . 0)(1 . 2)(6 . 0)(1 . 2)(10 . 0)
   (1 . 2)(5 . 0)(1 . 2)(6 . 0)(1 . 2)(10 . 0)(14 . 2)(10 . 0)(1 . 2)(5 . 0)(1 . 2)(6 . 0)
   (1 . 2)(10 . 0)(1 . 2)(5 . 0)(1 . 2)(6 . 0)(1 . 2)(10 . 0)(1 . 2)(5 . 0)(1 . 2)(6 . 0)
   (1 . 2)(10 . 0)(1 . 2)(5 . 0)(1 . 2)(6 . 0)(1 . 2)(10 . 0)(14 . 2)(80 . 0)))
 ("kt_sumapr"
  ((192 192 192)(40 40 40))
  ((78 . 0)(13 . 1)(11 . 0)(13 . 1)(11 . 0)(3 . 1)(22 . 0)(2 . 1)(23 . 0)(2 . 1)(22 . 0)(3 . 1)
   (22 . 0)(3 . 1)(22 . 0)(2 . 1)(23 . 0)(2 . 1)(22 . 0)(3 . 1)(20 . 0)(3 . 1)(20 . 0)(3 . 1)
   (21 . 0)(2 . 1)(21 . 0)(3 . 1)(20 . 0)(3 . 1)(20 . 0)(13 . 1)(11 . 0)(13 . 1)(101 . 0)))
 ("kt_skalapr"
  ((192 192 192)(180 70 20)(40 40 40)(20 60 100))
  ((99 . 0)(6 . 1)(18 . 0)(6 . 1)(18 . 0)(2 . 1)(2 . 0)(2 . 1)(18 . 0)(2 . 1)(2 . 0)(2 . 1)
   (18 . 0)(5 . 1)(1 . 2)(18 . 0)(4 . 1)(3 . 2)(22 . 0)(3 . 2)(1 . 3)(1 . 2)(9 . 3)(10 . 0)
   (5 . 2)(9 . 3)(11 . 0)(4 . 2)(7 . 0)(2 . 3)(13 . 0)(3 . 2)(6 . 0)(2 . 3)(13 . 0)(1 . 3)
   (2 . 2)(6 . 0)(2 . 3)(13 . 0)(2 . 3)(1 . 2)(6 . 0)(2 . 3)(13 . 0)(2 . 3)(7 . 0)(2 . 3)
   (13 . 0)(2 . 3)(7 . 0)(2 . 3)(13 . 0)(2 . 3)(7 . 0)(2 . 3)(13 . 0)(11 . 3)(13 . 0)(11 . 3)
   (74 . 0)))
))

;;; Pelna lista bajtow pliku BMP (54 naglowek + piksele BGR = 1782)
(defun ps:kt-ico-bytes (pal rle / out run col)
  (setq out (reverse (list 66 77 246 6 0 0 0 0 0 0 54 0 0 0
                           40 0 0 0 24 0 0 0 24 0 0 0 1 0 24 0
                           0 0 0 0 192 6 0 0 0 0 0 0 0 0 0 0
                           0 0 0 0 0 0 0 0)))
  (foreach run rle
    (setq col (nth (cdr run) pal))
    (repeat (car run)
      (setq out (cons (car col)
                  (cons (cadr col)
                    (cons (caddr col) out))))))
  (reverse out))

;;; Bezpieczne wykonanie wyrazenia (lambda bez lokalnych - wzorzec
;;; zweryfikowany diagnostyka KTTEST2 na buildzie 22.20_2023.10.12).
(defun ps:kt-try (expr / r)
  (setq r (vl-catch-all-apply expr))
  (if (vl-catch-all-error-p r)
    nil
    (if r r T)))

;;; Zapis binarny przez COM ADODB.Stream (wbudowany w Windows).
;;; Konieczny, bo zapis tekstowy LISP gubi bajt 0 na czesci buildow.
;;; Kazdy krok COM wykonywany osobno (kwestia cytowanych lambd
;;; z lokalnymi w ZWCAD - patrz historia v1.7).
(defun ps:kt-write-bin (pth bytes / vbyte vbarr stm sa var ok)
  (setq vbyte (if (boundp 'vlax-vbByte) vlax-vbByte 17))
  (setq vbarr (if (boundp 'vlax-vbArray) vlax-vbArray 8192))
  (setq stm (ps:kt-try '(lambda () (vlax-create-object "ADODB.Stream"))))
  (if (or (null stm) (equal stm T))
    nil
    (progn
      (setq ok T)
      (if (not (ps:kt-try (list 'lambda '()
                    (list 'vlax-put-property stm "Type" 1))))
        (setq ok nil))
      (if (and ok (not (ps:kt-try (list 'lambda '()
                    (list 'vlax-invoke-method stm "Open")))))
        (setq ok nil))
      (setq sa (if ok
                 (ps:kt-try (list 'lambda '()
                   (list 'vlax-make-safearray vbyte
                         (list 'quote (cons 0 (1- (length bytes)))))))
                 nil))
      (if (or (null sa) (equal sa T)) (setq ok nil))
      (if (and ok (not (ps:kt-try (list 'lambda '()
                    (list 'vlax-safearray-fill sa (list 'quote bytes))))))
        (setq ok nil))
      (setq var (if ok
                  (ps:kt-try (list 'lambda '()
                    (list 'vlax-make-variant sa (+ vbarr vbyte))))
                  nil))
      (if (or (null var) (equal var T)) (setq ok nil))
      (if (and ok (not (ps:kt-try (list 'lambda '()
                    (list 'vlax-invoke-method stm "Write" var)))))
        (setq ok nil))
      (if (and ok (not (ps:kt-try (list 'lambda '()
                    (list 'vlax-invoke-method stm "SaveToFile" pth 2)))))
        (setq ok nil))
      (ps:kt-try (list 'lambda '() (list 'vlax-invoke-method stm "Close")))
      (ps:kt-try (list 'lambda '() (list 'vlax-release-object stm)))
      ok)))

;;; Zapis jednej ikony: 1) COM binarnie, 2) awaryjnie tekstowo
;;; (dziala na buildach piszacych bajt 0); kontrola rozmiaru 1782.
(defun ps:kt-ico-emit (name pal rle / pth bytes f sz)
  (setq pth (strcat (ps:kt-dir) "\\" name ".bmp"))
  (setq bytes (ps:kt-ico-bytes pal rle))
  (ps:kt-write-bin pth bytes)
  (setq sz (vl-file-size pth))
  (if (not (and sz (= sz 1782)))
    (progn
      (setq f (open pth "w"))
      (if f
        (progn
          (foreach b bytes (write-char b f))
          (close f)))))
  (setq sz (vl-file-size pth))
  (if (and sz (= sz 1782))
    T
    (progn (if (findfile pth) (vl-file-delete pth)) nil)))

;;; Generacja wszystkich brakujacych ikon z danych wbudowanych
(defun ps:kt-icons-make ( / dir)
  (setq dir (ps:kt-dir))
  (foreach ico *KT-ICO*
    (if (not (findfile (strcat dir "\\" (car ico) ".bmp")))
      (ps:kt-ico-emit (car ico) (cadr ico) (caddr ico))))
  (ps:kt-icons-ok dir))

;;; Ikony: 1) auto-generacja z danych wbudowanych, 2) sciezki
;;; wyszukiwania ZWCAD, 3) awaryjnie pytanie o folder ikon.
(defun ps:kt-icons-fetch ( / dir src pick)
  (setq dir (ps:kt-dir))
  (if (not (ps:kt-icons-ok dir))
    (ps:kt-icons-make))
  (if (not (ps:kt-icons-ok dir))
    (progn
      (foreach n (ps:kt-ikony)
        (if (and (not (findfile (strcat dir "\\" n ".bmp")))
                 (setq src (findfile (strcat n ".bmp"))))
          (vl-file-copy src (strcat dir "\\" n ".bmp"))))
      (if (not (ps:kt-icons-ok dir))
        (progn
          (princ "\nWskaz plik kt_profil.bmp z folderu ikon (raz).")
          (setq pick (getfiled "Ikony TEKTORIA - wskaz kt_profil.bmp" "kt_profil" "bmp" 0))
          (if pick
            (progn
              (setq src (vl-filename-directory pick))
              (foreach n (ps:kt-ikony)
                (if (findfile (strcat src "\\" n ".bmp"))
                  (vl-file-copy (strcat src "\\" n ".bmp")
                                (strcat dir "\\" n ".bmp"))))))))))
  (ps:kt-icons-ok dir))

;;; Menu i pasek budowane DYNAMICZNIE: pozycje tylko dla komend,
;;; ktore sa faktycznie zaladowane (c:PROFIL / c:NPR). Klient
;;; z jednym skryptem widzi tylko swoje; po dokupieniu drugiego
;;; ponowne KTMENU samo rozszerza menu.
(defun ps:kt-mnu-write (icons / pth f dir hasp hass)
  (setq pth (strcat (getenv "TEMP") "\\k-tools.mnu"))
  (setq dir (vl-string-translate "\\" "/" (ps:kt-dir)))
  (setq hasp (if c:PROFIL T nil))
  (setq hass (if c:NPR T nil))
  (setq f (open pth "w"))
  (if (null f)
    nil
    (progn
      (write-line "***MENUGROUP=KTOOLS" f)
      (write-line "" f)
      (write-line "***POP1" f)
      (write-line "**KTPOP" f)
      (write-line "ID_KtTitle  [&TEKTORIA]" f)
      (if hasp
        (write-line "ID_KtProf   [PROFIL - przekroj profilu stalowego]^C^C_PROFIL " f))
      (if (and hasp hass)
        (write-line "            [--]" f))
      (if hass
        (progn
          (write-line "ID_KtNpr    [NPR - nowy profil (zrodlo danych)]^C^C_NPR " f)
          (write-line "ID_KtOpr    [OPR - opis dodatkowy (poza zestawieniem)]^C^C_OPR " f)
          (write-line "ID_KtZpr    [ZPR - opis zestawienia profilu]^C^C_ZPR " f)
          (write-line "ID_KtReg    [REGPR - odswiez opisy wg NPR]^C^C_REGPR " f)
          (write-line "ID_KtFix    [FIXPR - przepnij skopiowane opisy]^C^C_FIXPR " f)
          (write-line "            [--]" f)
          (write-line "ID_KtZstC   [ZESTPRC - zestawienie stali w CAD]^C^C_ZESTPRC " f)
          (write-line "ID_KtZstX   [ZESTPRX - zestawienie stali do Excela]^C^C_ZESTPRX " f)
          (write-line "ID_KtSum    [SUMAPR - zbiorcze zestawienie z pliku]^C^C_SUMAPR " f)
          (write-line "            [--]" f)
          (write-line "ID_KtSkala  [SKALAPR - skala wstawianych blokow]^C^C_SKALAPR " f)
          (write-line "ID_KtVerS   [STALVER - wersja skryptu STAL]^C^C_STALVER " f)))
      (if (and hasp (if c:PROFILVER T nil))
        (write-line "ID_KtVerP   [PROFILVER - wersja skryptu PROFIL]^C^C_PROFILVER " f))
      (if icons
        (progn
          (write-line "" f)
          (write-line "***TOOLBARS" f)
          (write-line "**KT_TB" f)
          (write-line "ID_KtTb     [_Toolbar(\"TEKTORIA\", _Top, _Show, 0, 0, 1)]" f)
          (foreach it (append
              (if hasp
                (list (list "PROFIL - przekroj profilu" "kt_profil" "PROFIL"))
                nil)
              (if hass
                (list
                  (list "NPR - nowy profil"              "kt_npr"     "NPR")
                  (list "OPR - opis dodatkowy"           "kt_opr"     "OPR")
                  (list "ZPR - opis zestawienia"         "kt_zpr"     "ZPR")
                  (list "REGPR - odswiez opisy"          "kt_regpr"   "REGPR")
                  (list "FIXPR - przepnij opisy"         "kt_fixpr"   "FIXPR")
                  (list "ZESTPRC - zestawienie w CAD"    "kt_zestprc" "ZESTPRC")
                  (list "ZESTPRX - zestawienie do Excela" "kt_zestprx" "ZESTPRX")
                  (list "SUMAPR - zestawienie zbiorcze"  "kt_sumapr"  "SUMAPR")
                  (list "SKALAPR - skala blokow"         "kt_skalapr" "SKALAPR"))
                nil))
            (write-line
              (strcat "ID_KtTb_" (nth 1 it)
                      " [_Button(\"" (nth 0 it) "\", \""
                      dir "/" (nth 1 it) ".bmp\", \""
                      dir "/" (nth 1 it) ".bmp\")]^C^C_" (nth 2 it) " ")
              f))))
      (close f)
      pth)))

(defun ps:kt-menu ( / pth ofd icons)
  (vl-load-com)
  (setq icons (ps:kt-icons-fetch))
  (setq ofd (getvar "FILEDIA"))
  (setvar "FILEDIA" 0)
  (if (menugroup "KTOOLS")
    (vl-catch-all-apply
      '(lambda () (command "_.MENUUNLOAD" "KTOOLS"))))
  (setq pth (ps:kt-mnu-write icons))
  (if pth
    (vl-catch-all-apply
      '(lambda () (command "_.MENULOAD" pth))))
  (setvar "FILEDIA" ofd)
  (if (menugroup "KTOOLS")
    (progn
      (vl-catch-all-apply
        '(lambda () (menucmd "P11=+KTOOLS.KTPOP")))
      (if (not icons)
        (princ "\n>> Uwaga: brak ikon kt_*.bmp - pasek pominiety, menu dziala."))
      T)
    nil))

(defun c:KTMENU ()
  (if (ps:kt-menu)
    (princ "\n>> Menu TEKTORIA w pasku menu + pasek ikon (zostaja na stale).")
    (princ "\n>> Nie udalo sie zaladowac menu TEKTORIA - sprawdz dostep do %TEMP%."))
  (princ))

;;; ============================================================
;;; KOMENDA: STALVER - wypisz zaladowana wersje
;;; ============================================================
(defun c:STALVER ()
  (princ "\n=== TEKTORIA  TEK-STAL FREE v1.9 ===")
  (princ))

;;; ============================================================
(princ "\n=== TEKTORIA  TEK-STAL FREE v1.9 zaladowany ===")
(princ "\nKomendy: SKALAPR | NPR | OPR | ZPR | REGPR | FIXPR | ZESTPRC | SUMAPR | ZESTPRX | STALVER")
(princ "\nMenu i pasek ikon: KTMENU (jednorazowo)")
(princ)
