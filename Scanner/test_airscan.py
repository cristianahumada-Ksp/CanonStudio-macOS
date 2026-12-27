"""Ejecutar con python3 -B Scanner/test_airscan.py. Solo usa una imagen de ejemplo."""
import http.client
import threading
import unittest
from urllib.parse import urlsplit
from unittest.mock import patch
import airscan as bridge


class BridgeTests(unittest.TestCase):
    def test_region(self):
        xml = b'<ScanSettings><XResolution>300</XResolution><XOffset>300</XOffset><ColorMode>Grayscale8</ColorMode></ScanSettings>'
        self.assertEqual(bridge.parse(xml), (300, 1, 300, 0, 2250, 3508))
        for field in (b'<XResolution>42</XResolution>', b'<Width>-1</Width>', b'<InputSource>Feeder</InputSource>'):
            with self.assertRaises(ValueError):
                bridge.parse(field)

    def test_session(self):
        with patch.object(bridge, 'TEST', True), patch.object(bridge, 'job', {}), \
                bridge.ThreadingHTTPServer(('127.0.0.1', 0), bridge.Handler) as server:
            threading.Thread(target=server.serve_forever, daemon=True).start()
            def request(method, path, expected, headers=None):
                conn = http.client.HTTPConnection(*server.server_address, timeout=5)
                try:
                    conn.request(method, path, b'<ScanSettings/>' if method == 'POST' else None, headers or {})
                    result = conn.getresponse()
                    self.assertEqual(result.status, expected)
                    return urlsplit(result.getheader('Location', '')).path, result.read()
                finally:
                    conn.close()
            try:
                jobs = '/eSCL/ScanJobs'
                request('POST', jobs, 403, {'Origin':'https://example.org'})
                request('POST', jobs, 403, {'Host':'example.org'})
                path, _ = request('POST', jobs, 201)
                request('POST', jobs, 503)
                request('DELETE', path, 200)
                request('GET', path + '/NextDocument', 404)
                path, _ = request('POST', jobs, 201)
                _, data = request('GET', path + '/NextDocument', 200)
                self.assertTrue(data.startswith(b'\xff\xd8'))
                request('GET', path + '/NextDocument', 404)
                self.assertIn(b'<pwg:ImagesCompleted>1', request('GET', '/eSCL/ScannerStatus', 200)[1])
            finally:
                server.shutdown()


if __name__ == '__main__':
    unittest.main()
