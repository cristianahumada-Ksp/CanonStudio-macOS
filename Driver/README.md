# Canon G3110 Wi-Fi · Papeles IPP

Esta cola combina los 16 tipos de papel de Gutenprint 5.3.5 con la conexión IPP de la Canon. Funciona desde el cuadro de impresión de macOS con Canon Studio cerrado.

## Instalación

1. Instala Gutenprint 5.3.5 y conecta la impresora en **Resumen → Conectar** según la [guía del proyecto](../README.md).
2. Desde la raíz, ejecuta `zsh Driver/instalar.sh`. Para elegir esta cola como predeterminada del Mac y de tu usuario, ejecuta `zsh Driver/instalar.sh --predeterminada`. macOS puede solicitar permisos de administración.
3. En la aplicación donde quieras imprimir pulsa ⌘P y elige **Canon G3110 Wi-Fi · Papeles IPP**. Selecciona el tamaño y abre **Opciones → Características → General → Tipo de papel**. Guarda una preconfiguración si utilizas ese papel a menudo.

El instalador crea una cola local privada llamada `Canon_Studio_G3110_IPP` y reutiliza la versión inicial `Canon_Studio_G3110_IPP_Test` cuando ya existe. Usa `ipp://NOMBRE-DE-RED:631/ipp/print` en una red de confianza. La conexión no está cifrada. El instalador conserva las colas existentes de USB, IPP Everywhere y Gutenprint por el puerto 9100. Puedes volver a seleccionarlas en Impresoras y escáneres.

## Prueba realizada

En una PIXMA G3110, Gutenprint por el puerto 9100 hizo una pausa antes de terminar la última hoja. Al enviar la misma página de texto por IPP con el mismo filtro, la impresión fue continua. Se probó físicamente papel normal tamaño carta. Los tiempos de la cola y la salida física de la hoja pueden diferir.

## Verificación sin imprimir

Desde la raíz, ejecuta `python3 Driver/generar.py` y después `python3 Driver/verificar.py`. La segunda orden convierte una página de prueba para cada tipo de papel en memoria. Opcionalmente acepta la ruta a un PPD instalado. Varios papeles pueden compartir ajustes internos.

El PPD se genera a partir de la PIXMA G3010 de Gutenprint. Conserva su licencia y su filtro, traduce los tipos de papel y omite tres tamaños de sobre apaisados rechazados por cupstestppd. CUPS advierte que el soporte de controladores PPD se retirará en versiones futuras.
