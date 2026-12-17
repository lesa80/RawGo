<p align="center"><img src="assets/RawGo.png" width="112" alt="RawGo"></p>

# RawGo

[Русский](README.md) · [English](README.en.md) · [Deutsch](README.de.md) · **Français** · [Español](README.es.md) · [Italiano](README.it.md) · [Српски](README.sr.md) · [简体中文](README.zh-Hans.md)

**RawGo est une visionneuse photo légère et rapide pour macOS.**

Parcourez vos photos en grille, en rangées, en pellicule horizontale ou une par une. Sélectionnez vos meilleurs clichés et retouchez-les dans le module externe Adobe Camera Raw sans installer Adobe Photoshop.

**[Télécharger RawGo (DMG)](https://github.com/lesa80/RawGo/releases/latest/download/RawGo.dmg)** · [Notes de version](https://github.com/lesa80/RawGo/releases/latest)

**macOS 13+ · Apple silicon · Objective-C / Objective-C++ · AppKit**

![Galerie](docs/screenshots/gallery.jpg)

## Fonctionnalités

- Choisissez les rangées, la pellicule horizontale ou la grille. Chaque vue conserve son niveau de zoom.
- Regroupez les fichiers d’un même dossier dont le nom ne diffère que par l’extension. L’ordre des formats reste fixe lorsque vous changez de version.
- Marquez vos favoris, filtrez les photos par données EXIF et consultez l’histogramme RVB. Survolez le panneau EXIF compact pour afficher les détails.
- Ouvrez vos photos dans Camera Raw depuis le Finder ou la fenêtre compacte. Huit langues sont disponibles. L’apparence peut être claire, sombre ou suivre le système.

![Vue individuelle](docs/screenshots/viewer.jpg)

### Remplissage automatique

Ouvrez une photo et cliquez sur les flèches diagonales à côté du zoom dans la barre du bas. Si les proportions de la photo et de la zone d’affichage sont proches, RawGo remplit la vue sans déformer l’image et recadre au maximum 8 % sur chacun des deux bords opposés. Sinon, la photo reste visible en entier. Cette option est désactivée par défaut. RawGo conserve votre choix entre les sessions.

![Remplissage automatique](docs/screenshots/auto-fill.png)

[Voir une autre photo sans le panneau EXIF](docs/screenshots/river.jpg)

## Prise en main

1. Compilez l’application en suivant les instructions ci-dessous ou ouvrez le DMG et glissez RawGo dans Applications.
2. Déposez un dossier dans la galerie ou cliquez sur + dans la barre latérale. Cliquez sur une photo pour l’afficher.
3. Maintenez le clic sur une vignette ou utilisez ⌘-clic pour sélectionner plusieurs photos. Appuyez sur ⌘Retour pour ouvrir la sélection dans Camera Raw. Terminez la session en cours avant d’en ouvrir une autre.

![Pellicule horizontale](docs/screenshots/filmstrip.jpg)

Le menu « Services » du Finder permet de choisir RawGo ou Camera Raw. Si vous déposez un dossier sur l’icône de RawGo, il s’ouvre dans la galerie. Les photos individuelles s’ouvrent dans l’éditeur.

| Action | Raccourci |
| --- | --- |
| Ouvrir un dossier | ⇧⌘O |
| Ouvrir dans RawGo | ⌥⌘O |
| Ouvrir dans Camera Raw | ⌘O |
| Photo précédente / suivante | ← / → |
| Changer de version | V |
| Afficher les EXIF | I |
| Ajouter aux favoris ou retirer | F |
| Réglages | ⌘, |

Les modifications s’appliquent immédiatement. Cliquez hors du panneau pour fermer les réglages.

## Adobe Camera Raw

RawGo est un projet indépendant. Le module et le SDK d’Adobe sont distribués séparément. Pour retoucher vos photos, installez [Adobe Camera Raw](https://www.adobe.com/go/acr_installer_mac). RawGo vérifie la signature du module avant de le charger.

L’intégration expérimentale a été testée avec Camera Raw 19.0 (2794) et le profil d’API de Photoshop 26. D’autres versions peuvent se comporter différemment. L’éditeur partage le processus de RawGo. Si le module plante, RawGo peut se fermer.

Un premier aperçu RAW apparaît rapidement. Si Camera Raw est disponible, il génère en arrière-plan un JPEG avec les retouches enregistrées. En cas d’échec, le premier aperçu reste visible. Le rendu HDR et l’épreuvage écran peuvent différer de ceux de l’éditeur.

## Compilation

Installez les outils en ligne de commande de Xcode et Git. Depuis la racine du projet, exécutez les commandes suivantes.

```sh
./build.sh
open RawGo.app
```

La première compilation télécharge la révision choisie du [Photoshop C++ SDK](https://github.com/AdobeDocs/photoshop-cpp-sdk/tree/7e9aca4353a3d4615e9522f47521bf840fb4388c) dans `work/`. Pour utiliser une copie locale, faites pointer `SDK_DIR` vers `pluginsdk/photoshopapi`.

Installez [uv](https://docs.astral.sh/uv/) et exécutez `./package.sh` pour créer et vérifier le DMG dans `dist/`. L’application porte une signature ad hoc et n’a pas été notariée par Apple.

[Préparation à la notarisation (en russe)](docs/NOTARIZATION.md)

## Tests

Exécutez les tests dans une session graphique macOS. La première commande vérifie les versions, les langues, le Finder, la file des aperçus et le module s’il est installé. Pour les suivantes, utilisez votre propre DNG de plus de 1000 pixels sur le côté long. Le dernier test nécessite Camera Raw.

```sh
./tests/run.sh
./tests/run.sh /path/to/sample.dng
sh tests/compact.sh /path/to/sample.dng
sh tests/preview.sh /path/to/sample.dng
```

## Données locales

Les chemins des dossiers, les favoris et les réglages restent sur le Mac. Les aperçus JPEG sont stockés dans `~/Library/Caches/local.lesa.RawGo/ACR`. Au-delà de 1 Gio, les fichiers les plus anciens sont supprimés pour revenir à environ 900 Mio. Vous pouvez vider le cache dans les réglages. RawGo demande les en-têtes HTTP à Adobe pour vérifier la version du module.

RawGo recherche chaque jour les mises à jour sur GitHub Releases. Le menu RawGo permet de désactiver la vérification automatique ou de la lancer manuellement. Le DMG est téléchargé uniquement à votre demande.

## Structure du projet

| Fichier | Rôle |
| --- | --- |
| `RawGo.mm` | Démarrage, Finder et mode compact |
| `Camera.mm` | Adaptateur du module |
| `Gallery.m`, `GalleryLayout.h`, `Inspector.h` | Galerie, disposition et EXIF |
| `EmbeddedPreview.h`, `RawPreview.h` | Aperçus et cache |
| `Localization/`, `Localization.h` | Traductions |
| `tests/`, `packaging/` | Tests et création du DMG |

## Licence

RawGo est distribué sous [licence MIT](LICENSE).
