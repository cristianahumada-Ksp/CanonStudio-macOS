"""Genera una descripción de impresora local para la PIXMA G3110 de este Mac."""
from pathlib import Path
import re
import subprocess
import sys

root = Path(__file__).resolve().parent
source = Path("/Library/Printers/PPDs/Contents/Resources/Gutenprint-bjc-PIXMA-G3010.ppd")
target = root / "CanonStudio-G3110.ppd"
papers = {
    "Plain": "Papel normal",
    "PhotoPlusGloss2": "Fotográfico Plus Brillante II",
    "PhotoProLuster": "Fotográfico Pro Luster",
    "PhotoProSemiGloss": "Fotográfico Plus Semibrillante",
    "GlossyPaperStandard": "Fotográfico brillante",
    "PhotopaperMatte": "Fotográfico mate",
    "PhotopaperOther": "Otro papel fotográfico",
    "Coated": "Papel de alta resolución",
    "TShirt": "Transferencia textil",
    "Envelope": "Sobre",
    "Hagaki": "Postal Hagaki",
    "HagakiA": "Postal Hagaki (dirección)",
    "InkJetHagaki": "Hagaki de inyección",
    "InkJetHagakiaddr": "Hagaki de inyección (dirección)",
    "InkjetPhotoHagakiK": "Hagaki fotográfica",
    "InkjetPhotoHagakiKaddr": "Hagaki fotográfica (dirección)",
}

def generate():
    original = source.read_text(encoding="latin1")
    if '"bjc-PIXMA-G3010"' not in original or '"5.3.5"' not in original:
        sys.exit("Se requiere la descripción Gutenprint 5.3.5 de la serie G3010.")
    names = dict(re.findall(r'^\*MediaType (\w+)/[^:]+:(.*)$',original,re.M))
    if names.keys()!=papers.keys():
        sys.exit("El catálogo de Gutenprint cambió. Revisa los tipos de papel.")
    lines = []
    for line in original.splitlines():
        # La distribución instalada anuncia catálogos de idioma que no incluye.
        if line.startswith(("*cupsLanguages:", "*MediaType ")): continue
        # Tres sobres apaisados con dimensiones incompatibles según cupstestppd.
        if re.match(r'^\*(PageSize|PageRegion|ImageableArea|PaperDimension) w(229h459|255h581|277h538)_l/',line): continue
        if line.startswith("*LanguageVersion:"): line = "*LanguageVersion: Spanish"
        if line.startswith("*ShortNickName:"): line = '*ShortNickName: "Canon Studio G3110"'
        if line.startswith("*PCFileName:"): line = '*PCFileName: "CSG3110.PPD"'
        if line.startswith("*CloseUI: *MediaType"):
            lines.extend(f"*MediaType {k}/{v}:{names[k]}" for k,v in papers.items())
        for old,new in [("MediaType/Media Type:", "MediaType/Tipo de papel:"),
                        ("InputSlot/Media Source:", "InputSlot/Origen del papel:"),
                        ("PageSize/Media Size:", "PageSize/Tamaño del papel:"),
                        ("StpQuality/Print Quality:", "StpQuality/Calidad de impresión:"),
                        ("StpInkType/Ink Type:", "StpInkType/Tipo de tinta:"),
                        ("StpFullBleed/Borderless:", "StpFullBleed/Sin bordes:"),
                        ("Resolution/Resolution:", "Resolution/Resolución:"),
                        ("C0L0/Printer Features Common","C0L0/Papel y calidad")]:
            line = line.replace(old,new)
        if line.startswith("*APPrinterPreset Text/"):
            for k,v in list(papers.items())[:10]:
                lines.append(f'*APPrinterPreset CS{k}/{v}: "*MediaType {k}"')
        lines.append(line)
    target.write_text("\n".join(lines)+"\n",encoding="latin1")
    subprocess.run(["/usr/bin/cupstestppd",str(target)],check=True)

if __name__=="__main__":generate()
