# Canon Studio for macOS

**Print and scan over Wi-Fi with a Canon PIXMA G3110.** Preview a document, scan multiple sheets into one PDF and keep a manual record of the ink you can see in each tank.

[Download for Apple Silicon](https://github.com/cristianahumada-Ksp/CanonStudio-macOS/releases/latest) · [Guía en español](README.md)

![Canon Studio dashboard showing example ink readings](docs/images/overview.png)

## Set up your printer

The download targets **Apple Silicon Macs running macOS 14 or later**. Testing used macOS 27.3 and one PIXMA G3110 in the G3010 series. The interface is in Spanish. Other models and macOS versions are unverified.

1. Under **Releases**, download `CanonStudio-0.6.0-arm64.zip`. Unzip it and move the whole folder to Applications. Keep **Canon Studio** and **Canon AirScan** together.
2. Open **Canon Studio** and allow local network access. This build is ad hoc signed and has no Apple notarization. If macOS blocks it, you can [build from source](#build-from-source).
3. Choose **Resumen → Conectar**. Enter the Bonjour hostname or IPv4 address from your router’s device list. To look up the hostname, run `dns-sd -L "Canon G3010 series" _ipp._tcp local.` in Terminal. Copy the name ending in `.local` without the port and press Control + C to stop.
4. To print in the app, check **Crear la cola de impresión Wi-Fi si falta**. Click **Verificar y guardar** to verify the model and save the printer ID locally. For scanning alone, leave the box unchecked.
5. Scanning requires Python 3 at `/usr/bin/python3`. If missing, run `xcode-select --install` in Terminal to install Apple’s Command Line Tools, then reopen the app.

## Print

| Workflow | Options |
| --- | --- |
| Wi-Fi in Canon Studio | The `Canon_G3110_WiFi` IPP Everywhere queue supports plain paper, photo paper and envelopes. Preview orientation, margins and scale. |
| Other Mac apps | Install Gutenprint 5.3.5 separately for 16 paper options in the macOS print dialog. |
| USB in Canon Studio | Requires an existing `Canon_G3010_series` queue using Gutenprint 5.3.5. |

To add the optional **Canon G3110 Wi-Fi · Papeles IPP** queue, first connect the printer in Canon Studio. From the source folder, run `zsh Driver/instalar.sh`. Add `--predeterminada` only if you want to change the default printer. Select the queue with ⌘P and look for **Tipo de papel** under printer features. The installer preserves existing queues. In our single-page test on plain US Letter paper, Gutenprint over IPP printed continuously where port 9100 had paused near the end.

![Paper, size, quality and color controls](docs/images/print.png)

## Scan

Place the sheet face down. In **Escanear**, choose A4 or US Letter, resolution and color. Scan each page before saving a multipage PDF. You can also export a single JPEG or PNG.

For **Preview** or **Image Capture**, click **Activar para otras apps**. Allow local network access for Canon AirScan and select **Canon G3110 - Canon Studio** in the other app. In Preview, look under **File → Import from**. To stop sharing, click the scanner icon in the menu bar and choose **Desactivar y salir**.

![Flatbed scanner settings in Canon Studio](docs/images/scan.png)

Screenshots use sample data. Ink levels are entered manually. **Mantenimiento** opens the printer’s web interface.

## Troubleshooting

- **Connection failed.** Check that both devices use the same trusted network and that local network access is allowed. Retry if the printer just woke up.
- **Queue address mismatch.** Check the existing printer address in Printers & Scanners. You can still set up scanning with the queue option unchecked.
- **Scanner missing.** Keep both apps together and check for the scanner icon in the menu bar before opening Image Capture.

## Build from source

Install Apple’s Command Line Tools and run `zsh build.sh` from the project folder. Open **Canon Studio.app** and follow the setup instructions above. Swift builds both apps for the current Mac architecture. Building does not create queues or embed your printer details.

## Privacy and license

Settings and records stay in `~/Library/Application Support/CanonStudioDev/`. Keep this folder private. Use a trusted network because printer traffic uses unencrypted IPP and HTTP. Other apps on this Mac can start scans while AirScan is active.

Independent project unaffiliated with Canon. Original code is [MIT licensed](LICENSE). The scanner adapts [Canon G3010 CHMP Scanner](https://github.com/wailun42/canon-g3010-chmp-scanner) by BEH WAI LUN under its [original MIT license](Scanner/LICENSE-CHMP.txt). Gutenprint is installed separately under its own license.
