import Foundation

let queue = "Canon_G3010_series"
let wifiQueue = "Canon_G3110_WiFi"
let printerFile = Records.url.deletingLastPathComponent().appendingPathComponent("printer.local")
private var printerSettings: [String] {
    guard let text = try? String(contentsOf:printerFile,encoding:.utf8) else {return []}
    let lines = text.split(whereSeparator:{$0.isWhitespace}).map(String.init)
    guard lines.count == 2, validHost(lines[0]), UUID(uuidString:lines[1]) != nil else {return []}
    return lines
}
var wifiHost:String {printerSettings.first ?? "unconfigured.invalid"}
var wifiURI:String {"ipp://"+wifiHost+":631/ipp/print"}
let wifiPapers = ["Stationery":"Normal","Photographic":"Fotográfico","Envelope":"Sobre"]
let wifiSizes = ["Letter":"Carta","Legal":"Legal","A4":"A4","A5":"A5","B5":"B5","4x6":"10 × 15 cm (4 × 6″)","5x7":"13 × 18 cm (5 × 7″)","8x10":"20 × 25 cm (8 × 10″)","EnvDL":"Sobre DL","Env10":"Sobre n.º 10","5x5":"13 × 13 cm (5 × 5″)","Postcard":"Postal 100 × 148 mm"]
var uuid:String {printerSettings.last?.lowercased() ?? ""}
let colors = ["Negro","Cian","Magenta","Amarillo"]
let papers = ["Plain":"Normal","PhotoPlusGloss2":"Fotográfico brillante II","PhotoProLuster":"Pro Luster","PhotoProSemiGloss":"Semibrillante","GlossyPaperStandard":"Brillante estándar","PhotopaperMatte":"Fotográfico mate","Coated":"Alta resolución","TShirt":"Transferencia textil","Envelope":"Sobre","PhotopaperOther":"Otro fotográfico"]
let sizes = ["Letter":"Carta","Legal":"Legal","A4":"A4","A5":"A5","A6":"A6","w288h432":"10 × 15 cm (4 × 6″)","w360h504":"13 × 18 cm (5 × 7″)","c8x10":"20 × 25 cm (8 × 10″)","DL":"Sobre DL","COM10":"Sobre n.º 10","Oficio":"Oficio"]
struct SheetLayout: Codable, Equatable, Sendable {
    var orientation = 0
    var margins = [10,10,10,10] // superior, derecho, inferior, izquierdo en mm
    var linked = true
    var actual = false
    var percent = 100
    var summary:String {
        let side = ["Automática","Vertical","Horizontal"][orientation]
        let mm = linked ? String(margins[0]) : margins.map(String.init).joined(separator:" / ")
        let scale = actual ? "Tamaño real" : (percent == 100 ? "Ajustar" : "\(percent) % del ajuste")
        return "\(side) · \(mm) mm · \(scale)"
    }
}
struct Profile: Codable, Equatable {
    var name = ""
    var paper = "Plain"
    var size = "Letter"
    var gray = false
    var resolution = ""
    // Los perfiles anteriores a 0.2 pertenecen a Gutenprint.
    var wireless:Bool? = nil
    var layout:SheetLayout?
    var wifi:Bool {wireless == true}
    var destination:String {wifi ? wifiQueue : queue}
    var connection:String {wifi ? "Wi-Fi" : "USB"}
    var paperOptions:[String:String] {wifi ? wifiPapers : papers}
    var sizeOptions:[String:String] {wifi ? wifiSizes : sizes}
    var quality:String {
        if wifi {return resolution == "High" ? "Alta · 600 ppp" : "Normal · 600 ppp"}
        return resolution.isEmpty ? "Estándar" : resolution
    }
    var summary:String { "\(paperOptions[paper] ?? paper) · \(sizeOptions[size] ?? size) · \(gray ? "Grises" : "Color") · \(quality)" }
    func arguments(_ file:String, copies:Int, prepared:Bool = false)->[String] {
        let scaling = prepared ? "print-scaling=none" : "fit-to-page"
        if wifi {
            return ["-d",wifiQueue,"-n",String(copies),"-o","PageSize="+size,"-o","MediaType="+paper,
                    "-o","ColorModel="+(gray ? "Gray":"RGB"),"-o","cupsPrintQuality="+(resolution == "High" ? "High":"Normal"),
                    "-o",scaling,"--",file]
        }
        var a = ["-d",queue,"-n",String(copies),"-o","PageSize="+size,"-o","MediaType="+paper,"-o","StpInkType="+(gray ? "Gray":"CMYK"),"-o",scaling]
        if !resolution.isEmpty { a += ["-o","StpQuality=None","-o","Resolution="+resolution] }
        return a + ["--",file]
    }
}
struct Entry: Codable, Identifiable {
    var id = UUID()
    var date = Date()
    var levels:[Int?]
    var refill:[Int]
}
struct Records: Codable {
    var entries:[Entry] = []
    var profiles:[Profile] = []
    var days = 14
    var levels:[Int?] { entries.first?.levels ?? [nil,nil,nil,nil] }
    var reminder:String {
        guard let date = entries.first?.date else {return "Falta registrar la primera lectura."}
        guard days > 0, let next = Calendar.current.date(byAdding:.day,value:days,to:date) else {return "Avisos desactivados"}
        return next <= Date() ? "Ya toca revisar los depósitos." : "Próxima revisión · " + next.formatted(date:.abbreviated,time:.omitted)
    }
    static var url:URL { FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("CanonStudioDev/registro.json") }
    func save(to file:URL = Self.url) throws {
        try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        try JSONEncoder().encode(self).write(to:file,options:.atomic)
    }
    static func read(_ file:URL = Self.url) throws ->Self {
        guard FileManager.default.fileExists(atPath:file.path) else {return Self()}
        let data = try JSONDecoder().decode(Self.self,from:Data(contentsOf:file))
        guard data.entries.allSatisfy({$0.levels.count == 4 && $0.refill.allSatisfy(colors.indices.contains)}) else {throw CocoaError(.fileReadCorruptFile)}
        return data
    }
}
struct ResultText:Sendable {
    var ok:Bool
    var text:String
}
func run(_ path:String,_ args:[String])->ResultText {
    let p = Process(), pipe = Pipe()
    p.executableURL = URL(fileURLWithPath:path)
    p.arguments = args
    p.standardOutput = pipe
    p.standardError = pipe
    do {
        try p.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return ResultText(ok:p.terminationStatus == 0,text:String(decoding:data,as:UTF8.self).trimmingCharacters(in:.whitespacesAndNewlines))
    } catch {return ResultText(ok:false,text:error.localizedDescription)}
}
struct Status:Sendable {
    var state = "Consultando…"
    var host = ""
    var detail = ""
    var usb = false
    var wifiInstalled = false
    var wifiReady:Bool {wifiInstalled && host == wifiHost && (accepting || state == "Imprimiendo") && state != "Detenida"}
    var accepting = false
    var wifiMessage:String {
        if !wifiInstalled {return "Falta la cola Canon G3110 Wi-Fi en macOS."}
        if host != wifiHost {return "No se pudo verificar la Canon por Wi-Fi. Comprueba la red y pulsa Actualizar."}
        if !accepting && state == "Imprimiendo" {return "Canon ocupada. El trabajo esperará en la cola Wi-Fi del Mac."}
        if !accepting || state == "Detenida" {return "La Canon no acepta trabajos en este momento."}
        return "Canon G3110 · Wi-Fi disponible"
    }
    var jobs:[String] = []
    var wifiJobs:[String] = []
    static func pending(_ name:String)->[String] {
        let j = run("/usr/bin/lpstat",["-o",name])
        guard j.ok else {return []}
        return j.text.components(separatedBy:"\n").compactMap { line in
            guard let id = line.split(separator:" ").first, id.hasPrefix(name+"-"), Int(id.dropFirst(name.count+1)) != nil else {return nil}
            return String(id)
        }
    }
    var checked:Date?
    static func check()->Self {
        var s = Self()
        let local = run("/usr/bin/lpstat",["-v",queue])
        s.usb = local.ok && local.text.contains("usb://Canon/G3010")
        if s.usb {s.jobs = pending(queue)}
        let wifi = run("/usr/bin/lpstat",["-v",wifiQueue])
        s.wifiInstalled = wifi.ok && wifi.text.hasSuffix(wifiURI)
        if s.wifiInstalled {s.wifiJobs = pending(wifiQueue)}
        s.state = "Sin conexión Wi-Fi"
        guard !uuid.isEmpty else {s.state = "Conecta tu impresora"; return s}
        for h in [wifiHost] {
            let r = run("/usr/bin/ipptool",["-T","4","-tv","ipp://"+h+":631/ipp/print","/usr/share/cups/ipptool/get-printer-attributes.test"])
            guard r.text.lowercased().contains("urn:uuid:"+uuid) else {continue}
            s.host = h
            func value(_ key:String)->String {r.text.components(separatedBy:"\n").first{$0.trimmingCharacters(in:.whitespaces).hasPrefix(key+" (")}?.components(separatedBy:" = ").last ?? ""}
            s.accepting = value("printer-is-accepting-jobs") == "true"
            let code = value("printer-state")
            s.state = ["idle":"Lista para imprimir","processing":"Imprimiendo","stopped":"Detenida"][code] ?? "Conectada"
            let reason = value("printer-state-reasons")
            s.detail = reason == "spool-area-full-report" ? "Memoria de impresión ocupada" : (reason == "none" ? "" : reason)
            break
        }
        s.checked = Date()
        return s
    }
}

func validHost(_ host:String) -> Bool {
    !host.isEmpty && host.count <= 253 && host.split(separator:".",omittingEmptySubsequences:false).allSatisfy {
        !$0.isEmpty && $0.count <= 63 && !$0.hasPrefix("-") && !$0.hasSuffix("-") &&
        $0.range(of:"^[a-zA-Z0-9-]+$",options:.regularExpression) != nil
    }
}

func configurePrinter(_ input:String, createQueue:Bool, file:URL = printerFile) -> ResultText {
    func fail(_ text:String) -> ResultText { ResultText(ok:false,text:text) }
    var host = input.trimmingCharacters(in:.whitespacesAndNewlines)
    if host.hasSuffix(".") {host.removeLast()}
    guard validHost(host) else {return fail("Revisa el nombre o la dirección IP.")}
    let uri = "ipp://"+host+":631/ipp/print"
    let info = run("/usr/bin/ipptool",["-T","5","-tv",uri,"/usr/share/cups/ipptool/get-printer-attributes.test"])
    let attributes = info.text.components(separatedBy:"\n").map{$0.trimmingCharacters(in:.whitespaces)}
    guard info.ok, attributes.contains(where:{$0.hasPrefix("printer-make-and-model (") && $0.localizedCaseInsensitiveContains("Canon") && ($0.contains("G3010") || $0.contains("G3110"))}),
          let line = attributes.first(where:{$0.hasPrefix("printer-uuid (")}),
          let id = UUID(uuidString:line.components(separatedBy:"urn:uuid:").last ?? "") else {
        return fail("No se pudo verificar una Canon G3010/G3110. Comprueba el nombre y el acceso a la red local.")
    }
    if createQueue {
        let existing = run("/usr/bin/lpstat",["-v",wifiQueue])
        if existing.ok {
            guard existing.text.hasSuffix(uri) else {return fail("La cola Canon_G3110_WiFi usa otra dirección. Revisa Impresoras y escáneres o desmarca la opción para usar solo el escáner.")}
        } else {
            let added = run("/usr/sbin/lpadmin",["-p",wifiQueue,"-D","Canon G3110 Wi-Fi","-v",uri,"-m","everywhere","-o","printer-is-shared=false","-E"])
            guard added.ok else {return fail("No se pudo añadir la cola. "+added.text)}
        }
    }
    do {
        try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        try (host+"\n"+id.uuidString.lowercased()+"\n").write(to:file,atomically:true,encoding:.utf8)
        return ResultText(ok:true,text:"")
    } catch {return fail(error.localizedDescription)}
}
