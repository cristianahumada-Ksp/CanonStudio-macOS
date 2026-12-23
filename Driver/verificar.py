"""Comprueba la salida del filtro local. No crea trabajos ni conecta a la impresora."""
from generar import papers, root, target
import subprocess, hashlib,sys
from pathlib import Path
ppd=Path(sys.argv[1]) if len(sys.argv)>1 else target
unique=set()
for medium in papers:
    size = "COM10" if medium=="Envelope" else "Postcard" if "Hagaki" in medium else "Letter"
    r=subprocess.run(["/usr/sbin/cupsfilter","-p",str(ppd),"-m","printer/Canon_Studio_G3110","-e","-o","PageSize="+size,"-o","MediaType="+medium,str(root.parent/"Prueba-WiFi.pdf")],capture_output=True)
    if r.returncode or not r.stdout or f'Set special string MediaType to {medium}'.encode() not in r.stderr:
        print(r.stderr.decode(errors="replace")[-1100:])
        sys.exit("No se pudo verificar "+medium)
    unique.add(hashlib.sha256(r.stdout).digest())
    print(medium,len(r.stdout),flush=True)
print("Tipos comprobados",len(papers),"salidas distintas",len(unique))
