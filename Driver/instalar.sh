#!/bin/zsh
set -eu
cd "${0:A:h}"
config="$HOME/Library/Application Support/CanonStudioDev/printer.local"
[[ -r "$config" ]] || config=../printer.local
if [[ ! -r "$config" ]]; then
  echo "Abre Canon Studio y usa Resumen → Conectar antes de instalar." >&2
  exit 1
fi
read -r printer_host < "$config"
[[ -n "$printer_host" && "$printer_host" != *[^A-Za-z0-9.-]* && "$printer_host" != canon.example.local ]] || exit 1
case "${1:-}" in
  "") ;;
  --predeterminada) ;;
  *) echo "Uso: zsh Driver/instalar.sh [--predeterminada]" >&2; exit 2 ;;
esac
# Reutilizar la cola de las primeras pruebas para conservar sus preajustes.
queue=Canon_Studio_G3110_IPP
uri="ipp://${printer_host}:631/ipp/print"
if /usr/bin/lpstat -v "$queue" >/dev/null 2>&1; then
  :
elif /usr/bin/lpstat -v "${queue}_Test" >/dev/null 2>&1; then
  queue="${queue}_Test"
else
  /usr/bin/python3 generar.py >/dev/null
  /usr/sbin/lpadmin -p "$queue" -D "Canon G3110 Wi-Fi · Papeles IPP" -v "$uri" \
    -P "$PWD/CanonStudio-G3110.ppd" -o printer-is-shared=false -o printer-error-policy=abort-job -E
fi
actual=$(/usr/bin/lpstat -v "$queue")
if [[ "${actual##* }" != "$uri" ]] || ! grep -q rastertogutenprint "/etc/cups/ppd/$queue.ppd"; then
  echo "La cola $queue tiene otra dirección o controlador. Revisa su configuración." >&2
  exit 1
fi
echo "$actual"
/usr/bin/lpoptions -p "$queue" -l | grep '^MediaType/'
if [[ "${1:-}" == --predeterminada ]]; then
  /usr/sbin/lpadmin -d "$queue"
  /usr/bin/lpoptions -d "$queue" >/dev/null
fi
/usr/bin/lpstat -d
