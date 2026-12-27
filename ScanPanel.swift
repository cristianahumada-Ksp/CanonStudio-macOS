import SwiftUI
import Combine
import UniformTypeIdentifiers

@MainActor final class ScanModel:ObservableObject {
    @Published var scans:[ScanPage] = []
    @Published var index = 0
    @Published var thumbnail:CGImage?
    @Published var dpi = 150
    @Published var letter = false
    @Published var gray = false
    @Published var scanning = false
    @Published var saving = false
    @Published var stopping = false
    @Published var note = ""
    @Published var format = UTType.pdf
    private var process:Process?
    var busy:Bool {scanning || saving}
    func select(_ i:Int) {
        index = max(0,min(i,scans.count-1))
        thumbnail = scans.isEmpty ? nil : try? scans[index].image(preview:true)
    }
    func scan(){
        guard !busy,let script = Bundle.main.url(forResource:"scan",withExtension:"py") else {return}
        let job = Process()
        process = job; scanning = true; stopping = false; note = ""
        Task { [dpi,gray,letter] in
            defer {scanning = false; process = nil; stopping = false}
            do {
                let page = try await Task.detached {
                    try captureScan(job,dpi:dpi,gray:gray,letter:letter,script:script)
                }.value
                if stopping {note = "Captura cancelada.";return}
                let small = try page.image(preview:true)
                scans.append(page)
                thumbnail = small
                index = scans.count-1
                if scans.count > 1 {format = .pdf}
            } catch {note = stopping ? "Captura cancelada." : error.localizedDescription}
        }
    }
    func stop(){
        stopping = true
        if let process,process.isRunning {process.terminate()}
    }
    func save(){
        guard !busy,!scans.isEmpty else {return}
        let panel = NSSavePanel()
        panel.allowedContentTypes = [format]
        panel.nameFieldStringValue = "Escaneo Canon."+(format.preferredFilenameExtension ?? "pdf")
        guard panel.runModal() == .OK,let url = panel.url else {return}
        let chosen = format == .pdf ? scans : [scans[index]]
        saving = true
        note = ""
        Task { [format] in
            defer {saving = false}
            do {
                try await Task.detached {try ScanPage.export(chosen,type:format,to:url)}.value
                note = "Guardado · "+url.lastPathComponent
            } catch {note = error.localizedDescription}
        }
    }
}
struct ScanPanel:View {
    @ObservedObject var model:ScanModel
    let connected:Bool
    @LocalState var remove = false
    @LocalState var clear = false
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            HStack{
                Label("Cristal de la Canon G3110",systemImage:"scanner").font(.headline)
                Spacer()
                Label(connected ? "Wi-Fi conectado":"Sin conexión",systemImage:connected ? "wifi":"wifi.slash").foregroundStyle(connected ? accent : .orange)
            }
            HStack {
                Button {
                    let url = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("Canon AirScan.app")
                    NSWorkspace.shared.openApplication(at:url,configuration:.init()){_,err in
                        DispatchQueue.main.async {
                            model.note = err == nil ? "Busca Canon G3110 - Canon Studio en Captura de Imagen o Vista Previa." : "Mantén Canon AirScan junto a Canon Studio en la misma carpeta."
                        }
                    }
                } label:{Label("Activar para otras apps",systemImage:"macwindow")}
                Text("Solo en este Mac. Para salir, usa el ícono del escáner en la barra de menús.").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            }
            Text("Coloca el original boca abajo, alinéalo con la esquina marcada del cristal y cierra la tapa.").foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            Divider()
            HStack(alignment:.top,spacing:18){
                VStack(alignment:.leading,spacing:12){
                    Text("Tamaño del original").bold()
                    Picker("Tamaño",selection:$model.letter){Text("A4").tag(false);Text("Carta").tag(true)}.pickerStyle(.segmented).labelsHidden().disabled(model.busy)
                    Text("Resolución").bold()
                    Picker("Resolución",selection:$model.dpi){
                        ForEach([150,300,600],id:\.self){n in Text("\(n) ppp").tag(n)}
                    }.labelsHidden().frame(maxWidth:.infinity).disabled(model.busy)
                    Text("Salida").bold()
                    Picker("Salida",selection:$model.gray){
                        Text("Color").tag(false);Text("Grises").tag(true)
                    }.labelsHidden().pickerStyle(.segmented).disabled(model.busy)
                    if model.scanning {
                        HStack{ProgressView().controlSize(.small);Text(model.stopping ? "Cancelando…":"Escaneando…")}
                        Button("Cancelar captura"){model.stop()}.disabled(model.stopping)
                    } else {
                        Button {model.scan()} label:{
                            Label(model.scans.isEmpty ? "Escanear":"Añadir página",systemImage:"scanner").frame(maxWidth:.infinity)
                        }.buttonStyle(.borderedProminent).controlSize(.large).disabled(!connected || model.busy)
                    }
                    Text("Las páginas quedan en memoria hasta que las guardes o cierres la app.").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                }.frame(width:210)
                VStack(spacing:10){
                    ZStack{
                        RoundedRectangle(cornerRadius:12).fill(Color(red:0.92,green:0.94,blue:0.95))
                        if let img = model.thumbnail {
                            Image(decorative:img,scale:1).resizable().scaledToFit().shadow(color:.black.opacity(0.15),radius:4).padding(12)
                        } else {
                            VStack(spacing:12){Image(systemName:"doc.viewfinder").font(.system(size:42));Text("Vista previa").bold()}.foregroundStyle(.secondary)
                        }
                    }.frame(maxWidth:.infinity).frame(height:270)
                    if !model.scans.isEmpty {
                        HStack{
                            Button {model.select(model.index-1)} label:{Image(systemName:"chevron.left")}.disabled(model.index == 0)
                            Text("\(model.index+1) de \(model.scans.count)").monospacedDigit()
                            Button {model.select(model.index+1)} label:{Image(systemName:"chevron.right")}.disabled(model.index+1 == model.scans.count)
                            Spacer()
                            Button {model.scans[model.index].turns = (model.scans[model.index].turns+1)%4;model.select(model.index);model.note = ""} label:{Image(systemName:"rotate.right")}.help("Girar a la derecha")
                            Button {remove = true} label:{Image(systemName:"trash")}.help("Quitar esta página")
                        }.disabled(model.busy)
                    }
                }
            }
            if !model.note.isEmpty {Text(model.note).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)}
            if !model.scans.isEmpty {
                Divider()
                HStack {
                    Button("Nuevo documento"){clear = true}
                    Spacer()
                    Picker("Formato",selection:$model.format){
                        Text("PDF · todas las páginas").tag(UTType.pdf)
                        Text("JPEG · página actual").tag(UTType.jpeg)
                        Text("PNG · página actual").tag(UTType.png)
                    }.labelsHidden().frame(width:200)
                    Button(model.saving ? "Guardando…":"Guardar…"){model.save()}.buttonStyle(.borderedProminent)
                }.disabled(model.busy)
            }
        }.card()
        .alert("¿Quitar esta página de la vista previa?",isPresented:$remove){
            Button("Cancelar",role:.cancel){}
            Button("Quitar",role:.destructive){model.scans.remove(at:model.index);model.select(model.index);model.note = ""}
        }
        .alert("¿Descartar las páginas de la vista previa?",isPresented:$clear){
            Button("Cancelar",role:.cancel){}
            Button("Descartar",role:.destructive){model.scans = [];model.select(0);model.note = ""}
        } message:{Text("Se perderán las páginas que no hayas guardado. Los archivos guardados se conservarán.")}
    }
}
