<p align="center"><img src="assets/RawGo.png" width="112" alt="RawGo"></p>

# RawGo

[Русский](README.md) · [English](README.en.md) · **Deutsch** · [Français](README.fr.md) · [Español](README.es.md) · [Italiano](README.it.md) · [Српски](README.sr.md) · [简体中文](README.zh-Hans.md)

**RawGo ist ein schneller, schlanker Fotobetrachter für macOS.**

Betrachte deine Fotos im Raster, in Reihen, als horizontalen Filmstreifen oder einzeln. Wähle die besten Aufnahmen aus und bearbeite sie im Plug-in Adobe Camera Raw, ohne Adobe Photoshop zu installieren.

**[RawGo herunterladen (DMG)](https://github.com/lesa80/RawGo/releases/latest/download/RawGo.dmg)** · [Versionshinweise](https://github.com/lesa80/RawGo/releases/latest)

**macOS 13+ · Apple silicon · Objective-C / Objective-C++ · AppKit**

![Galerie](docs/screenshots/gallery.jpg)

## Funktionen

- Wähle zwischen Reihen, horizontalem Filmstreifen und Raster. Jede Ansicht merkt sich ihre Zoomstufe.
- Gruppiere Dateien mit gleichem Basisnamen im selben Ordner. Beim Wechsel bleibt die Reihenfolge der Formate erhalten.
- Markiere Favoriten, filtere nach EXIF und prüfe das RGB-Histogramm. Bewege den Zeiger über die kompakte EXIF-Anzeige, um Details zu sehen.
- Öffne Dateien über den Finder oder das Kompaktfenster direkt in Camera Raw. Zur Auswahl stehen acht Sprachen und ein helles, dunkles oder systemabhängiges Erscheinungsbild.

![Einzelbild](docs/screenshots/viewer.jpg)

### Ansicht automatisch ausfüllen

Öffne ein Foto und klicke in der unteren Leiste neben der Zoomsteuerung auf die diagonalen Pfeile. Bei ähnlichen Seitenverhältnissen füllt das Foto die Ansicht ohne Verzerrung aus. Dabei werden an zwei gegenüberliegenden Rändern jeweils höchstens 8 % abgeschnitten. Andernfalls bleibt das ganze Bild sichtbar. Die Funktion ist standardmäßig ausgeschaltet. RawGo merkt sich deine Wahl für den nächsten Start.

![Ansicht automatisch ausfüllen](docs/screenshots/auto-fill.png)

[Weiteres Foto ohne EXIF-Anzeige ansehen](docs/screenshots/river.jpg)

## Schnellstart

1. Erstelle die App wie unten beschrieben oder öffne das DMG und ziehe RawGo in den Ordner „Programme“.
2. Ziehe einen Ordner in die Galerie oder klicke in der Seitenleiste auf +. Ein Klick öffnet das Bild.
3. Halte eine Miniatur gedrückt oder nutze ⌘-Klick für die Mehrfachauswahl. Mit ⌘Return öffnest du die Auswahl in Camera Raw. Beende die aktuelle Sitzung vor der nächsten Auswahl.

![Horizontaler Filmstreifen](docs/screenshots/filmstrip.jpg)

Im Finder kannst du unter „Dienste“ RawGo oder Camera Raw wählen. Auf das App-Symbol gezogene Ordner öffnen die Galerie, einzelne Bilder den Editor.

| Aktion | Tastenkürzel |
| --- | --- |
| Ordner öffnen | ⇧⌘O |
| In RawGo öffnen | ⌥⌘O |
| In Camera Raw öffnen | ⌘O |
| Vorheriges / nächstes Bild | ← / → |
| Dateiversion wechseln | V |
| EXIF anzeigen | I |
| Favoritenstatus ändern | F |
| Einstellungen | ⌘, |

Änderungen gelten sofort. Ein Klick außerhalb der Einstellungen schließt das Fenster.

## Adobe Camera Raw

RawGo ist ein unabhängiges Projekt. Plug-in und Adobe SDK sind separat erhältlich. Installiere [Adobe Camera Raw](https://www.adobe.com/go/acr_installer_mac) zum Bearbeiten. RawGo prüft vor dem Laden die Signatur des Plug-ins.

Die experimentelle Integration wurde mit Camera Raw 19.0 (2794) und dem API-Profil von Photoshop 26 getestet. Andere Versionen können sich anders verhalten. Der Editor läuft im Prozess der App. Ein Absturz des Plug-ins kann RawGo beenden.

Zuerst erscheint eine schnelle RAW-Vorschau. Wenn verfügbar, erzeugt Camera Raw im Hintergrund ein JPEG mit den gespeicherten Änderungen. Bei einem Fehler bleibt die erste Vorschau sichtbar. HDR und Softproof können vom Editor abweichen.

## App erstellen

Installiere die Xcode Command Line Tools und Git. Führe im Projektordner folgende Befehle aus.

```sh
./build.sh
open RawGo.app
```

Beim ersten Build wird die festgelegte Version des [Photoshop C++ SDK](https://github.com/AdobeDocs/photoshop-cpp-sdk/tree/7e9aca4353a3d4615e9522f47521bf840fb4388c) nach `work/` geladen. Für eine lokale Kopie setze `SDK_DIR` auf den Pfad zu `pluginsdk/photoshopapi`.

Installiere [uv](https://docs.astral.sh/uv/) und führe `./package.sh` aus, um das DMG in `dist/` zu erstellen und zu prüfen. Die App ist ad hoc signiert und wurde von Apple nicht notarisiert.

[Checkliste zur Notarisierung (Russisch)](docs/NOTARIZATION.md)

## Tests

Starte die Tests in einer grafischen macOS-Sitzung. Der erste Befehl prüft Versionen, Sprachen, Finder, die Vorschauwarteschlange und das installierte Plug-in, falls vorhanden. Die weiteren Tests benötigen eine eigene DNG-Datei mit über 1000 Pixeln an der langen Seite. Der letzte Test erfordert Camera Raw.

```sh
./tests/run.sh
./tests/run.sh /path/to/sample.dng
sh tests/compact.sh /path/to/sample.dng
sh tests/preview.sh /path/to/sample.dng
```

## Lokale Daten

Ordnerpfade, Favoriten und Einstellungen bleiben auf dem Mac. JPEG-Vorschauen liegen in `~/Library/Caches/local.lesa.RawGo/ACR`. Ab 1 GiB werden ältere Dateien entfernt, bis etwa 900 MiB übrig sind. In den Einstellungen kannst du den Cache leeren. Zur Versionsprüfung fragt RawGo HTTP-Header bei Adobe ab.

RawGo sucht täglich auf GitHub Releases nach Updates. Im RawGo-Menü kannst du die automatische Suche deaktivieren oder manuell nach Updates suchen. Das DMG wird nur auf Wunsch geladen.

## Projektstruktur

| Datei | Aufgabe |
| --- | --- |
| `RawGo.mm` | Start, Finder und Kompaktmodus |
| `Camera.mm` | Plug-in-Adapter |
| `Gallery.m`, `GalleryLayout.h`, `Inspector.h` | Galerie, Layout und EXIF |
| `EmbeddedPreview.h`, `RawPreview.h` | Vorschauen und Cache |
| `Localization/`, `Localization.h` | Übersetzungen |
| `tests/`, `packaging/` | Tests und DMG-Erstellung |

## Lizenz

RawGo wird unter der [MIT-Lizenz](LICENSE) veröffentlicht.
