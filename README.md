# Canon Studio para macOS

**Imprime y escanea por Wi-Fi con la Canon PIXMA G3110.** Ajusta el documento antes de imprimir, convierte varias hojas en un PDF y registra los niveles de tinta que ves en los depósitos.

[Descargar para Apple Silicon](https://github.com/cristianahumada-Ksp/CanonStudio-macOS/releases/latest) · [English guide](README.en.md) · [Papeles](Driver/README.md) · [Escanear desde otras apps](AirScan/README.md)

![Resumen de Canon Studio con cuatro niveles de tinta de ejemplo y estado de la impresora](docs/images/overview.png)

## Primeros pasos

La descarga está compilada para **Mac con Apple Silicon y macOS 14 o posterior**. Las pruebas se hicieron en macOS 27.3 con una PIXMA G3110 de la serie G3010. La interfaz está en español. Otros modelos y versiones de macOS quedan por verificar.

1. En **Releases**, descarga `CanonStudio-0.6.0-arm64.zip`, descomprímelo y mueve la carpeta completa a Aplicaciones. Conserva **Canon Studio** y **Canon AirScan** juntas.
2. Abre **Canon Studio** y permite el acceso a la red local. La versión tiene firma local y carece de notarización de Apple. Si macOS bloquea la apertura, puedes [compilar desde el código fuente](#compilar-desde-el-código-fuente).
3. En **Resumen → Conectar**, escribe el nombre Bonjour o la IPv4 de la Canon. Puedes consultar la dirección en la lista de dispositivos del router. Para buscar el nombre en Terminal, ejecuta `dns-sd -L "Canon G3010 series" _ipp._tcp local.` y copia el nombre que termina en `.local`, sin el puerto. Pulsa Control + C para terminar.
4. Si quieres imprimir desde Canon Studio, marca **Crear la cola de impresión Wi-Fi si falta**. Pulsa **Verificar y guardar**. El asistente comprueba el modelo y guarda su identificador en este Mac. Si solo vas a escanear, puedes dejar la casilla desmarcada.
5. Para escanear necesitas Python 3 en `/usr/bin/python3`. Si falta, instala las herramientas de línea de comandos de Apple con `xcode-select --install`. Cierra y vuelve a abrir la app después de instalarlas.

## Elegir cómo imprimir

| Desde dónde | Qué ofrece |
| --- | --- |
| Canon Studio por Wi-Fi | Cola IPP Everywhere `Canon_G3110_WiFi`. Papel normal, fotográfico y sobres. Vista previa con orientación, márgenes y escala. |
| Otras aplicaciones con ⌘P | [Gutenprint 5.3.5 por IPP](Driver/README.md) añade 16 opciones de papel al diálogo de macOS. Se instala por separado. |
| Canon Studio por USB | Requiere la cola `Canon_G3010_series` con Gutenprint 5.3.5 ya instalada. |

En la G3110 de prueba, la última hoja de texto se imprimió de forma continua con Gutenprint por IPP. El mismo documento hacía una pausa con el puerto 9100. La prueba física se hizo en papel normal tamaño carta.

![Selección de conexión, papel, tamaño, calidad y color en Imprimir](docs/images/print.png)

## Digitalizar un documento

Coloca el original boca abajo. En **Escanear** elige A4 o Carta, resolución y color. Para un PDF de varias páginas, escanea cada hoja antes de guardar. También puedes exportar una imagen JPEG o PNG.

Para usar **Vista Previa** o **Captura de Imagen**, pulsa **Activar para otras apps** y permite el acceso a la red local de Canon AirScan. Selecciona **Canon G3110 - Canon Studio** en la otra aplicación. Cuando termines, usa el icono del escáner en la barra de menús y elige **Desactivar y salir**.

![Panel de escaneo con selección de tamaño, resolución y salida](docs/images/scan.png)

Las capturas muestran la interfaz con datos de ejemplo. Los niveles de tinta se introducen manualmente. **Mantenimiento** abre el panel web de la impresora.

## Si algo falla

- **Sin conexión.** Comprueba que ambos equipos estén en la misma red de confianza y que macOS permita la red local. Si la impresora acaba de despertar, vuelve a intentar la conexión.
- **La cola usa otra dirección.** El asistente conserva las colas existentes. Comprueba su dirección en Impresoras y escáneres. Puedes usar el escáner sin crear una cola.
- **AirScan no aparece.** Comprueba que las dos apps estén juntas y que el icono del escáner esté en la barra de menús. [Guía de AirScan](AirScan/README.md).

## Compilar desde el código fuente

Instala las herramientas de línea de comandos de Apple. En Terminal, desde la carpeta del proyecto, ejecuta `zsh build.sh`. Abre **Canon Studio.app** y sigue el asistente. La compilación usa Swift y genera ambas apps para la arquitectura del Mac. No instala colas ni incluye la configuración de tu impresora.

## Privacidad y licencia

La configuración y los registros se guardan en `~/Library/Application Support/CanonStudioDev/`. No publiques esa carpeta. Usa una red de confianza. La comunicación con la impresora utiliza IPP y HTTP sin cifrado. Mientras AirScan está activo, otras aplicaciones locales pueden iniciar capturas.

Proyecto independiente sin afiliación con Canon. Código propio bajo [licencia MIT](LICENSE). El escáner adapta [Canon G3010 CHMP Scanner](https://github.com/wailun42/canon-g3010-chmp-scanner) de BEH WAI LUN y conserva su [licencia MIT](Scanner/LICENSE-CHMP.txt). Gutenprint se instala por separado y conserva su propia licencia.
