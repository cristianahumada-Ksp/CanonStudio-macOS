#!/bin/zsh
set -eu
cd "${0:A:h}"
read -r printer_host < ../printer.local
[[ -n "$printer_host" && "$printer_host" != *[^A-Za-z0-9.-]* ]] || exit 1
queue=Canon_Studio_G3110
uri=socket://${printer_host}:9100
if /usr/bin/lpstat -v "$queue" >/dev/null 2>&1; then
  echo "Ya existe $queue. No se ha modificado."
  exit 1
fi
/usr/bin/python3 generar.py > /dev/null
/usr/sbin/lpadmin -p "$queue" -D "Canon G3110 Wi-Fi · Papeles" -v "$uri" -P "$PWD/CanonStudio-G3110.ppd" -o printer-is-shared=false -E
/usr/bin/lpstat -v "$queue"
/usr/bin/lpoptions -p "$queue" -l | grep '^MediaType/'
/usr/bin/lpstat -d
