# Gestaltungssystem für Monats- und Jahresansichten – Entwurf E1

**Swift Temporal Graphics · Designentwurf, Stand 18.12.2026**

Status: Das ist ein Entwurfsvorschlag für die gemeinsame Auswahl. Alle Zahlen stammen aus dem beigelegten Prototyp (`prototyp/`). Sie sind am gerenderten Ergebnis gemessen und reproduzierbar.

Die Spezifikation beschreibt nur die **Form**. Gemeint sind Außenformat, Raster, Typografie, Abstände und die Geometrie der Dekoration. Alle Motive sind gekennzeichnete Platzhalter mit der vorgesehenen Proportion und Bildmasse.

---

## 0 Kurzfassung

1. **Eine Basiseinheit u.** Gemeint ist die Versalhöhe (= Ziffernhöhe) der Tageszahl in pt. Alle Zellen, Abstände, Rollen und Dekorationszonen sind Vielfache von u. Die Kegelgröße folgt aus `u / capHeight(Familie)`. Bei einem Familienwechsel bleiben deshalb die sichtbaren Höhen stabil, und nur die Laufweiten wirken auf das Layout.
2. **Der Solver sucht das größte u.** Gesucht ist das größte u, das alle Bedingungen erfüllt. Gedeckelt wird es durch `u_max` je Medium. Fällt u unter `u_ideal`, greift eine feste **Kompensationsfolge** (Stufe 1–4). Danach meldet der Solver einen **Engpass** mit Vorschlag für den Presetwechsel (Stufe 5).
3. **Die Monatskachel ist ein Monatsblatt ohne Außenrand.** Sie hat eine eigene Typoskala und eine feste Zellproportion. Jahresansichten bestimmen deshalb nur Spaltenzahl, Kachelzwischenraum und Jahrestitel. Alles andere ist dieselbe Geometrie wie im Monat.
4. **Lesbarkeit wird aus dem Medium abgeleitet.** Für Druck gilt der Sehwinkel der Ziffernhöhe: 0,20° als Minimum und 0,33° als Ideal beim Betrachtungsabstand. Für Bildschirme gelten Plattform-Untergrenzen.
5. **Dekoration bekommt messbare Zonen.** Jede Zone hat Anker, Zielverhältnis, Maximalanteil und Bildmasse. Titel und Bild werden getrennt verortet. Rahmenecken lassen sich einzeln reservieren.

Empfohlene Richtung: **A „Raster zuerst“ als Skelett**, mit B (Bildblatt) und C (Rahmen) als Dekorationsschichten auf derselben Geometrie (§1).

---

## 1 Gestaltungsrichtungen

| | **A · Raster zuerst** | **B · Bildblatt** | **C · Gerahmte Seite** |
|---|---|---|---|
| Hierarchie | Datum > Titel > Dekoration | Bild ≈ Titel > Datum | Rahmen/Titel > Datum > Ecke |
| Tageszahl | zentriert in Feldzelle, Medium, tnum | oben links in Linienzelle, Regular, Eintragsfläche darunter | wie A |
| Titel | 2,0 u, links, mit Jahreszahl in Light | 2,4–3,2 u, links, großzügig | 2,0 u, links (eine Ecke) oder zentriert (vier Ecken) |
| Dekoration | schmale Markierung oder flaches Band (5:1–7:1) | Band 3:1–4:1 über dem Titel, bis 42 % der Höhe | Linie oder malerischer Rand, Eckornamente |
| Eignung | Bildschirm, Widget, Jahrestafel, schmale Spalte | Wandkalender, Druck, Desktop-Monat mit Einträgen | Geschenkblatt, gerahmte Jahreskacheln |
| Grenzen | wenig Atmosphäre | Bild kostet Höhe, Ratio bestimmt Blattformat | Rahmen kostet in beiden Achsen 2·(t + c) |

**Wahl: A als Geometrie, B und C als Schichten.** Alle drei teilen Zellmodell, Token, Solver und Kompensationsfolge. B unterscheidet sich nur durch Preset-Werte (Zelle `topleft`/`rule`, größere Zellfaktoren) und eine Bildzone. C bringt nur Rahmen- und Eckzonen mit. Damit bleibt jede Variante mit denselben Formeln berechenbar.

---

## 2 Bezugsebenen und Einheiten

| Ebene | Symbol | Definition |
|---|---|---|
| Außenblatt | W × H | Gesamtfläche der Ausgabe. Druck: Endformat ohne Beschnittzugabe. |
| Innenfläche | W_i × H_i | Außenblatt minus Ränder m (und bei Rahmen minus 2·(t + c)) |
| Inhaltsblock | B | KW-Spalte + 7 Tagesspalten (+ Seitenbild oder Markierung). Titel und Raster richten sich daran aus. |
| Monatskachel | w_t × h_t | Monatsblatt ohne Außenrand innerhalb einer Jahresansicht |
| Tageszelle | w_c × h_c | eine von 7 gleichwertigen Spalten × R Bezugszeilen |
| Bildzone | w_b × h_b | Rechteck mit Anker und Zielverhältnis, getrennt von der Titelzone |
| Titelzone | x0…x1, Höhe = Versalhöhe | Titel-Oberkante = Versalhöhe, nicht die Oberlänge |

**Einheiten.** Layoutmaße stehen in **pt** (Bildschirm: 1 pt = 1 iOS-Punkt bzw. 1 CSS-px; Druck: 1 pt = 0,3528 mm). Token stehen in **u**. Verhältnisse werden als **Breite : Höhe** notiert: 3:1 ist ein Querband, 2:3 ein Hochformat. Zellverhältnis r_c = w_c / h_c.

---

## 3 Geometrie des Monats

### 3.1 Formeln

```
Breite:  W = 2m + 2(t+c) + [w_s + a_s] + [w_mk + a_mk] + [w_kw + g_kw] + 7·w_c + 6·g_x
Höhe:    H = 2m + 2(t+c) + [h_b + a_B]ₒ + T + a_T + [h_b + a_B]ᶻ + [h_wd + g_wd] + R·h_c + (R−1)·g_y
```

- `T` = Versalhöhe des Titels, `a_T` = Abstand Titel-Grundlinie → nächstes Element (Unterlängen hängen in a_T)
- `[…]ₒ` = Bildband oben, `[…]ᶻ` = Bildband zwischen Titel und Raster; h_b = Bandbreite / Ratio
- `h_wd` = Wochentag-Versalhöhe + 2·0,45 u; g_wd = 0,35 u
- `w_kw` = max(Laufweite „53“, Laufweite KW-Kopf) in der KW-Rolle
- `R` = Bezugszeilen (§9.4); `w_s` = Seitenbildbreite, `w_mk` = Markierung
- Zellen sind verfügbar als `w_c = (W − Überhang_x)/7` und `h_c = (H − Überhang_y)/R`

### 3.2 Zellbedarf und Zellverhältnis

```
w_c ≥ max( k_w·u ,  Breiteste_Tageszahl + 2p ,  Wochentagslabel + 0,3u )
h_c ≥ max( k_h·u ,  u + 2p )
r_min ≤ w_c / h_c ≤ r_max
```

| Preset | k_w ideal / min / max | k_h ideal / min / max | r_min … r_max | Polster p |
|---|---|---|---|---|
| kompakt (A) | 3,1 / 2,3 / 4,6 | 2,9 / 2,2 / 4,2 | 0,70 … 1,60 | 0,55 u → 0,30 u |
| großzügig (B, Bildschirm) | 6,5 / 4,0 / 12 | 4,6 / 3,0 / 9 | 0,60 … 2,20 | 0,60 u → 0,35 u |
| Wand-Druck (B) | 4,4 / 3,2 / 9 | 3,4 / 2,6 / 7 | 0,75 … 2,20 | 0,45 u → 0,30 u |
| Jahreskachel | 2,4 / 1,9 / 3,2 | 2,0 / 1,6 / 2,8 | 1,0 … 1,5 (fest 1,2) | 0,30 u → 0,20 u |

**Quadrat oder Rechteck?** Das Ideal ist keine feste Ratio, sondern ein Bereich. Quadratische bis leicht hohe Zellen (0,8–1,1) wirken im kompakten Raster am ruhigsten: Die zentrierte Zahl hat optisch gleichen Abstand zu allen Seiten. Querrechteckige Zellen (1,3–2,0) sind für Einträge richtig, denn Text läuft horizontal. Hohe Zellen unter 0,7 lassen die Zahl in einer Säule verloren wirken. Deshalb liegt `r_min` bei 0,7 (kompakt) bzw. 0,6 (Folio, wo die Fläche unter der Zahl Eintragsraum ist).

**Unabhängige Gaps.** g_x und g_y haben dieselben Ideal- und Mindestwerte, werden aber getrennt verteilt. Auf breitem Format (2:1) bindet die Höhe: g_y schrumpft zuerst, während überschüssige Breite g_x bis zum Maximum (0,8 u bzw. 1,4 u) öffnet. Auf hohem Format gilt das Umgekehrte. Beispiel F (Feb 2021, vier Zeilen, „füllend“, 300 × 320): Die Breite bindet. g_x bleibt in Stufe 2 bei 1,5 pt, während g_y auf das Maximum 0,8 u = 9,9 pt wächst.

### 3.3 Exakter Modus

Das Außenmaß W × H ist fest. Ablauf:

1. Bestimme `u* = max{ u : alle Bedingungen erfüllt }` per Bisektion (monoton, weil jeder Bedarf mit u wächst).
2. `u* ≥ u_ideal`: Setze `u = min(u*, u_max)`. Ist `u* > u_max`, meldet der Solver **Überschuss** (`surplus`), siehe 3.5.
3. `u* < u_ideal`: Kompensationsfolge (§5).

### 3.4 Flexibler Modus (Minimum / Ideal / Maximum)

| Fall | Regel |
|---|---|
| Beide Achsen als Bereich | Starte mit W_ideal × H_ideal. **Mangel** (u < u_ideal oder Stufe > 0): Die bindende Achse wächst bis zum Maximum, bis u_ideal ohne Kompensation erreicht ist, danach die andere Achse. **Überschuss** (u = u_max): Das Format zieht sich je Achse bis höchstens zum Minimum auf den Inhalt zusammen. |
| Nur Breite | Die Höhe folgt aus u(W) und dem **idealen** Zellverhältnis k_w/k_h. |
| Nur Höhe | Die Breite folgt aus u(H) und dem idealen Zellverhältnis. |

Gerenderte Belege (A2):

| Eingabe | Ergebnis | Mechanik |
|---|---|---|
| kompakt + Band 4:1, B 320–**360**–480, H 300–**360**–600 | **360 × 400** | Ideal ergibt Stufe 2. Die Höhe bindet und wächst auf 400, danach Stufe 0 mit u = 12,4 |
| kompakt, nur B = 375 | 375 × **317** | u = 13,09 aus der Breite, Höhe bei Zellverhältnis 1,07 |
| großzügig, nur H = 480 | **724** × 480 | Die Höhe allein reicht nicht für u_ideal, daher Stufe 2 |
| kompakt, Ideal 600 × 600, min 300 | **458 × 387** | u_max = 16 erreicht. Das Format schrumpft bis zum Inhalt |

### 3.5 Verteilung der Restfläche

Bleibt nach Festlegung von u Fläche übrig (Ratio-Grenze, u_max), wird sie in dieser Reihenfolge verteilt:

1. **Zellen** bis k_max·u und innerhalb r_min … r_max
2. **Gaps** der betroffenen Achse bis g_max
3. **Ränder.** Horizontal symmetrisch. Vertikal gilt `v_align`: Default `top` (Inhalt oben verankert; die Restfläche unten ist eine benannte freie Zone für Notizen oder Bild). Optional `optical` (40:60) oder `center`.

Bei `rows = natural6` und weniger als 6 Wochen bleibt die Restfläche **unter** dem Raster. So stehen Rasteroberkante und Zeilengrundlinien in jedem Monat einer Serie an derselben Stelle.

### 3.6 Engpassmeldung

Jeder Lauf liefert ein `Result` mit `status ∈ {ok, surplus, reduced, bottleneck}`, der erreichten Stufe und einem Bericht:

```
LayoutReport {
  stage:        0…5                       // höchste angewandte Kompensationsstufe
  u, uStar:     pt                        // gewählte und maximal mögliche Basiseinheit
  trace:        [(stage, uStar)]          // u* je Stufe → zeigt, welche Stufe gewirkt hat
  binding:      .width | .height | .title // bindende Bedingung
  deficitPt:    [axis: pt]                // fehlende Fläche bei u_min, alle Stufen ausgeschöpft
  suggest:      PresetID?                 // nächstes Preset der Rückfallkette
}
```

Beispiel A3, kompakt bei 164 × 172 pt: `bottleneck`, Defizit Breite 8,1 pt bei u_min = 8 pt, Vorschlag `monat-liste`. Die Liste wird gerendert. Der Wechsel geschieht nicht stillschweigend, sondern als Ergebnis mit Meldung. Die aufrufende Ebene entscheidet.

---

## 4 Medien, Formate und Lesbarkeit

### 4.1 Lesbarkeitsgrenzen der Basiseinheit

Druck: `u = d · tan(α)` mit d = Betrachtungsabstand, α_min = 0,20°, α_ideal = 0,33°, u_max = 1,6·u_ideal.

| Medium / Rolle | u_min | u_ideal | u_max | Tageszahl Inter (Kegel) min / ideal |
|---|---|---|---|---|
| Bildschirm · Monat kompakt | 8,0 pt | 12,4 pt | 16,0 pt | 11,0 / 17,0 pt |
| Bildschirm · Monat großzügig | 9,5 pt | 14,5 pt | 22,0 pt | 13,0 / 19,9 pt |
| Bildschirm · Jahreskachel | 5,8 pt | 8,0 pt | 11,0 pt | 8,0 / 11,0 pt |
| Druck Wand, d = 1,5 m | 14,8 pt (5,2 mm) | 24,5 pt (8,6 mm) | 39,2 pt | 20,3 / 33,7 pt |
| Druck Jahresplaner, d = 0,75 m | 7,4 pt | 12,2 pt | 19,6 pt | 10,2 / 16,8 pt |

Absolute Untergrenzen für Labels (Versalhöhe): Bildschirm Wochentag ≥ 5,1 pt, KW ≥ 4,7 pt; Druck Wochentag ≥ d·tan(0,13°), KW ≥ d·tan(0,12°).

### 4.2 Außenformate je Medium

| Medium | Formate (B : H) | Begründung |
|---|---|---|
| Bildschirm schmal | **Breite fix, Höhe flexibel**: 375 × auto; Widget 1:1 (≈ 170–360 pt) | Scrollfläche. Ab 266 pt Breite ist der kompakte Monat bei u_ideal |
| Bildschirm breit | 2:1 (z. B. 1200 × 600), 16:10, 1:1 | Großzügiges Folio ab 692 pt Breite bei 2:1 |
| Druck Monat | **1:√2 hoch** (A4/A3), 1:1 (30 × 30 cm) | Band 3:1 + 5 Wochen füllen 1:√2 fast ohne Rest. A3 ist ideal, A4 erreicht bei 1,5 m nur Stufe 4 (Mindestbreite für u_ideal: 678 pt ≈ 239 mm) |
| Druck Jahr | A3 hoch (3 × 4), A3 quer (4 × 3), 1:√2 | Spaltenzahl ergibt sich aus dem Solver (§10.2) |
| Senkrechtes Jahr | Breite fix (300–420 pt), Höhe frei | 1 × 12 mit Seitenbild 2:3 ab 281 pt bei u_ideal |

### 4.3 Gemessene Mindestbreiten je Layout (Dezember 2026, Inter)

| Layout | Breite für u_min | Breite für u_ideal |
|---|---|---|
| Monat kompakt 1:1 | 172 pt | 266 pt |
| Monat kompakt 2:1 | 284 pt | 440 pt |
| Monat großzügig 1:1 | 325 pt | 497 pt |
| Monat großzügig 2:1 | 454 pt | 692 pt |
| Monat + Band 4:1, Höhe frei | 172 pt | 266 pt |
| Monat + Seitenbild 2:3, 2:1 | 284 pt | 440 pt |
| Jahr 2 Spalten, Höhe frei | 231 pt | 318 pt |
| Jahr 3 Spalten, Höhe frei | 342 pt | 472 pt |
| Jahr 4 Spalten, Höhe frei | 454 pt | 626 pt |
| Jahr 1 × 12 mit Seitenbild 2:3 | 207 pt | 281 pt |
| Wand-Druck 1:√2 + Band 3:1 | 434 pt (153 mm) | 678 pt (239 mm) |

Ein engpassbedingter Wechsel ist an zwei Stellen sichtbar gemacht. **A3** zeigt den Monat von 360 auf 164 pt bis zum Wechsel auf die Liste. **C4** zeigt das Jahr auf 375 pt: 3 × 4 bei fester Höhe 812 pt liefert u = 6,36 (`reduced`), die Scroll-Variante wählt 2 Spalten mit u = 8,89 (`ok`).

---

## 5 Kompensationsfolge

Reicht der Platz für u_ideal nicht, wird in dieser Reihenfolge nachgegeben. Jede Stufe darf nur so weit greifen, bis u_ideal erreicht ist. Stufen 1 und 2 sind stufenlos.

| Stufe | Was gibt nach | Umfang | Begründung |
|---|---|---|---|
| 0 | **Zellverhältnis** | innerhalb r_min … r_max, kostenlos | Formatwechsel absorbieren, ohne etwas zu verkleinern |
| 1 | **Abstände**: Ränder, g_x, g_y, a_T, a_B | Ideal → Minimum, stufenlos (Parameter t₁) | Weißraum ist die billigste Reserve |
| 2 | **Zellpolster**: p, k_w, k_h | Ideal → Minimum (t₂) | Zahl rückt dichter an die Zellkante, bleibt aber gleich groß |
| 3a | **Wochentagslabel** | lang → kurz → Initial (mit vollem zugänglichem Namen) | semantisch verlustfrei |
| 3b | **Titel** | Versalhöhe Ideal → Minimum, dann CLDR-Abkürzung | Titel ist eindeutig, auch gekürzt |
| 3c | **Bildzone** | Band eine Ratio flacher (3 → 4 → 5 → 7), Seitenbild 40 % → 22 % Breite | Dekoration vor Daten |
| 4 | **Schriftgröße der Gruppe** | u_ideal → u_min, **alle Rollen proportional**, Untergrenzen je Rolle | Tageszahlen bleiben als Gruppe gleich groß |
| 5 | **Format- oder Presetwechsel** | Meldung + Vorschlag (Rückfallkette) | nie stillschweigend |

Nach einer Stufe 3 gibt der Solver Abstände zurück, soweit u_ideal das erlaubt (Bisektion über t₁ = t₂).

**Rückfallketten (Vorschlag):**
- Monat: großzügig → kompakt → kompakt ohne Titeljahr → Monatsliste
- Jahr: 4 × 3 → 3 × 4 → 2 × 6 → 1 × 12 (Scroll)
- Dekoration: Band 3:1 → 4:1 → 5:1 → 7:1 → Markierung → keine

**Was sich nie automatisch ändert:** KW-Spalte und Wochentagsleiste ein- oder ausblenden, Wochenstart, die Zahl der Tagesspalten, die Zuordnung von Datum zu Zelle. Das geschieht nur durch einen gemeldeten Presetwechsel.

Ein Beispiel aus dem Druck: Auf A3 bindet die Wochentagsleiste mit ausgeschriebenen Namen („Donnerstag“). u* steigt nach Stufe 3a von 20,5 auf 30,8 pt. Das Ideal 24,5 pt wird also durch „Mo … So“ erreicht, nicht durch kleinere Schrift.

---

## 6 Typografie

### 6.1 Rollen

Größen sind als **Versalhöhe** angegeben (in u bzw. u_t für die Kachel). Die Kegelgröße ergibt sich als Versalhöhe / capHeight.

| Rolle | Start (Ideal) | Untergrenze | Skalierung | Schnitt | Ziffern | Ausrichtung / Grundlinie | Kontrast |
|---|---|---|---|---|---|---|---|
| **Jahrestitel** | 3,6 u_t | 2,5 u_t | mit u_t | Display SemiBold | proportional | links am Kachelblock, optischer Randausgleich | Tinte 100 % |
| **Monatstitel Einzelblatt** | 2,0 u (kompakt) · 2,4 u (Wand) · 3,2 u (großzügig) | 1,5 · 1,8 · 2,2 u, dann Abkürzung | mit u, Stufe 3b | Display SemiBold; Jahreszahl Display Light, 50 % Grau | proportional | links (Default) oder zentriert. Oberkante = Versalhöhe am Inhaltsoberrand | 100 % / 52 % |
| **Monatstitel Jahreskachel** | 1,35 u_t (1,5 im 1 × 12) | 1,1 u_t | gemeinsam für alle 12 | Display SemiBold | proportional | links am Kachelblock | 100 % |
| **Tageszahl** | 1,0 u | u_min (§4.1) | Basiseinheit | Bildschirm Medium, Druck Regular | **tnum + lnum** | kompakt zentriert, Grundlinie = Zellmitte + u/2. Folio oben links, Grundlinie = Zelloberkante + p + u | Tinte; Sonntag Akzent (150/62/52) |
| **Wochentag** | 0,62 u | max(0,62 u, Label-Untergrenze) | mit u, Formwechsel in 3a | SemiBold, VERSAL, +6 % Laufweite (lange Form: Medium, gemischt) | – | über der Spalte zentriert (Folio: linksbündig auf p) | 43 % Grau |
| **Kalenderwoche** | 0,56 u (0,62 u im 1 × 12) | max(…, KW-Untergrenze) | mit u | Regular, Kopf SemiBold VERSAL | **tnum** | rechtsbündig in eigener Spalte, **gleiche Grundlinie wie die Tageszahlen der Zeile** | 58 % Grau |

**Zeilenhöhe/Grundlinie.** Das Layout arbeitet mit Versalhöhen-Boxen statt mit Zeilenhöhen: Oberkante = Versalhöhe, Unterlängen hängen in den nachfolgenden Abstand. Mindestbedingung: a_T ≥ Tinten-Unterlänge des Titels + 0,3 u. Gemessen bei T = 2,0 u: „August“ 0,58 u (Inter) bzw. 0,57 u (Montserrat), „Juli“ 0,03 u. Daraus folgt a_T_min = 0,9 u ≥ 0,58 + 0,3, die Untergrenze ist also knapp ausgelegt. Die hhea-Unterlänge (0,66 u bzw. 0,72 u) wäre zu konservativ. Bei größeren Titelfaktoren gilt a_T_min = max(0,9 u; 0,29·T + 0,3 u).

### 6.2 Abstände (Token in u)

| Token | Start/Ideal | Minimum | Maximum | Gilt für |
|---|---|---|---|---|
| Außenrand m | 1,6 (kompakt) · 2,4 (großzügig) | 1,0 · 1,4 | aus Restfläche | Monat; Druck zusätzlich ≥ 10 mm |
| Abstand nach Titel a_T (Grundlinie → nächstes Element) | 1,5 · 2,0 · 1,4 (Wand) · 1,1 (Kachel) | 0,9 · 1,2 · 0,9 · 0,7 | – | |
| Abstand vor/nach Bild a_B | 1,6 | 1,0 | – | Band oben: nach dem Bild. Band dazwischen: davor gilt a_T, danach a_B |
| Abstand Seitenbild a_s | 1,6 (Kachel 1,0–1,2) | – | – | |
| Zellpolster p | 0,55 · 0,60 · 0,45 · 0,30 | 0,30 · 0,35 · 0,30 · 0,20 | – | |
| g_x / g_y | 0,28 · 0,50 · 0,35 · 0,10 | 0,12 · 0,20 · 0,15 · 0 | 0,8 · 1,4 · 1,0 · 0,5 | getrennt je Achse |
| Wochentagsleiste | Polster 0,45 (Kachel 0,35), danach 0,35 (0,25) | – | – | |
| KW-Spalte → Raster g_kw | 0,7 (großzügig 0,9) | – | – | ≥ 2·g_x, damit die KW nicht als Tageszahl gelesen wird |
| Kachelzwischenraum G | 2,6 u_t | 1,8 u_t | 5,0 u_t | **G ≥ 3·max(g_x, g_y)**, damit die Monate als Gruppen erkennbar bleiben |
| Jahresrand | 2,4 u_t | 1,6 u_t | – | Druck ≥ 10 mm |
| Rahmen: Strich t | 0,10 u (≥ 0,75 pt) | – | – | Band-Rand: 0,9 u |
| Rahmen: Innenfreiraum c | 1,5 u (Kachel 1,1) | – | – | |
| Eckzone q | 4,2 u (Kachel 3,2) | – | – | Abstand Titel ↔ Eckzone 0,6 u |

### 6.3 Ziffern: tabellarisch oder proportional

Gemessen im Renderer (Pillow/FreeType/HarfBuzz), Werte in u bei Versalhöhe = 1:

| Messwert | Inter | Montserrat | DM Sans |
|---|---|---|---|
| Versalhöhe / em · x-Höhe / em | 0,728 · 0,546 | 0,700 · 0,517 | 0,700 · 0,526 |
| Ober-/Unterlänge (hhea) / em | 0,969 / 0,241 | 0,968 / 0,251 | 0,992 / 0,310 |
| Kegel je u | 1,374 | 1,429 | 1,429 |
| tnum vorhanden | ja | ja | **nein** |
| breiteste Tageszahl 1–31, tnum | 1,781 | 2,000 | – |
| breiteste Tageszahl, proportional | 1,749 | 1,773 | 1,834 |
| schmalste Tageszahl, proportional | 0,570 | 0,528 | 0,469 |
| Seitenfleisch „11“ (tnum) links / rechts | 0,140 / 0,113 | 0,204 / 0,156 | 0,044 / 0,104 |
| Titel „Juli“: linkes Fleisch | +0,043 | **−0,019** (Überhang) | +0,033 |
| „September“ (Titelschnitt) | 6,93 | 8,21 | 7,36 |
| „Dezember 2026“ | 9,79 | 11,46 | 10,43 |
| „Październik“ | 7,17 | 8,57 | 7,42 |
| „DO“ versal +6 % · „NIEDZ.“ | 2,13 · 5,00 | 2,47 · 5,48 | 2,20 · 4,80 |
| „Donnerstag“ · KW „53“ | 7,66 · 1,78 | 8,61 · 2,00 | 7,79 · 1,72 |

Ergebnis:

- **tnum für Tageszahl und KW.** Der Breitenbedarf der Zelle ist damit ein einziger Wert (`2 × Ziffernbreite`). KW-Zahlen stehen rechtsbündig in einer Spalte, und Zahlen in Folio-Zellen haben eine gleiche linke Kante ohne Flattern.
- **Ohne tnum** (DM Sans) bleibt das Layout stabil, wenn (1) der Zellbedarf aus der **gemessenen breitesten Zahl 1–31** statt aus „00“ berechnet wird und (2) zentrierte Zahlen nach Laufweite zentriert werden. Bei einstelligen proportionalen Zahlen kann die Zentrierung über die Tinte optisch ruhiger sein. Linksbündige Zahlen im Folio werden um das linke Fleisch der ersten Ziffer verschoben (optischer Randausgleich). Der Überlauftest besteht mit DM Sans in allen Fällen (`tests.py`).
- **Titel** setzt proportional mit optischem Randausgleich: x = Blockkante − linkes Fleisch des ersten Glyphs. Montserrats „J“ hängt 0,019 u über, Inters 0,043 u ein.

### 6.4 Familienwechsel: was sich ändert, was stabil bleibt

Titel- und Kalenderfamilie sind getrennte Parameter (`family_title`, `family_cal`). Gleiche Daten und Außenfläche, 360 × 360 pt (Ansicht D):

| Maß | Inter | Montserrat | Änderung |
|---|---|---|---|
| u (Versalhöhe Tageszahl) | 12,57 pt | 12,50 pt | −0,6 % |
| Kegel Tageszahl | 17,28 pt | 17,85 pt | +3,3 % (capHeight) |
| Zelle w_c × h_c | 38,97 × 47,64 | 38,74 × 47,78 | ≈ stabil |
| KW-Spalte w_kw | 17,06 pt | 19,13 pt | +2,07 pt (Kopf „KW“ bindet) |
| breiteste Tageszahl | 22,39 pt | 24,99 pt | +12 %, bindet hier nicht |
| Titelbreite „Dezember 2026“ | 246 pt | 286 pt | +16 % |
| Stufe | 0 | 0 | – |
| Bei 300 pt Breite | Stufe 2 | **Stufe 3** (Wochentag + Titel) | |
| Jahreskachel 600 × 800 | u 9,45, w_c = 2,4 u | u **9,04**, w_c = 2,6 u | −4,3 %, Ziffernbreite bindet |

**Gemeinsam ändern dürfen sich:** Kegelgrößen aller Rollen (über capHeight), KW-Spaltenbreite, Wochentagsform (Stufe 3a), Titelgröße und -kürzung (Stufe 3b), Mindestzellbreite und damit u, wenn die Laufweite bindet. **Stabil bleiben:** Versalhöhen aller Rollen (bei unverändertem u), Zeilenhöhen, Gaps, Ränder, Bildzonen, Zuordnung Datum → Zelle.

**Vorhersage eines Fontwechsels.** Je Familie werden vier Laufweitenfaktoren in u gemessen: f_num (breiteste Tageszahl), f_wd (breitestes Wochentagslabel der gewählten Form), f_kw (max(„53“, KW-Kopf)) und f_T (längster Titel). Der Zellbreitenbedarf ist `k_w,eff = max(k_w, f_num + 2p_k, f_wd + 0,3)`. Ändert sich der maximale Term nicht, bleibt u bis auf den KW-Spaltenanteil gleich. Wird ein Inhaltsterm maßgeblich, gilt bei breitenbegrenzten Layouts `u = (W − absolute Anteile) / Σk` (Summe der Breitenkoeffizienten in u), und die Höhe ist erneut zu prüfen. Beispiel Montserrat-Kachel, 3 Spalten auf 600 pt: Der Zellbedarf steigt von 2,4 u auf 2,0 + 2·0,3 = 2,6 u. Die Blattbreite wächst damit von 62,2 u auf 66,6 u, also u ≤ 600 / 66,6 = 9,0 pt. Die Breite wird statt der Höhe bindend (Inter: Höhe bei 9,45). Gemessen: 9,04 pt. Der Titel wirkt nur, wenn `f_T · T > Blockbreite`. Dann greift Stufe 3b.

### 6.5 Titel unter Platzdruck

- Kein Umbruch innerhalb eines Monatsnamens. Erlaubt ist nur, die Jahreszahl in eine zweite Zeile zu setzen (offener Parameter, im Prototyp nicht aktiviert).
- Reihenfolge: Titelgröße bis Minimum → **CLDR-Abkürzung** (de: „Sept.“, „Dez.“; pl: „paź“) → Engpass. Gekürzt wird die ganze Gruppe gleich (in Jahreskacheln alle 12 Titel oder keiner).
- **Links** ist der Default. Die Kante fluchtet mit dem Inhaltsblock, und lange und kurze Namen beginnen am selben Ort. **Zentriert** nur bei symmetrischer Dekoration (vier Ecken). Bei einer Ecke oben rechts endet die Titelzone vor der Eckzone (Ansicht B3, Zonen sichtbar).
- Gemessen (E): pl „Październik 2026“, ohne KW, 300 × 340. Bei Titel 2,0 u passt er (Stufe 3a). Bei Titel 3,0 u (min 2,4) wird er abgekürzt zu „paź 2026“ bei u = 12,4. Bei 230 pt greift Stufe 4.

---

## 7 Durchgerechnete Beispiele

### 7.1 Monatsblatt kompakt, 360 × 360 pt, Dezember 2026, Inter (Ansicht H, links)

Stufe 0, **u = 12,57 pt** (die Breite bindet), Tageszahl 17,28 pt Inter Medium tnum.

| Posten | Formel | pt |
|---|---|---|
| Ränder 2m | 2 · 1,6 u | 40,23 |
| KW-Spalte w_kw | max(„53“ 12,55; „KW“ 17,06) | 17,06 |
| g_kw | 0,7 u | 8,80 |
| 6 · g_x | 6 · 0,28 u | 21,12 |
| **7 · w_c** | 360 − Summe | 272,79 → **w_c = 38,97 = 3,1 u** |
| Ränder 2m | | 40,23 |
| Titel T | 2,0 u | 25,14 (Kegel 34,56 pt Display SemiBold) |
| a_T | 1,5 u | 18,86 |
| Wochentagsleiste | 0,62 u + 2 · 0,45 u | 19,10 (Label 7,79 pt Versalhöhe, Kegel 10,71) |
| g_wd | 0,35 u | 4,40 |
| 4 · g_y | 4 · 0,28 u | 14,08 |
| **5 · h_c** | 360 − Summe | 238,19 → **h_c = 47,64**, r_c = 0,82 |

Kontrollen: Zahlbedarf 22,39 + 2 · 6,91 = 36,21 ≤ 38,97 · „DO“ 16,61 ≤ 38,97 − 3,77 · Titel 246,2 ≤ Block 319,8 · KW 7,04 pt Versalhöhe (9,68 pt Kegel).
Grundlinien: Titel 45,25 · Wochentage 77,56 · Raster-Oberkante 87,61 · erste Zahlenzeile 117,71.

### 7.2 Kachel im Jahresraster, 600 × 800 pt, 3 × 4, Inter (Ansicht H, unten)

**u_t = 9,45 pt** (die Höhe bindet), Zelle fest 2,4 u × 2,0 u = 22,68 × 18,90, g_x = g_y = 0,1 u = 0,95.

| Kachel | pt | Blatt | pt |
|---|---|---|---|
| Blockbreite 7 · 22,68 + 6 · 0,95 | **164,4** | Rand 2 · 2,4 u | 45,4 |
| Titel 1,35 u + a_T 1,1 u | 12,76 + 10,40 | Jahrestitel 3,6 u + 2,4 u | 34,0 + 22,7 |
| Wochentagsleiste 5,86 + 2 · 3,31 + 2,36 | 14,84 | 4 Kachelzeilen | 624,4 |
| 6 Bezugszeilen + 5 Gaps | 118,1 | 3 · G (2,6 u) | 73,7 |
| **Kachelhöhe** | **156,1** | Summe Höhe | 800 ✓ |

Die Restbreite von 12,2 pt geht in G_x (24,6 → 30,7 pt). Titel: längster („September“) 88,4 pt ≤ 164,4.

### 7.3 Druckprobe Wandkalender A3 hoch, 297 × 420 mm (Ansicht G, PDF/PNG 300 dpi)

Stufe 3a, **u = 24,5 pt (8,6 mm Ziffernhöhe)** = u_ideal bei 1,5 m. Sichtbare Größen: **Tageszahl 33,7 pt**, **Titel 80,8 pt** (Versalhöhe 58,8 pt), **Wochentag 20,9 pt** (kurze Form), **KW 18,9 pt**. Zelle 97,5 × 130,0 pt (34,4 × 45,9 mm), Rand 34 pt (12 mm), Band 3:1 mit 257,9 pt Höhe = 21,7 % der Blatthöhe.

---

## 8 Semantik der Kalenderelemente

### 8.1 Wochentagsleiste

- Varianten **mit und ohne** Leiste. Ohne Leiste entfällt `h_wd + g_wd`. Die frei werdende Höhe geht im Einzelblatt an die Zellen, im Jahrespreset nicht (8.3).
- Formen: `wide` (Montag), `short` (Mo, VERSAL), `narrow` (M). Es wird die breiteste Form gewählt, die in `w_c − 0,3 u` passt, und zwar nur in Stufe 3a. Davor gilt die bevorzugte Form des Presets.
- **Mehrdeutige Initialen** (de M/D/M/D/F/S/S, en T/T, S/S, pl P/P, S): Jedes Label trägt den vollständigen Namen als zugänglichen Namen (`weekday_a11y`). Die Leiste bekommt die Rolle „Spaltenkopf“. Initialen sind nur in Jahreskacheln und ab Stufe 3a zulässig.

### 8.2 Kalenderwochen-Spalte

- Eigene Spalte links **außerhalb** der sieben Tagesspalten, getrennt durch g_kw ≥ 2·g_x, kleinere Versalhöhe (0,56 u) und 58 % Grau. Der KW-Kopf („KW“, „Wk“, „Tydz.“) steht in der Wochentagsleiste auf derselben Grundlinie.
- **ISO-Wochenjahr und Wochenzahl.** Angezeigt wird nur die Zahl. Der zugängliche Name nennt das Wochenjahr („Kalenderwoche 53 des Jahres 2020“), siehe Jan 2021.
- **Donnerstagsregel** für jeden Wochenstart: Die Zeile trägt die ISO-Woche ihres Donnerstags. Bei Montagsstart ist das identisch mit allen Tagen der Zeile. Bei Sonntagsstart gehören 6 von 7 Tagen zu dieser Woche, nur der Sonntag zur Vorwoche. Der Prototyp erkennt solche Zeilen (`rows_touching_two_iso_weeks`, Jan 2021: 4 Zeilen). Alternative, falls das Produkt das verlangt: Locale-Wochenzählung statt ISO, dann aber mit eigenem Kopf („Wk“ statt „KW“).
- Die KW ist eine Eigenschaft der Woche, nicht der Slots. Leere Slots bleiben ohne Datum, die Zeile behält ihre Woche.

### 8.3 Ausgeblendete Elemente

| Element ausgeblendet | Einzelblatt | Jahrespreset |
|---|---|---|
| Wochentagsleiste | Höhe an die Zellen | **Reserve bleibt**, wenn eine Kachel derselben Zeile sie zeigt; sonst für alle 12 entfernt |
| KW-Spalte | Breite an die Zellen | für alle 12 gleich (gemeinsames Kachelmaß) |
| Titeljahr | Titel kürzer, keine Geometrieänderung | – |
| Bild (fehlt) | Zone **kollabiert**, Fläche an das Raster | Zone **bleibt** als neutrale Tonfläche, damit Grundlinien fluchten |

### 8.4 Wochenzeilen: natürlich oder fester Sechser-Rhythmus

| Modus | Bezugszeilen R | gezeichnet | Wirkung |
|---|---|---|---|
| `fill` | natürlich (4–6) | natürlich | maximale Zellhöhe je Monat. Rasterhöhe und Zeilenlage springen zwischen den Monaten (Feb 2021: 4 Zeilen mit breiten Gaps) |
| `natural6` | 6 | natürlich | gleiche Zellen und Grundlinien in jeder Serie. Restfläche unter dem Raster: 0 / 40 / 79 pt bei 6 / 5 / 4 Wochen (300 × 320) |
| `fixed6` | 6 | 6 Slots, leere als neutrale Kontur | sichtbarer Rhythmus. Leere Slots haben keine Zahl, keine Fläche und kein Datum |
| `yearmax` | max. Wochen des Jahres | natürlich | spart eine Zeile in Jahren ohne 6-Wochen-Monat (selten) |

**Empfehlung:** `fill` für allein stehende Bildschirmmonate. `natural6` für Monatsserien und Druck. `fixed6` (ohne Konturen) für alle Jahreskacheln, denn nur so fluchten die Zeilengrundlinien zwischen den Kacheln einer Reihe.

### 8.5 Leserichtung

- Jahrestafel **zeilenweise** (Jan Feb Mär / Apr Mai Jun …). Der Monatstitel steht immer über seinem Raster auf der Kachelkante. Der Kachelzwischenraum G ≥ 3·g sorgt dafür, dass Zahlen nie der Nachbarkachel zugeordnet werden.
- 1 × 12 mit wechselndem Seitenbild: Titel und KW stehen immer an der Rasterkante, eine Trennlinie liegt mittig in G_y. Die Kachelhöhe ist konstant. Die Chronologie trägt der senkrechte Rhythmus, nicht die Bildseite.
- Motivzuordnung: Motiv n ↔ Kachel n, geprüft für 2026 (`tests.py`).

---

## 9 Bildzonen und Rahmen

### 9.1 Zonen

| Zone | Anker | Zielverhältnis (B:H) | Innenabstand | Maximalausdehnung | Ausrichtung | erlaubte Bildmasse |
|---|---|---|---|---|---|---|
| **Band oben** | Inhaltsoberkante, volle Innenbreite | 3:1 (Master), 4:1, 5:1, 7:1 | danach a_B = 1,6 u | h_b ≤ 50 % H_i (Druck 42 %), Kachel 40 % | über Titel | dicht erlaubt, Masse an den Seiten bevorzugt |
| **Band dazwischen** | unter Titel, Blockbreite | 4:1 … 7:1 | davor a_T, danach a_B | wie oben | zwischen Titel und Wochentagen | **luftig**, ruhige Mitte ≥ 40 % der Breite |
| **Seitenbild** | links/rechts, Oberkante = Titel-Versalhöhe | 1:1, 3:4, 2:3 | a_s = 1,6 u (Kachel 1,0–1,2) | w_s ≤ 40 % W_i (Stufe 3c: 22 %), Höhe ≤ Inhaltshöhe | oben bündig | dicht oder luftig |
| **Markierung** | links/rechts, volle Inhaltshöhe | ≈ 1:12 … 1:25 | 0,9 u | Breite 0,6–0,7 u | – | Farbfläche bzw. Farbverlauf des Monats |

Ein **7:1-Band ist eine andere Flächenaufgabe als ein 3:1-Banner.** Auf 420 pt Breite kostet 3:1 25 % der Blatthöhe, 4:1 20 %, 5:1 16 % und 7:1 12 % (B1). Bei 7:1 trägt das Bild keine Szene mehr, sondern ein Ornamentband mit Masse an beiden Enden. Für Motive aus dem 3:1-Bestand ist 7:1 nur mit Neukomposition sinnvoll (9.3).

**Spalte oder Zeile?** Ein Seitenbild braucht eine eigene Spalte, sobald w_s > 2 u ist. Erst ab 2:1-Formaten oder in breiten Jahreskacheln kostet es weniger u als ein Band (B2: 720 × 360 mit 1:1 links bei u = 14,9, also ohne Verlust gegenüber dem undekorierten Blatt). Bänder brauchen immer eine eigene Zeile. Auf schmalen Bildschirmen ist das Band die günstigere Form, weil es nur Höhe kostet und die Breite die knappe Achse ist.

### 9.2 Rahmen und Ecken

- **Strich** t = 0,10 u (≥ 0,75 pt). **Malerischer Rand** als Band 0,9 u. **Innenfreiraum** c = 1,5 u (Kachel 1,1 u). Das Raster hält c auf allen Seiten.
- **Eckzonen** sind einzeln reservierbar (`tl`, `tr`, `bl`, `br`). Kantenlänge q = 4,2 u, Ornament **mittig auf der Rahmenecke** (wächst ein). Die Papierfläche unterbricht die Rahmenlinie im Radius 0,3 q.
- **Einwachsen** spart Innenfläche: Nach innen ragt nur q/2. Dafür braucht der Außenrand m ≥ q/2 + 0,4 u. Ohne Einwachsen müsste die volle Zone q innen freigehalten werden.
- **Nur oben rechts:** Der Titel steht links, seine Zone endet bei `x_Inhalt,rechts − (q/2 + 0,6 u − c)`. Das Raster bleibt voll breit, weil die Eckzone nur in die Titelzeile ragt (q/2 = 2,1 u < c + t + T).
- **Alle vier Ecken:** Der Titel ist zentriert zwischen den oberen Eckzonen. Der untere Freiraum wächst auf `q/2 + 0,3 u`, damit die letzte Zeile nicht unter die unteren Ornamente gerät. Kosten in Ansicht B3 (420 × 460): Linie mit vier Ecken bleibt in Stufe 0, malerischer Rand mit vier Ecken braucht Stufe 2.

### 9.3 Aufnahmeregeln für Bilder

| Abweichung Bildratio ↔ Zone | Verhalten |
|---|---|
| ≤ 15 % (log) | Füllen mit Beschnitt um einen Fokuspunkt. Sichere Fläche = mittlere 80 % je Achse |
| 15 % … 45 % Höhenverlust (z. B. 3:1 → 4:1: −25 %, → 5:1: −40 %) | nur mit hinterlegtem Fokus oder Ausschnitt aus dem Bestand, sonst Platzhalter |
| > 45 % (3:1 → 7:1: −57 %) | **Neukomposition erforderlich.** Bis dahin ein gekennzeichneter Platzhalter in Zielratio |
| Skalierung | Druck effektiv ≥ 200 dpi (2 172 px Master → max. 276 mm Bandbreite), Bildschirm ≥ 1 Gerätepixel pro Bildpixel. Kein Hochskalieren über diese Grenze, sonst Warnung im Bericht |
| fehlendes Bild | Einzelblatt: Zone kollabiert. Jahresansicht: neutrale Tonfläche in Monatsfarbe 14 % |
| Bildmasse | Prüfung mit dichtem und luftigem Platzhalter (B4). Band dazwischen nur luftig |

---

## 10 Jahresansichten

### 10.1 Prinzip

Die Kachel ist ein Monat mit `margin = 0`, Preset `jahr-kachel`, fester Zellproportion (1,2), `fixed6` und gemeinsamer Titelgröße. Alle 12 Kacheln haben **identische Maße**. Gemessen wird am längsten Titel und an 6 Bezugszeilen. Die Jahresansicht selbst übernimmt nur vier Aufgaben: Spaltenwahl, Kachelzwischenraum, Jahrestitel und Verteilung der Restfläche.

### 10.2 Spaltenwahl

Für jede Option c ∈ {1, 2, 3, 4, 6} berechnet der Solver u*(c).

- **Blatt (H fest):** das größte u*. Bei Gleichstand gewinnt die Option mit mehr Spalten.
- **Scroll (H frei):** die meisten Spalten, die u_ideal erreichen. Sonst das größte u*.

Gemessen:

| Ansicht | u* je Spaltenzahl | Wahl |
|---|---|---|
| A3 hoch, Band 4:1 (C1) | 3: 11,20 · 4: 10,47 | **3 × 4**, u = 11,2 (Stufe 4 bei Druck d = 0,75 m) |
| A3 quer, gerahmt (C2) | 4: 10,02 · 3: 7,61 | **4 × 3** |
| Tablet 1024 × 1366, Seitenbild 1:1 (C3) | 1: 5,94 · 2: 11,0 · 3: 9,18 · 4: 6,88 | **2 × 6** |
| 375 pt, Höhe 812 (C4) | 3: 6,36 · 2: 6,88 | 3 × 4 nur `reduced` |
| 375 pt, Scroll (C4) | 3: 6,36 · 2: 9,42 · 1: 11,0 | **2 × 6** (meiste Spalten ≥ 8,0) |

### 10.3 Senkrechtes Jahr 1 × 12

390 pt Breite, Seitenbild 2:3 links/rechts wechselnd: u = 10,6, Kachel 339 × 177 pt, Gesamthöhe 2 590 pt. Mit schmaler Markierung: u = 11,0 (gedeckelt), Kachel 232 × 183, zentriert. Die Markierung ist die Variante für schmale Displays unter 281 pt, wo das Seitenbild unter u_ideal fällt.

---

## 11 Entscheidungsmatrix

| Entwurf | Nutzen | Flächenkosten | Grenzen | Medium |
|---|---|---|---|---|
| Monat kompakt (A) | höchste Datumsdichte, robust gegen Formate | Referenz | keine Einträge | Bildschirm, Widget ≥ 172 pt |
| Monat großzügig/Folio (B) | Eintragsfläche, ruhige Linien | ≈ 1,9 × Breite für u_ideal (497 statt 266 pt bei 1:1) | unter 497 pt (1:1) nicht ideal | Desktop, Tablet, Druck |
| Wand-Druck (B) | Lesbar aus 1,5 m | – | A4 erreicht nur Stufe 4 | Druck A3, 30 × 30 cm |
| Band 3:1 über Titel | Atmosphäre, nutzt den 3:1-Bestand ohne Beschnitt | 25 % der Höhe bei 420 pt | bestimmt die Blatthöhe | Druck, Bildschirm hoch |
| Band 4:1 / 5:1 | Bild bei weniger Höhe | 20 % / 16 % | 3:1-Master −25 % / −40 % | Bildschirm, Kachel |
| Band 7:1 | Ornamentband | 12 % | Neukomposition nötig | schmale Bildschirme, Kacheln |
| Seitenbild 1:1 / 2:3 | Bild ohne Höhenverlust | 30–40 % Breite | erst ab 2:1 kostenneutral | Desktop 2:1, Jahr 2 × 6, 1 × 12 |
| Markierung | Monatsfarbe, Chronologie im Scroll | 1,6 u Breite | kein Motiv | schmale Spalte, Jahr |
| Rahmen 1 Ecke | Akzent, Titel links bleibt | 2 (t + c) je Achse ≈ 3,2 u | – | Geschenkblatt, Kacheln |
| Rahmen 4 Ecken | symmetrische Seite | zusätzlich unten q/2 | Titel muss zentriert sein | Druck |
| Jahr 3 × 4 / 4 × 3 | Überblick auf einer Seite | 6-Zeilen-Reserve | u durch Höhe begrenzt | A3, Desktop |
| Jahr 2 × 6 | Lesbarkeit auf Tablet/Phone | Scroll | – | Tablet, Phone-Scroll |
| Jahr 1 × 12 | Bilder groß, klare Chronologie | höchste Höhe | kein Überblick | Phone |

**Wiederverwendbare Geometrieregeln (Monat = Jahr):** Basiseinheit u, Zellbedarf (3.2), Ratiobereich, Gaps je Achse, Wochentagsleiste und Formwahl, KW-Spalte und Donnerstagsregel, Titel mit optischem Randausgleich, Zonenmodell für Band, Seite, Markierung und Rahmen, Kompensationsstufen 1–3 und tnum-Regel.
**Nur im Jahr:** gemeinsames Kachelmaß, `fixed6`, gemeinsame Titelgröße und Kürzung, Spaltenwahl, G ≥ 3·g, Bildreserve bei fehlendem Motiv, wechselnde Bildseite im 1 × 12.

---

## 12 Kandidaten für eine spätere Übernahme und offene Parameter

**Übernahmekandidaten**

1. u als Versalhöhe mit Kegel = u / capHeight (familienstabil)
2. Kompensationsfolge 0–5 mit `LayoutReport` (trace, binding, deficit, suggest)
3. Zellbedarf aus gemessener breitester Tageszahl, tnum-Regel
4. Donnerstagsregel für KW bei beliebigem Wochenstart
5. Zeilenmodi `fill` / `natural6` / `fixed6`. `fixed6` für Kacheln entspricht dem Bestand
6. Zonenmodell mit Maximalanteilen. Eckzonen mittig mit `grow_in`
7. Spaltenwahl Jahr: Blatt → max. u, Scroll → meiste Spalten ≥ u_ideal

**Bewusst offen**

- Sehwinkel 0,20° / 0,33° und Label-Untergrenzen: an realen Ausdrucken prüfen
- Vertikale Lage bei Restfläche: `top` oder `optical` für Druck
- Jahreszahl im Titel als zweite Zeile (Stufe 3b vor der Abkürzung?)
- Wochenende hervorheben: nur Sonntag-Akzent oder Samstag/Sonntag
- Marker- und Annotationsreserve in Zellen: im Entwurf nicht modelliert
- k_w/k_h des Folio, wenn echte Einträge gemessen werden
- Neukompositionsgrenze (45 %) und sichere Fläche (80 %) mit den echten Motiven verifizieren

---

## 13 Abgleich mit Bestand und R0

Dieser Abgleich wurde **nach** dem Entwurf gemacht. Gelesen wurden `Design/TG06-Month-Facets.md`, `Design/Content-and-Layout.md`, `Atlas/A0/README.md`, `Design/Tokens/atlas-tokens.json` sowie `MonthFacetLayout.swift` und `MonthRenderer.swift` am Commit `023eac9`. **Nicht verfügbar** waren der lokale Branch `work/month-sheet-layout-r0` (Commit `6ce5894`, nicht im Remote), `Month-Sheet-Layout-R0.md`/`.png` und die Studien-PNGs/PDF. Der R0-Abgleich bleibt deshalb ein Fragenkatalog.

| Thema | Bestand (TG06/A0) | Entwurf E1 | Verhältnis |
|---|---|---|---|
| Jahresraster | bis zu 3 Spalten, zeilenweise, gleiche Kacheln | Spaltenwahl aus {1, 2, 3, 4, 6} nach u*, zeilenweise, gleiche Kacheln | **deckt sich** in Reihenfolge und Gleichmaß. **Neu** ist die Spaltenwahl, 4 × 3 auf Querformat |
| Wochenzeilen Jahr | feste Sechs-Wochen-Slots | `fixed6` | **deckt sich** |
| Leere Slots | ohne geliehene Nachbardaten | ohne Datum. Konturen nur optional im `fixed6`-Demo | **deckt sich** |
| Maßsystem | absolute Token in pt: day 17, smallDay 12, weekday 12, title 32, period 20, minimum 10, margin 40, space 4–48 | relativ zu u, Grenzen je Medium | **neu**. Bei u = 12,4 (Inter) ergibt sich Tageszahl 17,0 pt ≈ `day 17`. Die Skalen sind also kompatibel kalibriert |
| Zellgeometrie Jahr | cellWidth = Facettenbreite / 7, keine Gaps; cellHeight aus 6 Zeilen | w_c = 2,4 u, h_c = 2,0 u, g = 0,1 u | **neu**: feste Ratio statt Restbreite |
| Mindestzelle | minW = max(2·smallDay, Markerkapazität), minH = 1,5·smallDay + 3·xs | Zellbedarf aus gemessener Zahlbreite + Polster | **neu**. Die Markerreserve fehlt in E1 (offener Punkt) |
| Zu kleines Format | **wird abgelehnt**: „No automatic shrink, wrapping or partial rendering“ | Stufen 1–4 automatisch, Stufe 5 meldet | **Widerspruch, muss entschieden werden.** Vorschlag: `fitting: .refuse` (Bestand) und `.compensate(maxStage:)` als explizite Politik. Content-and-Layout verlangt, nichts *stillschweigend* zu verkleinern. E1 meldet jede Stufe im Bericht |
| Titel passt nicht | abgelehnt | Größe → Abkürzung → Engpass | wie oben |
| Folio | Zahl `subtitle 14`, oben links, Inhalte `caption 11`, Zeilenhöhe 1,5 | Zahl oben links auf p, Regular, Linienzelle | **deckt sich** in der Anordnung, Größen relativ |
| KW | ISO-Label in Wochenprofilen („2020-W53“), keine KW-Spalte in TG06 | KW-Spalte mit Donnerstagsregel | **neu** |
| Schriften | Noto Serif (Display) / Noto Sans (Text) | getrennt austauschbar, gemessen an Inter/Montserrat/DM Sans | **deckt sich** im Prinzip (Display/Text getrennt). Noto war hier nicht als Datei verfügbar |
| Dekoration | Studien (Band, Seitenbild, Rahmen) als Kompositionen | Zonenmodell mit Ratio, Anteil, Masse, Ecken | **neu** als Regelwerk |

**Vor einer Integration zu entscheiden**

1. Fitting-Politik: Ablehnen (Bestand) oder Kompensieren (E1), und auf welcher Ebene das gewählt wird
2. Ob Zellmaße relativ (u) oder als absolute Token gelten. Ein Adapter `u = day / (1/capHeight)` hält A0-kompatible Werte
3. Ob TG06 die Spaltenzahl auf 3 begrenzt oder die Spaltenwahl aus §10.2 übernimmt
4. Ob die KW-Spalte für Monat und Jahr als Facette zugelassen wird
5. Markerreserve in Zellen vs. Zellbedarf aus Typografie
6. Gegen R0 zu prüfen: Blatt- und Bildproportionen (Quadrat, 2:1, flexibel, Hochformat), Zellverhältnis, Bezugsebenen der Maße und ob R0 ebenfalls eine Basiseinheit nutzt

---

## 14 Ergebnis der Prüffälle

`python3 tests.py` meldet **31 bestandene Prüfungen**:

- Dez 2026: 31 Tage, 5 Zeilen, KW 49–53
- Feb 2021: 28 Tage, 4 Zeilen
- Aug 2020: 31 Tage, 6 Zeilen
- 29.02.2024 genau eine Zelle, 2024 = 366 Tage
- Jan 2021: erste Zeile ISO 2020-W53. Sonntagsstart: Zeilen mit zwei ISO-Wochen erkannt
- 2026: 365 Tage chronologisch, Motiv n ↔ Kachel n
- Kein Überlauf von Tageszahl, Wochentag und Titel in Inter, Montserrat und DM Sans für de/pl bei 360, 300, 230, 200 pt sowie großzügig 800 pt
- Gruppenkonsistenz der Tageszahl
- Flexibles Format weicht ab (360 × 400)
- Jahreswechsel bei 375 pt; Monats-Engpass bei 164 pt mit Vorschlag

---

## 15 Ansichten und Reproduktion

| Datei | Inhalt |
|---|---|
| `A1_klassischer_monat.png` | kompakt/großzügig × 1:1, 2:1, 1:√2 |
| `A2_flexibler_modus.png` | Bereich, nur Breite, nur Höhe, Überschuss |
| `A3_engpass_stufen.png` | 360 → 164 pt, Stufen 0–5, Wechsel auf Liste |
| `B1_bildband_ratios.png` | 3:1 / 4:1 / 5:1 / 7:1 auf 420 pt |
| `B2_band_seite_marker.png` | Band dazwischen, Seitenbild 1:1 und 2:3, Markierung |
| `B3_rahmen_ecken.png` | eine Ecke, vier Ecken, malerischer Rand, Zonen |
| `B4_bildmasse.png` | dichte und luftige Platzhalter |
| `C_jahrestafeln_uebersicht.png` + `C1–C3` | 3 × 4 A3 mit Bändern, 4 × 3 gerahmt, 2 × 6 Seitenbilder |
| `C4_jahr_engpasswechsel_375.png` | Variantenwechsel Jahr |
| `C5_senkrechtes_jahr.png` | 1 × 12 Seitenbild, Markierung, Ausschnitt 2,5× |
| `D_typografie_vergleich.png` | Inter vs. Montserrat, de und pl |
| `E_titel_labels.png` | kurz/lang, links/zentriert, Abkürzung |
| `F_pruefaelle_zeilenmodi.png` | 6 Prüfmonate × 3 Zeilenmodi |
| `G_druckprobe_A3_dezember_2026.pdf/.png` | Druckprobe 300 dpi |
| `H_bezugsebenen.png` | durchgerechnete Beispiele mit Zonen |
| `metrics.json` | alle Messwerte je Ansicht |

```bash
cd prototyp
pip install pillow cairocffi fonttools   # Pillow mit raqm für OpenType-Features
python3 make_previews.py --out ../vorschau   # ~5 s
python3 tests.py
python3 measure_fonts.py                       # Tabelle §6.3
```

**Im Prototyp nicht umgesetzt** (nur als Regel spezifiziert): Reserve der Wochentagsleiste im Jahr bei gemischter Sichtbarkeit (8.3), neutrale Tonfläche bei fehlendem Bild, Auflösungswarnung (9.3), Fokuspunkt-Beschnitt (9.3), Jahreszahl als zweite Titelzeile. Die Monatsliste ist nur als Rückfallform skizziert.

Quellen: `stg/layout.py` (Token, Presets, Solver), `stg/build.py` (Szene), `stg/render.py` (Cairo + Pillow), `stg/fonts.py` (Rollen, Messung), `stg/caldata.py` (Projektion, ISO-Wochen, Lokalisierung). Schriftpfade in `stg/fonts.py` gelten für die Arbeitsumgebung (Linux, Google-Fonts-Pakete) und müssen auf macOS angepasst werden.
