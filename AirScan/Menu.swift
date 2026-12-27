import AppKit

@main class Agent:NSObject,NSApplicationDelegate {
    static func main(){
        let app = NSApplication.shared
        let controller = Agent()
        app.delegate = controller
        withExtendedLifetime(controller){app.run()}
    }
    var item:NSStatusItem!
    let engine = Process()
    let pipe = Pipe()
    let status = NSMenuItem(title:"Iniciando…",action:nil,keyEquivalent:"")
    func applicationDidFinishLaunching(_ note:Notification){
        item = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName:"scanner",accessibilityDescription:"Escáner Canon Studio")
        item.button?.toolTip = "Canon G3110 · AirScan"
        let menu = NSMenu()
        menu.addItem(withTitle:"Canon G3110 · Solo este Mac",action:nil,keyEquivalent:"")
        menu.addItem(status)
        menu.addItem(.separator())
        for (title,action) in [("Abrir Captura de Imagen",#selector(openCapture)),("Abrir Vista Previa",#selector(openPreview)),("Desactivar y salir",#selector(quit))] {
            menu.addItem(withTitle:title,action:action,keyEquivalent:"").target = self
        }
        item.menu = menu
        guard let script = Bundle.main.path(forResource:"airscan",ofType:"py") else {return}
        engine.executableURL = URL(fileURLWithPath:"/usr/bin/python3")
        engine.arguments = ["-IB",script]
        engine.standardOutput = pipe
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty {handle.readabilityHandler = nil; return}
            let last = String(decoding:data,as:UTF8.self).split(separator:"\n").last
            DispatchQueue.main.async {
                let messages = ["READY":"Disponible para aplicaciones locales","BUSY":"Escaneando…","DONE":"Última captura completada","ERROR":"Revisa la conexión o el estado de la Canon"]
                let line = String(last ?? "")
                self?.status.title = messages[line] ?? String(line.dropFirst(5).prefix(80))
            }
        }
        engine.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {self?.status.title = "Servicio detenido. Cierra y vuelve a abrir."}
        }
        do {try engine.run()} catch {status.title = "No se pudo iniciar Python 3"}
    }
    func open(_ id:String){
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier:id){
            NSWorkspace.shared.openApplication(at:url,configuration:.init())
        }
    }
    @objc func openCapture(){open("com.apple.Image_Capture")}
    @objc func openPreview(){open("com.apple.Preview")}
    @objc func quit(){NSApp.terminate(nil)}
    func applicationWillTerminate(_ notification:Notification){
        if engine.isRunning {engine.terminate()}
    }
}
