<p align="center"><img src="assets/RawGo.png" width="112" alt="RawGo"></p>

# RawGo

[Русский](README.md) · [English](README.en.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · **Italiano** · [Српски](README.sr.md) · [简体中文](README.zh-Hans.md)

**RawGo è un visualizzatore di foto leggero e veloce per macOS.**

Sfoglia le foto in una griglia, per righe, in una pellicola orizzontale o una alla volta. Scegli gli scatti migliori e modificali con il plug-in Adobe Camera Raw senza installare Adobe Photoshop.

**[Scarica RawGo (DMG)](https://github.com/lesa80/RawGo/releases/latest/download/RawGo.dmg)** · [Note di rilascio](https://github.com/lesa80/RawGo/releases/latest)

**macOS 13+ · Apple silicon · Objective-C / Objective-C++ · AppKit**

![Galleria](docs/screenshots/gallery.jpg)

## Funzioni

- Scegli tra righe, pellicola orizzontale e griglia. Ogni vista ricorda il proprio livello di zoom.
- Raggruppa i file nella stessa cartella con nome uguale ed estensioni diverse. L’ordine dei formati rimane fisso quando cambi versione.
- Contrassegna i preferiti, filtra per dati EXIF e consulta l’istogramma RGB. Passa il puntatore sul pannello EXIF compatto per vedere i dettagli.
- Apri le foto direttamente in Camera Raw dal Finder o dalla finestra compatta. Scegli tra otto lingue e l’aspetto chiaro, scuro o di sistema.

![Foto singola](docs/screenshots/viewer.jpg)

### Riempimento automatico

Apri una foto e fai clic sulle frecce diagonali accanto allo zoom nella barra inferiore. Se le proporzioni della foto e dell’area di visualizzazione sono simili, RawGo riempie la vista senza deformare l’immagine, ritagliando al massimo l’8% da ciascuno dei due bordi opposti. Altrimenti la foto rimane visibile per intero. La funzione è disattivata per impostazione predefinita. RawGo ricorda la scelta tra una sessione e l’altra.

![Riempimento automatico](docs/screenshots/auto-fill.png)

[Guarda un’altra foto senza il pannello EXIF](docs/screenshots/river.jpg)

## Guida rapida

1. Compila l’app come descritto sotto oppure apri il DMG e trascina RawGo in Applicazioni.
2. Trascina una cartella nella galleria o fai clic su + nella barra laterale. Fai clic su una foto per visualizzarla.
3. Tieni premuta una miniatura o usa ⌘-clic per selezionare più foto. Premi ⌘Invio per aprirle in Camera Raw. Termina la sessione corrente prima di aprire una nuova selezione.

![Pellicola orizzontale](docs/screenshots/filmstrip.jpg)

Nel menu “Servizi” del Finder puoi scegliere RawGo o Camera Raw. Trascinando gli elementi sull’icona di RawGo, le cartelle si aprono nella galleria e le singole foto nell’editor.

| Azione | Abbreviazione |
| --- | --- |
| Apri cartella | ⇧⌘O |
| Apri in RawGo | ⌥⌘O |
| Apri in Camera Raw | ⌘O |
| Foto precedente / successiva | ← / → |
| Cambia versione | V |
| Mostra EXIF | I |
| Aggiungi o rimuovi dai preferiti | F |
| Impostazioni | ⌘, |

Le modifiche hanno effetto immediato. Fai clic fuori dal pannello per chiudere le impostazioni.

## Adobe Camera Raw

RawGo è un progetto indipendente. Il plug-in e l’SDK di Adobe sono distribuiti separatamente. Per modificare le foto, installa [Adobe Camera Raw](https://www.adobe.com/go/acr_installer_mac). RawGo verifica la firma del plug-in prima di caricarlo.

L’integrazione sperimentale è stata provata con Camera Raw 19.0 (2794) e il profilo API di Photoshop 26. Altre versioni possono comportarsi diversamente. L’editor usa lo stesso processo dell’app. Un arresto anomalo del plug-in può chiudere RawGo.

All’inizio compare un’anteprima rapida del RAW. Se disponibile, Camera Raw genera in background un JPEG con le modifiche salvate. In caso di errore rimane la prima anteprima. La resa HDR e la prova colore a monitor possono differire da quelle dell’editor.

## Compilazione

Installa gli strumenti da riga di comando di Xcode e Git. Dalla cartella principale del progetto esegui questi comandi.

```sh
./build.sh
open RawGo.app
```

La prima compilazione scarica la revisione prestabilita del [Photoshop C++ SDK](https://github.com/AdobeDocs/photoshop-cpp-sdk/tree/7e9aca4353a3d4615e9522f47521bf840fb4388c) in `work/`. Per usare una copia locale, imposta `SDK_DIR` sul percorso di `pluginsdk/photoshopapi`.

Installa [uv](https://docs.astral.sh/uv/) ed esegui `./package.sh` per creare e verificare il DMG in `dist/`. L’app ha una firma ad hoc e non è stata autenticata da Apple.

[Preparazione alla notarizzazione (in russo)](docs/NOTARIZATION.md)

## Test

Esegui i test in una sessione grafica di macOS. Il primo comando verifica versioni, lingue, Finder, coda delle anteprime e plug-in se installato. Per gli altri usa un tuo DNG con il lato lungo superiore a 1000 pixel. L’ultimo test richiede Camera Raw.

```sh
./tests/run.sh
./tests/run.sh /path/to/sample.dng
sh tests/compact.sh /path/to/sample.dng
sh tests/preview.sh /path/to/sample.dng
```

## Dati locali

Percorsi delle cartelle, preferiti e impostazioni rimangono sul Mac. Le anteprime JPEG sono in `~/Library/Caches/local.lesa.RawGo/ACR`. Oltre 1 GiB vengono rimossi i file più vecchi fino a circa 900 MiB. Puoi svuotare la cache nelle impostazioni. RawGo richiede le intestazioni HTTP ad Adobe per controllare la versione del plug-in.

RawGo cerca ogni giorno aggiornamenti su GitHub Releases. Nel menu RawGo puoi disattivare la ricerca automatica o avviarla manualmente. Il DMG viene scaricato solo su richiesta.

## Struttura del progetto

| File | Funzione |
| --- | --- |
| `RawGo.mm` | Avvio, Finder e modalità compatta |
| `Camera.mm` | Adattatore del plug-in |
| `Gallery.m`, `GalleryLayout.h`, `Inspector.h` | Galleria, disposizione ed EXIF |
| `EmbeddedPreview.h`, `RawPreview.h` | Anteprime e cache |
| `Localization/`, `Localization.h` | Traduzioni |
| `tests/`, `packaging/` | Test e creazione del DMG |

## Licenza

RawGo è distribuito con [licenza MIT](LICENSE).
