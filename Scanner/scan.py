# Adapted from https://github.com/wailun42/canon-g3010-chmp-scanner
# Copyright (c) 2026 BEH WAI LUN. MIT, see LICENSE-CHMP.txt.
from pathlib import Path
import http.client
import socket
import struct
import sys
import time
import signal

EP = "/canon/ij/command2/port3"

XML_MODE_SHIFT_BLANK = b'<?xml version="1.0" encoding="utf-8" ?><cmd xmlns:ivec="http://www.canon.com/ns/cmd/2008/07/common/" xmlns:vcn="http://www.canon.com/ns/cmd/2008/07/canon/"><ivec:contents><ivec:operation>VendorCmd</ivec:operation><ivec:param_set servicetype="scan"><ivec:jobID> </ivec:jobID><vcn:ijoperation>ModeShift</vcn:ijoperation><vcn:ijmode>1</vcn:ijmode></ivec:param_set></ivec:contents></cmd>'
XML_START_JOB = b'<?xml version="1.0" encoding="utf-8" ?><cmd xmlns:ivec="http://www.canon.com/ns/cmd/2008/07/common/"><ivec:contents><ivec:operation>StartJob</ivec:operation><ivec:param_set servicetype="scan"><ivec:jobID>00000001</ivec:jobID><ivec:bidi>1</ivec:bidi></ivec:param_set></ivec:contents></cmd>'
XML_MODE_SHIFT = b'<?xml version="1.0" encoding="utf-8" ?><cmd xmlns:ivec="http://www.canon.com/ns/cmd/2008/07/common/" xmlns:vcn="http://www.canon.com/ns/cmd/2008/07/canon/"><ivec:contents><ivec:operation>VendorCmd</ivec:operation><ivec:param_set servicetype="scan"><ivec:jobID>00000001</ivec:jobID><vcn:ijoperation>ModeShift</vcn:ijoperation><vcn:ijmode>1</vcn:ijmode></ivec:param_set></ivec:contents></cmd>'
XML_END_JOB = b'<?xml version="1.0" encoding="utf-8" ?><cmd xmlns:ivec="http://www.canon.com/ns/cmd/2008/07/common/"><ivec:contents><ivec:operation>EndJob</ivec:operation><ivec:param_set servicetype="scan"><ivec:jobID>00000001</ivec:jobID></ivec:param_set></ivec:contents></cmd>'

def checksum_params(params):
    if not params:
        return params
    params = bytearray(params)
    params[-1] = (-sum(params[:-1])) & 0xFF
    return bytes(params)


def build_command(code, params=b""):
    params = checksum_params(params)
    return struct.pack(">HH10xH", code, 0, len(params)) + params


def cmd_start_session():
    return bytes.fromhex("db200001000000000000000000000000")


def cmd_abort_session():
    return bytes.fromhex("ef200000000000000000000000000000")


def cmd_capability_query():
    return bytes.fromhex("f3200000000000000000000000000010")


def cmd_get_dimensions():
    return bytes.fromhex("dc200000000000000000000000000008")


def cmd_scan_start_3():
    return bytes.fromhex("d9200001000000000000000000000000")


def cmd_status_3():
    return bytes.fromhex("da200000000000000000000000000008")


def cmd_read_image(block_size_64k=0x20):
    buf = bytearray(16)
    buf[0:2] = b"\xd4\x20"
    buf[12:14] = struct.pack(">H", block_size_64k)
    return bytes(buf)


def a4_params(dpi, grayscale=False):
    letter = "letter" in sys.argv
    width = int((215.9 if letter or "platen" in sys.argv else 210.0) / 25.4 * dpi)
    height = int((279.4 if letter else 297.0) / 25.4 * dpi)
    width = (width + 31) & ~31

    data = bytearray(0x38)
    data[0x00] = 0x01
    data[0x01] = 0x01
    data[0x02] = 0x01
    data[0x08:0x0A] = struct.pack(">H", dpi | 0x8000)
    data[0x0A:0x0C] = struct.pack(">H", dpi | 0x8000)
    data[0x0C:0x10] = struct.pack(">I", 0)
    data[0x10:0x14] = struct.pack(">I", 0)
    data[0x14:0x18] = struct.pack(">I", width)
    data[0x18:0x1C] = struct.pack(">I", height)
    if grayscale:
        data[0x1C] = 0x04
        data[0x1D] = 8
    else:
        data[0x1C] = 0x08
        data[0x1D] = 24
    data[0x1F] = 0x01
    data[0x20] = 0xFF
    data[0x21] = 0x82
    data[0x23] = 0x02
    data[0x24] = 0x01
    data[0x30] = 0x01
    return build_command(0xD820, bytes(data))



class Scanner:
    def __init__(self):
        ip = socket.gethostbyname((Path.home() / "Library/Application Support/CanonStudioDev/printer.local").read_text().splitlines()[0].strip())
        self.conn = http.client.HTTPConnection(ip, 80, timeout=22)
        self.job = self.session = False

    def exchange(self, command, check=None):
        headers = {"X-CHMP-Version":"1.4.0", "Content-Type":"application/octet-stream",
                   "Connection":"Keep-Alive"}
        for method in ("POST","GET"):
            post = method == "POST"
            self.conn.request(method, EP, command if post else None,
                              dict(headers, **{"X-CHMP-Timeout":"20"}) if post else headers)
            response = self.conn.getresponse()
            if response.status != 200:
                raise RuntimeError("La Canon respondió HTTP %d." % response.status)
            body = response.read(4194305)
            if len(body) > 4194304:
                raise ValueError("Respuesta inesperada del escáner.")
        if check:
            if body[:2] == b"\x14\x14":
                raise RuntimeError("El escáner está ocupado.")
            if not (b"OK" in body if command.startswith(b"<") else body[:2] == b"\x06\x06"):
                raise RuntimeError("La Canon no aceptó %s (%s)." % (check,body[:2].hex()))
        return body

    def close(self):
        for command in ([cmd_abort_session()] if self.session else []) + ([XML_END_JOB] if self.job else []) + [b"\x00"]:
            try:
                self.exchange(command)
            except Exception:
                break
        self.conn.close()

    def capture(self, dpi, gray, probe):
        x = self.exchange
        x(b"\0")
        x(b"\0")
        x(XML_MODE_SHIFT_BLANK,"el modo escáner")
        reply = x(cmd_capability_query())
        if probe:
            print("CHMP",reply[:2].hex(),len(reply))
            return
        x(XML_START_JOB,"el inicio")
        self.job = True
        x(XML_MODE_SHIFT,"el cambio de modo")
        x(cmd_start_session(),"la sesión")
        self.session = True
        x(cmd_capability_query())
        x(a4_params(dpi,gray),"los ajustes")
        x(cmd_scan_start_3(),"el escaneo")
        limit = time.monotonic()+150
        while time.monotonic()<limit:
            time.sleep(.45)
            status = x(cmd_status_3(),"la consulta de estado")
            if len(status)>8 and status[8] == 3:
                break
        else:
            raise TimeoutError()
        x(cmd_get_dimensions())
        result = bytearray()
        for _ in range(200):
            block = x(cmd_read_image(),"la lectura")
            if len(block)<16 or time.monotonic()>limit:
                raise RuntimeError("Lectura interrumpida.")
            count = int.from_bytes(block[12:16],"big")
            if count > len(block)-16 or len(result)+count > 96*1024*1024:
                raise RuntimeError("Datos incompletos.")
            result.extend(block[16:16+count])
            if block[8]&32:
                if not result.startswith(b"\xff\xd8") or b"\xff\xd9" not in result:
                    raise RuntimeError("Formato inesperado (%d bytes)." % len(result))
                return result
        raise RuntimeError("No se recibió la página completa.")

def cancel(*args):
    raise InterruptedError()

if __name__ == "__main__":
    try:
        dpi = int(sys.argv[1])
        if dpi not in (150,300,600):
            raise ValueError("Resolución no válida.")
        signal.signal(signal.SIGTERM,cancel)
        device = Scanner()
        try:
            image = device.capture(dpi,sys.argv[2]=="gray","--probe" in sys.argv)
        finally:
            signal.signal(signal.SIGTERM,signal.SIG_IGN)
            device.close()
        if image is not None:
            sys.stdout.buffer.write(image)
    except InterruptedError:
        sys.exit(2)
    except (OSError,http.client.HTTPException) as e:
        sys.exit("Error de comunicación con la Canon. " + str(e))
    except Exception as e:
        sys.exit(str(e))
