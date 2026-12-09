# `split_ct_articles.py`

Teilt digitale c’t-Heft-PDFs anhand des Inhaltsverzeichnisses in einzelne Artikel-PDFs für Paperless-ngx.

Viele Heft-PDFs sind Bild-PDFs ohne Bookmarks. Das Skript ermittelt die Artikelgrenzen deshalb über TOC-Quellen (PDF-Bookmarks, Heise-Shop, lokale OCR der Inhalt-Seiten) und schneidet daraus getrennte PDFs.

## Voraussetzungen

```text
python -m pip install -r requirements.txt
```

Abhängigkeit: `pypdf` (siehe `requirements.txt`).

Heft-PDFs gehören nicht ins Repository. Typische Ordner: `hefte/` (Eingabe), `artikel/` (Ausgabe) — beide sind per `.gitignore` ausgeschlossen.

## Ablauf

1. PDF laden und Seitenzahl lesen
2. Ausgabejahr/-nummer aus Dateiname oder Text erkennen (`ct2024-01`, `ct-2024-01`, …)
3. Inhaltsverzeichnis wählen (`--source`):
   - `auto`: zuerst Bookmarks (≥ 8 Einträge), sonst Heise-Shop, sonst lokale OCR
   - `bookmarks` / `heise` / `local`: erzwingt die jeweilige Quelle
4. Gedruckte Heftseiten auf PDF-Seiten abbilden (automatisch oder mit `--offset`)
5. Split-Plan als CSV schreiben
6. Mit `--apply` Artikel-PDFs erzeugen und Erscheinungsdatum in Metadaten/Dateizeiten setzen

Ohne `--apply` und ohne `--dry-run` gilt Dry-run (nur Plan). `--publication-date YYYY-MM-DD` ist optional: fehlt es, gilt pro PDF das Dateidatum der Quelldatei.

## Aufruf

Vom Repository-Wurzelverzeichnis:

```text
# Nur Plan (CSV); Datum aus Dateizeit der Heft-PDFs
python split_ct_articles.py --input ./hefte --output ./artikel --dry-run

# Artikel schneiden, Datum für alle PDFs dieses Aufrufs setzen
python split_ct_articles.py --input ./hefte --output ./artikel --apply \
  --publication-date 2026-10-01

# Einzelnes Heft
python split_ct_articles.py --input ./hefte/ct2026-21--gesamtes-Heft.pdf --output ./artikel --apply \
  --publication-date 2026-10-01
```

Ohne `--input` werden PDFs im aktuellen Verzeichnis gelesen, ohne `--output` nach `./artikel` geschrieben.

## PowerShell: Dateidatum und Split

`split_ct_from_dates.ps1` setzt zuerst `LastWriteTime` und `CreationTime` der Heft-PDFs aus `ct-zeitschriften-daten.csv` (Zuordnung über `ctYYYY-NN` im Dateinamen) und ruft danach `split_ct_articles.py` auf den Ordner auf — ohne `--publication-date`, sodass jedes Heft sein Dateidatum erbt.

Fehlt die CSV oder eine Zeile (`FEHLT`, kein Treffer), bleibt das Dateidatum unverändert.

Im Heftordner:

```powershell
cd D:\Pfad\zu\heften
& C:\Pfad\zu\ct-pdf-split\split_ct_from_dates.ps1
& C:\Pfad\zu\ct-pdf-split\split_ct_from_dates.ps1 -Apply
& C:\Pfad\zu\ct-pdf-split\split_ct_from_dates.ps1 --apply
```

| Parameter | Bedeutung |
| --- | --- |
| `-PdfDir` | Ordner mit Heft-PDFs (Standard: aktuelles Verzeichnis) |
| `-CsvPath` | CSV; Standard: neben dem `.ps1`, sonst im `-PdfDir` |
| `-SplitScript` | Pfad zu `split_ct_articles.py` |
| `-Output` | Artikelordner (Standard: `.\artikel` unter `-PdfDir`) |
| `-Apply` / `--apply` | Dateidaten schreiben und Artikel-PDFs erzeugen; ohne Flag nur Dry-run |
| `-Python` | Python-Interpreter (Standard: `python`) |
| `-IncludeProceed` | auch Dateien mit `to-proceed` im Namen |

## Optionen

| Option | Bedeutung |
| --- | --- |
| `--publication-date YYYY-MM-DD` | optional: Erscheinungsdatum für alle PDFs des Aufrufs; sonst Dateidatum der jeweiligen Quelldatei |
| `--input` | PDF-Datei oder Ordner (Standard: `.`) |
| `--output` | Zielordner (Standard: `./artikel`) |
| `--dry-run` | Nur Split-Plan (CSV), keine PDFs |
| `--apply` | Artikel-PDFs erzeugen |
| `--source auto\|heise\|local\|bookmarks` | TOC-Quelle |
| `--no-network` | Heise-Shop nicht abfragen |
| `--toc-pages 6-7` | Inhalt-Seiten erzwingen |
| `--offset N` | feste Differenz Heftseite − PDF-Seite |
| `--keep-unassigned` / `--no-keep-unassigned` | Restseiten ohne TOC-Treffer extra speichern (Standard: an) |
| `--include-proceed` | auch Dateien mit `to-proceed` im Namen verarbeiten |

Dateien mit `to-proceed` im Namen werden standardmäßig übersprungen.

## Ausgabe

Pro Heft:

- `artikel/ct-YYYY-NN_split-plan.csv` — Titel, Rubrik, Heftseite, PDF-Bereich, Dateiname
- `artikel/ct-YYYY-NN/ct-YYYY-NN - 016 - Titel.pdf`

Die führende Heftseite im Dateinamen sortiert die Artikel in Paperless grob in Heftreihenfolge.

## Grenzen

- Anzeigen ohne TOC-Eintrag hängen oft am vorherigen oder nächsten Artikel.
- Kurzmeldungen auf derselben Heftseite werden zu einem PDF zusammengefasst.
- Lokale OCR der Inhalt-Seiten ist oft verrauscht; der Heise-Shop ist zuverlässiger.
- Am Heftende kann die gedruckte Seitenzahl von der PDF-Seite abweichen. Plan in der CSV prüfen, bei Bedarf `--offset` setzen.
