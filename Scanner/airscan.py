"""Local AirScan to Canon CHMP adapter. No network-facing listener."""
import sys, os, time, threading, subprocess, uuid, signal, socket
from pathlib import Path
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from xml.etree import ElementTree as ET
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parent
TEST = '--demo' in sys.argv
NAME = 'Canon G3110 - Canon Studio' + (' Demo' if TEST else '')
ID = str(uuid.uuid5(uuid.NAMESPACE_DNS,NAME))
HOST = 'canonstudio-' + ID[:8] + '.local'
NS = 'xmlns:scan="http://schemas.hp.com/imaging/escl/2011/05/03" xmlns:pwg="http://www.pwg.org/schemas/2010/12/sm"'
resolutions = ''.join(f'<scan:DiscreteResolution><scan:XResolution>{d}</scan:XResolution><scan:YResolution>{d}</scan:YResolution></scan:DiscreteResolution>' for d in (75,150,300,600))
CAPS = f'''<scan:ScannerCapabilities {NS}>
<pwg:Version>2.0</pwg:Version><pwg:MakeAndModel>{NAME}</pwg:MakeAndModel><pwg:SerialNumber>{ID[:12]}</pwg:SerialNumber>
<scan:UUID>{ID}</scan:UUID><scan:Platen><scan:PlatenInputCaps>
<scan:MinWidth>1</scan:MinWidth><scan:MaxWidth>2550</scan:MaxWidth>
<scan:MinHeight>1</scan:MinHeight><scan:MaxHeight>3508</scan:MaxHeight>
<scan:MaxScanRegions>1</scan:MaxScanRegions>
<scan:SettingProfiles><scan:SettingProfile>
<scan:ColorModes><scan:ColorMode>RGB24</scan:ColorMode><scan:ColorMode>Grayscale8</scan:ColorMode></scan:ColorModes>
<scan:DocumentFormats><pwg:DocumentFormat>image/jpeg</pwg:DocumentFormat><scan:DocumentFormatExt>image/jpeg</scan:DocumentFormatExt></scan:DocumentFormats>
<scan:SupportedResolutions><scan:DiscreteResolutions>{resolutions}</scan:DiscreteResolutions></scan:SupportedResolutions>
</scan:SettingProfile></scan:SettingProfiles>
<scan:SupportedIntents><scan:Intent>Preview</scan:Intent><scan:Intent>Document</scan:Intent><scan:Intent>Photo</scan:Intent></scan:SupportedIntents>
</scan:PlatenInputCaps></scan:Platen></scan:ScannerCapabilities>'''
lock = threading.RLock()
job = {}
def active():
    return job.get('state') in ('Pending','Processing')
def status():
    with lock:
        if job.get('state')=='Pending' and time.monotonic()-job['created']>90:
            job['state']='Canceled'
        state = 'Processing' if active() else 'Idle'
        info = ''
        if job:
            info = f"""<scan:JobInfo><pwg:JobUri>{job['uri']}</pwg:JobUri><pwg:JobUuid>urn:uuid:{job['id']}</pwg:JobUuid><pwg:JobState>{job['state']}</pwg:JobState><pwg:ImagesCompleted>{int(job['state']=='Completed')}</pwg:ImagesCompleted><pwg:ImagesToTransfer>{int(active())}</pwg:ImagesToTransfer></scan:JobInfo>"""
        return f'<scan:ScannerStatus {NS}><pwg:Version>2.0</pwg:Version><pwg:State>{state}</pwg:State><scan:Jobs>{info}</scan:Jobs></scan:ScannerStatus>'
def parse(body):
    if b'<!' in body or b'\0' in body: raise ValueError()
    fields={e.tag.split('}')[-1]:(e.text or '').strip() for e in ET.fromstring(body).iter()}
    if fields.get('InputSource','Platen')!='Platen': raise ValueError()
    dpi=int(fields.get('XResolution',300))
    if dpi not in (75,150,300,600) or int(fields.get('YResolution',dpi))!=dpi: raise ValueError()
    x,y,w,h=[int(fields.get(k,v)) for k,v in [('XOffset',0),('YOffset',0),('Width',2550),('Height',3508)]]
    if min(x,y)<0 or min(w,h)<1 or x>=2550 or y>=3508: raise ValueError()
    if fields.get('DocumentFormatExt',fields.get('DocumentFormat','image/jpeg'))!='image/jpeg': raise ValueError()
    return dpi,int(fields.get('ColorMode')=='Grayscale8'),x,y,min(w,2550-x),min(h,3508-y)

class Handler(BaseHTTPRequestHandler):
    def setup(self):
        super().setup()
        self.connection.settimeout(15)
    def log_message(self,*args): pass
    def allowed(self):
        host=self.headers.get('Host','').split(':')[0].lower().rstrip('.')
        return host in (HOST,'127.0.0.1','localhost') and not any(k in self.headers for k in ('Origin','Sec-Fetch-Site','Referer'))
    def reply(self,code,data=b'',location=None):
        xml=isinstance(data,str)
        if xml:data=('<?xml version="1.0" encoding="UTF-8"?>'+data).encode()
        self.send_response(code)
        if data:self.send_header('Content-Type','text/xml; charset=utf-8' if xml else 'image/jpeg')
        self.send_header('Content-Length',str(len(data)))
        self.send_header('Cache-Control','no-store')
        if location:self.send_header('Location',location)
        self.end_headers()
        if data:self.wfile.write(data)
        if self.path.endswith('/NextDocument') and code==200:print('DONE',flush=True)
    def do_GET(self):
        if not self.allowed():return self.reply(403)
        path=urlsplit(self.path).path.rstrip('/')
        if path=='/eSCL/ScannerCapabilities':return self.reply(200,CAPS)
        if path=='/diagnostic':return self.reply(200,job.get('error','').encode())
        if path=='/eSCL/ScannerStatus':return self.reply(200,status())
        with lock:
            if not job or path!=job['path']+'/NextDocument':return self.reply(404)
            if job['state']!='Pending':return self.reply(404)
            job['state']='Processing'
            args=job['args']
        try:
            print('BUSY',flush=True)
            data=acquire(args)
            if not data.startswith(b'\xff\xd8'):raise ValueError()
        except Exception as exc:
            print('FAIL '+str(exc)[:180],flush=True)
            job['error']=str(exc)[:180]
            with lock:job['state']='Aborted'
            return self.reply(500)
        with lock:
            if job.get('cancel'):
                job['state']='Canceled'
                return self.reply(409)
            job['state']='Completed'
        self.reply(200,data)
    def do_POST(self):
        if not self.allowed():return self.reply(403)
        if self.path.rstrip('/')!='/eSCL/ScanJobs':return self.reply(404)
        try:
            length=int(self.headers.get('Content-Length',0))
            if not 0<length<=65536:raise ValueError()
            body=self.rfile.read(length)
            if TEST:print(body[:1800],flush=True)
            args=parse(body)
        except (ValueError,ET.ParseError):return self.reply(400)
        with lock:
            status()
            if active():return self.reply(503)
            token=str(uuid.uuid4())
            path='/eSCL/ScanJobs/'+token
            uri='http://'+self.headers['Host']+path
            job.clear()
            job.update(path=path,uri=uri,id=token,args=args,created=time.monotonic(),state='Pending')
            self.reply(201,location=uri)
    def do_DELETE(self):
        if not self.allowed():return self.reply(403)
        with lock:
            if self.path!=job.get('path'):return self.reply(404)
            if job['state']=='Pending':job['state']='Canceled'
            if job['state']=='Processing':
                job['cancel']=True
                if job.get('process'):job['process'].terminate()
        self.reply(200)

def acquire(args):
    if TEST:return (ROOT/'demo.jpg').read_bytes()
    dpi,gray,x,y,w,h=args
    proc=subprocess.Popen(['/usr/bin/python3','-IB',str(ROOT/'scan.py'),str(max(dpi,150)),'color','platen'],stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    with lock:
        job['process']=proc
        if job.get('cancel'):proc.terminate()
    try:
        image,err=proc.communicate(timeout=210)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait()
        raise
    if proc.returncode or not image:raise RuntimeError(err.decode(errors="replace")[:150] or "Fallo de captura")
    converter=ROOT.parent/'MacOS'/'Region'
    return subprocess.run([str(converter),*map(str,args)],input=image,stdout=subprocess.PIPE,timeout=45,check=True).stdout

def main():
    server=ThreadingHTTPServer(('127.0.0.1',0),Handler)
    port=server.server_port
    txt=['txtvers=1','ty='+NAME,'rs=eSCL','vers=2.0','pdl=image/jpeg','cs=color,grayscale','is=platen','duplex=F','UUID='+ID,'note=Canon Studio']
    pub=subprocess.Popen(['/usr/bin/dns-sd','-lo','-P',NAME,'_uscan._tcp','local.',str(port),HOST,'127.0.0.1',*txt],stdout=subprocess.DEVNULL)
    print('READY',flush=True)
    parent=os.getppid()
    def stop(*_):raise SystemExit()
    signal.signal(signal.SIGTERM,stop)
    server.timeout=1
    try:
        while pub.poll() is None and os.getppid()==parent:server.handle_request()
    finally:
        with lock:
            if active() and job.get('process'):job['process'].terminate()
        pub.terminate()
        server.server_close()
if __name__=='__main__':main()
