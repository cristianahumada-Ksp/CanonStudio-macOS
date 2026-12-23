# Canon G3110 Wi-Fi · Papeles

## Cómo elegir el papel

1. Pulsa ⌘P en una aplicación que use el cuadro de impresión de macOS. Si tiene una ventana propia, elige la opción de imprimir con el diálogo del sistema.
2. En Impresora selecciona **Canon G3110 Wi-Fi · Papeles**. La cola Wi-Fi predeterminada conserva su configuración original.
3. Elige el tamaño de la hoja en **Tamaño del papel**. Abre **Opciones** y pulsa el botón de información ⓘ junto a **Características**.
4. En **General**, selecciona **Tipo de papel**. Pulsa **OK**. Comprueba que el papel cargado corresponde a la selección antes de imprimir.

Si utilizas con frecuencia un papel, puedes guardar la combinación desde Preconfiguraciones en el cuadro de impresión. Los perfiles internos de Canon Studio son independientes.

## Qué se instaló

La cola local privada `Canon_Studio_G3110` envía la salida de Gutenprint 5.3.5 a la Canon por el servicio de impresión directa anunciado en Bonjour, en `socket://NOMBRE-DE-LA-CANON.local:9100`. La app no necesita estar abierta. El transporte directo no cifra el trabajo. Utilízalo en tu red local de confianza.

El archivo PPD personalizado deriva de la descripción instalada de la PIXMA G3010. Conserva los identificadores, comandos, filtro original y licencia de Gutenprint. Traduce las opciones de papel, elimina la declaración de catálogos de idioma ausentes y omite tres tamaños de sobre apaisados con dimensiones rechazadas por cupstestppd. Las etiquetas de tamaño heredadas generan avisos de nomenclatura. CUPS ha anunciado la futura retirada del soporte de controladores PPD.

## Mantenimiento

- `python3 generar.py` regenera y valida el PPD a partir de Gutenprint 5.3.5 instalado en este Mac.
- `python3 verificar.py /etc/cups/ppd/Canon_Studio_G3110.ppd` convierte el PDF de prueba con los 16 tipos, sin imprimir. El filtro puede compartir ajustes entre papeles. La prueba física queda pendiente.
- `./instalar.sh` vuelve a crear la cola solo si falta, sin cambiar el destino predeterminado. Usa el equipo indicado en `printer.local`.
- Para quitar únicamente esta cola, selecciona **Canon G3110 Wi-Fi · Papeles** en Configuración del Sistema → Impresoras y escáneres y elige Eliminar impresora. Verifica antes que no tenga trabajos pendientes.
