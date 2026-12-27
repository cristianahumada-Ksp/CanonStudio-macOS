# Escanear desde aplicaciones de macOS

Mantén Canon Studio y Canon AirScan en la misma carpeta. Abre la sección de escaneo de Canon Studio y pulsa **Activar para otras apps**. También puedes abrir Canon AirScan directamente. Permite el acceso a la red local para que se conecte por wifi a la Canon. Si el primer intento coincide con el aviso, vuelve a pulsar **Resumen** una vez concedido el permiso.

- En **Captura de Imagen**, busca **Compartido → Canon G3110 - Canon Studio**. Al mostrar los detalles puede iniciarse una vista previa automáticamente. Usa **Resumen** para actualizarla. Si el tamaño indica cero, arrastra un rectángulo sobre la hoja. Elige la resolución, el formato y la carpeta antes de pulsar **Escanear**.
- En **Vista Previa**, busca **Archivo → Importar desde Canon G3110 - Canon Studio**. La disponibilidad del menú depende de que el servicio esté activo.

El icono del escáner en la barra de menús indica el estado. Puedes cerrar Canon Studio. Al terminar, elige **Desactivar y salir** desde el icono. Vuelve a activarlo después de reiniciar el Mac.

## Alcance

El puente usa Bonjour local y recibe solicitudes eSCL en 127.0.0.1. Mientras esté activo, otras aplicaciones de este Mac pueden iniciar capturas sin confirmación adicional. Retira los originales al terminar. La conexión del Mac a la impresora usa CHMP por HTTP. Utiliza una red de confianza.

La captura se procesa en memoria y se entrega a la aplicación como JPEG. Esa aplicación controla el guardado y la conversión a otros formatos. Se admite un original en el cristal por solicitud. El resumen a 75 ppp se reduce desde 150 ppp. Las opciones de captura incluyen 150, 300 y 600 ppp. Se probó el resumen a 75 ppp en Captura de Imagen y un PDF en Carta a 300 ppp en Vista Previa. En esa prueba el ancho quedó dos píxeles por debajo del tamaño nominal.

## Pruebas sin impresora

Desde la raíz del proyecto, ejecuta `/usr/bin/python3 -B Scanner/test_airscan.py`. Para probar la detección con una imagen de ejemplo, ejecuta `/usr/bin/python3 -B Scanner/airscan.py --demo` y selecciona el dispositivo terminado en Demo. Cierra la demostración con Control + C.
