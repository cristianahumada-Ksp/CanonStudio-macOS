# Canon Studio para macOS

Proyecto independiente probado con una Canon PIXMA G3110 de la serie G3010. Permite imprimir por Wi-Fi o USB, previsualizar páginas, escanear desde el cristal y registrar manualmente los niveles de tinta. La sección de mantenimiento abre el panel web de Canon.

## Preparación en otro Mac

1. Instala las herramientas de línea de comandos de Apple con `xcode-select --install`. La aplicación usa SwiftUI, CUPS, ipptool y Python 3.
2. Conecta la impresora y el Mac a la misma red de confianza. Identifica el nombre de red con `dns-sd -L "Canon G3010 series" _ipp._tcp local.` y termina la consulta con Control + C.
3. Copia `printer.example` a `printer.local`. Escribe el nombre de red sin el punto final en la primera línea y el UUID anunciado por la impresora en la segunda. No incluyas contraseñas.
4. Para compilar desde esta carpeta ejecuta `./build.sh`. Se generan Canon Studio y Canon AirScan, firmadas localmente. Consulta la [guía para escanear desde otras aplicaciones](AirScan/README.md). Repite la compilación si cambia la configuración.
5. Para imprimir por Wi-Fi, la aplicación espera una cola IPP Everywhere llamada `Canon_G3110_WiFi` con dirección `ipp://NOMBRE-DE-RED:631/ipp/print`. Por USB espera `Canon_G3010_series` con Gutenprint 5.3.5. La compilación no crea estas colas.

Para imprimir desde otras aplicaciones con 16 tipos de papel, recomendamos **Gutenprint por IPP**. Consulta [la instalación y selección de la impresora predeterminada](Driver/README.md). La detección automática de otros modelos y el instalador general siguen pendientes.

## Privacidad y distribución

El archivo local y la aplicación compilada contienen datos de la impresora. Comparte únicamente el código seleccionado en Git. La copia de desarrollo guarda sus datos en `~/Library/Application Support/CanonStudioDev/`. El escáner usa CHMP por HTTP en la red local.

## Créditos

El módulo de escaneo adapta [Canon G3010 CHMP Scanner](https://github.com/wailun42/canon-g3010-chmp-scanner) de BEH WAI LUN bajo [licencia MIT](Scanner/LICENSE-CHMP.txt). El perfil de impresión se genera localmente a partir de Gutenprint y conserva su licencia. La licencia del código propio está pendiente de elección. Proyecto independiente sin afiliación con Canon.
