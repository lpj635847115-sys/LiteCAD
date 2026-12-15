# LiteCAD — Schlanke Open-Source-CAD-Produktivitäts-Toolbox

![License](https://img.shields.io/badge/License-MIT-green.svg)
![Language](https://img.shields.io/badge/Language-AutoLISP%20%2F%20DCL-blue.svg)
![Platform](https://img.shields.io/badge/CAD-AutoCAD%20%7C%20ZWCAD%20%7C%20GstarCAD-orange.svg)
![ZeroBinary](https://img.shields.io/badge/Security-100%25%20Plaintext%20Source-brightgreen.svg)

**[简体中文](../README.md) | [English](../README_EN.md) | [日本語](./README_JA.md) | [한국어](./README_KO.md) | [Español](./README_ES.md) | Deutsch | [Русский](./README_RU.md)**

**LiteCAD** ist eine schlanke, 100 % quelloffene AutoLISP/DCL-Produktivitäts-Toolbox im Klartext für **AutoCAD**, **ZWCAD** und **GstarCAD** — entwickelt für maximale Klarheit ohne Installation, ohne kompilierte Binärdateien und ohne Konflikte mit Standard-Tastenkürzeln.

---

## Warum LiteCAD?

Große CAD-Komplettpakete stoßen im täglichen interdisziplinären Einsatz häufig auf drei Hürden:
1. **Überladene Befehlsstruktur**: Hunderte Dateien und über 300 Spezialbefehle erfordern hohen Lernaufwand und überschreiben oft native CAD-Kürzel.
2. **Geschlossene Binärdateien**: Kernfunktionen sind in `.vlx`-, `.dll`- oder `.exe`-Dateien verborgen — nicht prüfbar, nicht anpassbar und anfällig für Fehlalarme von Virenscannern.
3. **Aufwändige Migration**: Versionsabhängige Installer erschweren den Wechsel zwischen Arbeitsplätzen oder alternativen DWG-Plattformen.

**Der Ansatz von LiteCAD:**
- **Pareto-Fokus (35 praxiserprobte Kernbefehle)**: Bündelt die häufigsten Zeitfresser aus Architektur, Tiefbau, TGA, Tragwerksplanung, Vermessung und Maschinenbau in **6 Kernmodulen + 2 UX-Werkzeugen**.
- **Visuelles Bedienfeld (`LC`)**: Kein Auswendiglernen nötig — **`LC`** öffnet ein übersichtliches zweispaltiges DCL-Dialogfeld für den direkten Start per Klick.
- **100 % lesbarer Klartext**: Nur `.lsp`- und `.dcl`-Dateien. Keine `.exe`-, `.dll`- oder `.vlx`-Binaries — null Fehlalarme und jederzeit erweiterbar.
- **UNDO-sicherer & OSNAP-geschützter Kern**: Jeder Befehl nutzt eine geschützte `UNDO`-Gruppe mit lokalem `*error*`-Handler. Bei Abbruch per `ESC` werden `OSMODE` und Systemvariablen zuverlässig wiederhergestellt; ein einziges `Ctrl+Z` macht jede Aktion rückgängig.

> **Hinweis zur Oberfläche**: Alle Befehlsnamen (`LC`, `LCZ`, `LCSTAT` usw.) sind sprachunabhängig und funktionieren in jeder Sprachversion von AutoCAD, ZWCAD und GstarCAD. Befehlszeilen-Eingabeaufforderungen und DCL-Beschriftungen erscheinen derzeit auf vereinfachtem Chinesisch; die vollständige deutsche Befehlsreferenz finden Sie unten.

---

## Schnellstart in 30 Sekunden

### Option 1: Drag-and-Drop (Empfohlen)
1. Repository herunterladen oder in einen lokalen Ordner klonen (z. B. `D:\LiteCAD`).
2. **AutoCAD (2008–2026)**, **ZWCAD** oder **GstarCAD** öffnen.
3. **`LiteCAD.lsp`** direkt in das Zeichnungsfenster ziehen (beim allerersten Laden außerhalb der Suchpfade genügt eine einmalige Pfadauswahl, die dauerhaft gespeichert wird).
4. **`LC`** eingeben und mit `Enter` bestätigen, um das Bedienfeld zu öffnen.
5. **Sofortige Testzeichnung**: In einer leeren Zeichnung **`LCDEMO`** ausführen — erzeugt in 1 Sekunde eine 6-Zonen-Demozeichnung zum sofortigen Ausprobieren aller Kernfunktionen.

### Option 2: Automatisch beim CAD-Start laden
1. `APPLOAD` in CAD ausführen.
2. Unter **Startgruppe (Startup Suite)** → **Inhalt...** → **Hinzufügen...** `LiteCAD.lsp` eintragen.

### Option 3: Portables Einzeldatei-Paket erstellen (Optional)
Um alle Module samt DCL-Oberfläche in eine einzige `.lsp`-Datei zu bündeln (optional inkl. ANSI/GBK-Variante für ältere AutoCAD-Versionen 2008–2020), in PowerShell ausführen:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\build_bundle.ps1 -IncludeGbk
```

Fertige Einzeldatei-Pakete stehen auch unter [GitHub Releases](https://github.com/lpj635847115-sys/LiteCAD/releases) bereit.

---

## Vollständige Befehlsreferenz (35 Befehle)

> Tipp: **`LC`** öffnet das Bedienfeld; **`LCHELP`** gibt die Übersicht direkt in der Befehlszeile aus.

### 1. Layersteuerung & Zeichnungsbereinigung (`src/layer_clean.lsp`)
| Befehl | Funktion | Nutzen |
| :--- | :--- | :--- |
| **`LCZ`** | Auf `Z=0` abflachen | Setzt Z-Koordinaten und Erhebungen ausgewählter oder aller Objekte auf `Z=0` und behebt Fehler bei `FILLET`, `TRIM` und Messungen |
| **`LCPURGE`** | Tiefenbereinigung | Entfernt Linien mit Länge 0, leere Texte, ungenutzte Definitionen sowie `RegApps`, die mehrsekündige Verzögerungen beim Kopieren verursachen |
| **`LCLOFF`** | Layer per Klick ausblenden | Objekte fortlaufend anklicken, um deren Layer sofort auszuschalten (aktiver Layer wird geschützt) |
| **`LCLISO`** | Ausgewählte Layer isolieren | Zeigt nur die Layer der ausgewählten Objekte und blendet alle übrigen aus |
| **`LCLON`** | Alle Layer einschalten/tauen | Schaltet sämtliche Layer ein und taut sie in einem Schritt |
| **`LCLMRG`** | Layer per Klick zusammenführen | Quell- und Ziellayer per Objektklick wählen, alle Objekte verschieben und leeren Quelllayer bereinigen |
| **`LCLCUR`** | Layer per Klick aktivieren | Objekt anklicken, um dessen Layer sofort zum aktuellen Layer zu machen (taut auf und schaltet ein, fortlaufend möglich) |

### 2. Textbearbeitung, Nummerierung & Rechnen (`src/text_num.lsp`)
| Befehl | Funktion | Nutzen |
| :--- | :--- | :--- |
| **`LCNUM`** | Intelligente Nummerierung | Erkennt Präfix/Suffix und erhält führende Nullen (z. B. `J-01 → J-02 → ... → J-10`); ersetzt vorhandene Texte oder setzt neue |
| **`LCSUM`** | Zahlen in Texten summieren | Extrahiert Zahlenwerte aus gemischten Texten (z. B. `S=128.5m2`), berechnet Anzahl/Summe/Schnitt/Min/Max und schreibt das Ergebnis optional in die Zeichnung |
| **`LCCALC`** | Stapel-Arithmetik für Texte | Wendet `+ / - / * / /` auf Höhenkoten oder Zahlenwerte an (z. B. `EL +3.600m` um `+0.300` verschieben) bei Erhalt von Format, Dezimalstellen und `+`-Zeichen |
| **`LCALIGN`** | Textausrichtung & Zeilenabstand | Richtet `TEXT`/`MTEXT` links, mittig oder rechts über die exakte Bounding-Box aus oder verteilt sie vertikal in gleichmäßigem Abstand |
| **`LCAFFIX`** | Präfix & Suffix hinzufügen | Ergänzt ausgewählte `TEXT`- und `MTEXT`-Objekte gesammelt um Präfix und/oder Suffix |
| **`LCTCOPY`** | Textinhalts-Pinsel | Überträgt den reinen Textinhalt einer Quelle (inkl. Attribute) auf beliebig viele Zieltexte unter Beibehaltung von Position, Höhe, Drehwinkel und Layer |
| **`LCTJOIN`** | Textfragmente verbinden | Fügt zerstückelte Texte (häufig nach PDF-zu-DWG-Import) in natürlicher Leserichtung (oben→unten, links→rechts) zusammen |
| **`LCFIND`** | Bereichs-Suchen & Ersetzen | Schnelles Ein-Durchgang-Ersetzen in ausgewählten (oder allen) Texten und Blockattributen ohne Endlosschleifenrisiko |
| **`LCTHT`** | Texthöhe vereinheitlichen | `TEXT`/`MTEXT` wählen und auf eine einheitliche Höhe setzen (Vorgabe: Höhe des ersten Objekts) |

### 3. Mengenermittlung & bidirektionaler Excel/CSV-Austausch (`src/stat_table.lsp`)
| Befehl | Funktion | Nutzen |
| :--- | :--- | :--- |
| **`LCSTAT`** | Umfassende Mengenermittlung | Gruppiert nach Layer und Typ/Blockname für Stückzahlen, echte Kurvenlängen (inkl. Bögen/Splines) und Flächen; Ausgabe als CAD-Tabelle und/oder `.csv` |
| **`LCT2CSV`** | Linien-Text-Tabelle nach Excel | Rekonstruiert aus Linien und Einzeltexten gezeichnete CAD-Tabellen per adaptivem Zeilen-/Spalten-Clustering als `.csv` |
| **`LCCSV2T`** | CSV als native CAD-Tabelle | Liest lokale `.csv`-Dateien ein und zeichnet eine bearbeitbare Vektor-Tabelle mit automatischer Spaltenbreite (ersetzt unscharfe OLE-Objekte) |
| **`LCCRD`** | Koordinatenexport | Extrahiert Polylinien-Scheitelpunkte oder Punkte, beschriftet `P1, P2...` und exportiert im CAD-`(X,Y)`- oder Vermessungsformat `(N=Y,E=X)` |
| **`LCIMPCRD`** | CSV-Koordinaten einlesen & plotten | Liest `.csv`/`.txt`-Koordinatenlisten, setzt Punkte & Beschriftungen, verbindet offene/geschlossene Polylinien und zoomt automatisch auf den Bereich |

### 4. Zeichen- & Bemaßungshilfen (`src/draw_dim.lsp`)
| Befehl | Funktion | Nutzen |
| :--- | :--- | :--- |
| **`LCAREA`** | Fläche & Umfang beschriften | Schreibt Fläche (`S`) und Umfang (`L`) zentriert in geschlossene Konturen mit `mm → m²/m`-Umrechnung oder `1:1`-Skala |
| **`LCCEN`** | Automatische Mittellinien | Lädt den Linientyp `CENTER` und erzeugt rote Kreuz-Mittellinien mit proportionalem Überstand für Kreise, Bögen, Ellipsen und Rechtecke |
| **`LCDIMALIGN`** | Bemaßungen ausrichten | Richtet unregelmäßige lineare und ausgerichtete Bemaßungen per Normalenprojektion auf eine gemeinsame Bezugslinie aus |
| **`LCBOX`** | Minimales Begrenzungsrechteck | Zeichnet ein umschließendes Rechteck um beliebige Objektgruppen mit wählbarem Außenabstand und meldet Gesamtbreite × Gesamthöhe |

### 5. Planverzeichnis, Stapel-Aufteilung & Attribute (`src/sheet_catalog.lsp`)
| Befehl | Funktion | Nutzen |
| :--- | :--- | :--- |
| **`LCCAT`** | Automatisches Planverzeichnis | Sortiert Planköpfe im Modellbereich (oben→unten, links→rechts), liest Plannummer/Titel/Maßstab aus Attributen oder Schriftfeld und erzeugt Tabelle + `.csv` |
| **`LCSPLIT`** | Mehrere Pläne in DWGs aufteilen | Exportiert jeden Planrahmen als eigene `<Nr>_<Plannr>_<Titel>.dwg`-Datei via `-WBLOCK` + `OOPS`, ohne die Originalzeichnung zu verändern |
| **`LCBATCHATTR`** | Blockattribute gesammelt ändern | Aktualisiert ein übereinstimmendes Attribut-Tag (z. B. `DATE`, `REV`, `PROJECT`) über dutzende Planköpfe hinweg |

### 6. Blockwartung & Topologie-Reparatur (`src/block_topo.lsp`)
| Befehl | Funktion | Nutzen |
| :--- | :--- | :--- |
| **`LCBLKBASE`** | Block-Basispunkt am Ort ändern | Verschiebt den Basispunkt eines Blocks und kompensiert alle Referenzen über alle Layouts (inkl. Drehung, Skalierung, Spiegelung und Attribute) mit **null Versatz** |
| **`LCBLKREP`** | Blöcke am Ort ersetzen | Ersetzt gewählte Altblöcke durch einen Zielblock unter Beibehaltung von Position, Skalierung, Drehung, Layer und gleichnamigen Attributen |
| **`LCJ`** | Ein-Klick-Polylinienverbindung | Verbindet angrenzende Linien, Bögen und Polylinien mit wählbarer Toleranz (`PEDITACCEPT=1`) ohne umständliche `PEDIT`-Dialoge |
| **`LCOVER`** | Doppelte Linien & Texte löschen | Reiner AutoLISP-`O(N log N)`-Algorithmus (ohne Express Tools) entfernt überlappende Linien (beide Richtungen), Bögen, Kreise und doppelte Texte |
| **`LCGAP`** | Konturlücken-Prüfer | Findet offene Endpunkte, die `HATCH`-Schraffuren verhindern, und markiert sie rot auf dem Layer `LC_GAP_MARK` (inkl. Ein-Klick-Bereinigung) |

### Einstieg & Kurzbefehle (`src/ux_tools.lsp`)
| Befehl | Funktion | Nutzen |
| :--- | :--- | :--- |
| **`LCDEMO`** | Testzeichnung erzeugen | Erstellt in 1 Sekunde eine 6-Zonen-Beispielzeichnung zum sofortigen Testen aller Funktionen |
| **`LCALIAS`** | 2-Buchstaben-Kurzbefehle | Aktiviert oder deaktiviert 12 konfliktfreie 2-Zeichen-Aliase (`ZZ`, `QH`, `BG`, `CF` usw.) mit gespeicherter Einstellung |

---

## Entwicklung, Prüfung & Lizenz

Vor einem Pull Request bitte die statische Prüfroutine ausführen (Details siehe [CONTRIBUTING.md](../CONTRIBUTING.md)):

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\verify_lisp.ps1
```

Veröffentlicht unter der [MIT-Lizenz](../LICENSE).
