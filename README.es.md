<p align="center"><img src="assets/RawGo.png" width="112" alt="RawGo"></p>

# RawGo

[Русский](README.md) · [English](README.en.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · **Español** · [Italiano](README.it.md) · [Српски](README.sr.md) · [简体中文](README.zh-Hans.md)

**RawGo es un visor de fotos ligero y rápido para macOS.**

Explora tus fotos en cuadrícula, en filas, en una tira horizontal o de una en una. Elige tus mejores tomas y edítalas con el complemento Adobe Camera Raw sin instalar Adobe Photoshop.

**[Descargar RawGo (DMG)](https://github.com/lesa80/RawGo/releases/latest/download/RawGo.dmg)** · [Notas de la versión](https://github.com/lesa80/RawGo/releases/latest)

**macOS 13+ · Apple silicon · Objective-C / Objective-C++ · AppKit**

![Galería](docs/screenshots/gallery.jpg)

## Funciones

- Elige entre filas, tira horizontal y cuadrícula. Cada vista recuerda su nivel de zoom.
- Agrupa los archivos de una carpeta que comparten nombre y tienen extensiones distintas. El orden de los formatos se mantiene al cambiar de versión.
- Marca favoritos, filtra por datos EXIF y consulta el histograma RGB. Pasa el puntero sobre el panel EXIF compacto para ver los detalles.
- Abre fotos directamente en Camera Raw desde el Finder o la ventana compacta. Elige entre ocho idiomas y el aspecto claro, oscuro o del sistema.

![Vista individual](docs/screenshots/viewer.jpg)

### Relleno automático

Abre una foto y pulsa las flechas diagonales junto al zoom en la barra inferior. Si las proporciones de la foto y del área de visualización son similares, RawGo llena la vista sin deformar la imagen y recorta como máximo un 8 % de cada uno de los dos bordes opuestos. Si no, se muestra la foto completa. La opción está desactivada de forma predeterminada. RawGo recuerda tu elección entre sesiones.

![Relleno automático](docs/screenshots/auto-fill.png)

[Ver otra foto sin el panel EXIF](docs/screenshots/river.jpg)

## Inicio rápido

1. Compila la aplicación como se indica más abajo o abre el DMG y arrastra RawGo a Aplicaciones.
2. Arrastra una carpeta a la galería o pulsa + en la barra lateral. Haz clic en una foto para verla.
3. Mantén pulsada una miniatura o usa ⌘-clic para seleccionar varias fotos. Pulsa ⌘Retorno para abrirlas en Camera Raw. Termina la sesión actual antes de abrir otra selección.

![Tira horizontal](docs/screenshots/filmstrip.jpg)

En «Servicios» del Finder puedes elegir RawGo o Camera Raw. Al arrastrar elementos al icono de RawGo, las carpetas se abren en la galería y las fotos individuales en el editor.

| Acción | Atajo |
| --- | --- |
| Abrir carpeta | ⇧⌘O |
| Abrir en RawGo | ⌥⌘O |
| Abrir en Camera Raw | ⌘O |
| Foto anterior / siguiente | ← / → |
| Cambiar de versión | V |
| Mostrar EXIF | I |
| Marcar o desmarcar favorito | F |
| Ajustes | ⌘, |

Los cambios se aplican de inmediato. Haz clic fuera del panel para cerrar los ajustes.

## Adobe Camera Raw

RawGo es un proyecto independiente. El complemento y el SDK de Adobe se distribuyen por separado. Para editar, instala [Adobe Camera Raw](https://www.adobe.com/go/acr_installer_mac). RawGo verifica la firma del complemento antes de cargarlo.

La integración experimental se probó con Camera Raw 19.0 (2794) y el perfil de API de Photoshop 26. Otras versiones pueden comportarse de forma distinta. El editor se ejecuta en el proceso de la aplicación. Un fallo del complemento puede cerrar RawGo.

Primero aparece una vista previa rápida del RAW. Si Camera Raw está disponible, genera en segundo plano un JPEG con los ajustes guardados. Si falla, se conserva la primera vista previa. El HDR y la prueba de color en pantalla pueden diferir del editor.

## Compilación

Instala las herramientas de línea de comandos de Xcode y Git. Ejecuta estos comandos desde la raíz del proyecto.

```sh
./build.sh
open RawGo.app
```

La primera compilación descarga la revisión fijada del [Photoshop C++ SDK](https://github.com/AdobeDocs/photoshop-cpp-sdk/tree/7e9aca4353a3d4615e9522f47521bf840fb4388c) en `work/`. Para usar una copia local, configura `SDK_DIR` con la ruta a `pluginsdk/photoshopapi`.

Instala [uv](https://docs.astral.sh/uv/) y ejecuta `./package.sh` para generar y verificar el DMG en `dist/`. La aplicación tiene una firma ad hoc y no está notarizada por Apple.

[Preparación para la notarización (en ruso)](docs/NOTARIZATION.md)

## Pruebas

Ejecuta las pruebas en una sesión gráfica de macOS. El primer comando comprueba versiones, idiomas, Finder, la cola de vistas previas y el complemento si está instalado. Para los demás, usa un DNG propio de más de 1000 píxeles en el lado largo. La última prueba requiere Camera Raw.

```sh
./tests/run.sh
./tests/run.sh /path/to/sample.dng
sh tests/compact.sh /path/to/sample.dng
sh tests/preview.sh /path/to/sample.dng
```

## Datos locales

Las rutas de las carpetas, los favoritos y los ajustes se guardan en el Mac. Las vistas previas JPEG se almacenan en `~/Library/Caches/local.lesa.RawGo/ACR`. Al superar 1 GiB, se eliminan los archivos más antiguos hasta quedar unos 900 MiB. Puedes vaciar la caché en Ajustes. RawGo solicita cabeceras HTTP a Adobe para comprobar la versión del complemento.

RawGo busca actualizaciones a diario en GitHub Releases. En el menú RawGo puedes desactivar la comprobación automática o buscar actualizaciones manualmente. El DMG solo se descarga cuando lo solicitas.

## Estructura del proyecto

| Archivo | Función |
| --- | --- |
| `RawGo.mm` | Inicio, Finder y modo compacto |
| `Camera.mm` | Adaptador del complemento |
| `Gallery.m`, `GalleryLayout.h`, `Inspector.h` | Galería, diseño y EXIF |
| `EmbeddedPreview.h`, `RawPreview.h` | Vistas previas y caché |
| `Localization/`, `Localization.h` | Traducciones |
| `tests/`, `packaging/` | Pruebas y creación del DMG |

## Licencia

RawGo se distribuye bajo la [licencia MIT](LICENSE).
