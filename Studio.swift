import Combine
import SwiftUI
import UniformTypeIdentifiers
typealias LocalState<Value> = SwiftUI.State<Value>

let accent = Color(red:0.02,green:0.42,blue:0.40)
let inks:[Color] = [Color(white:0.21),Color(red:0,green:0.68,blue:0.88),Color(red:0.9,green:0.13,blue:0.49),Color(red:0.97,green:0.74,blue:0.04)]
let pages = ["Resumen","Imprimir","Tinta","Cola de impresión","Mantenimiento","Escanear"]
let symbols = ["square.grid.2x2","printer","drop","list.bullet.rectangle","wrench.and.screwdriver","scanner"]
extension View {
    func card()->some View {
        self.padding(20).frame(maxWidth:.infinity,alignment:.leading)
            .background(.white,in:RoundedRectangle(cornerRadius:16))
            .overlay(RoundedRectangle(cornerRadius:16).stroke(.black.opacity(0.07)))
    }
}
#if !GALLERY
@main struct Studio: App {
    var body: some Scene {
        Window("Canon Studio",id:"studio") {
            Home().frame(minWidth:880,minHeight:640).preferredColorScheme(.light).tint(accent)
        }.defaultSize(width:990,height:740).windowResizability(.contentMinSize)
    }
}
#endif
struct Home:View {
    @LocalState var setup = false
    @StateObject var scanner = ScanModel()
    @LocalState var page = 0
    @LocalState var data = Records()
    @LocalState var status = Status()
    @LocalState var refreshing = false
    @LocalState var locked = false
    @LocalState var message = ""
    @LocalState var editor = false
    @LocalState var wifiProfile = Profile(paper:"Stationery",wireless:true)
    @LocalState var usbProfile = Profile()
    @LocalState var useWiFi = true
    var profile:Profile {
        get {useWiFi ? wifiProfile : usbProfile}
        nonmutating set {useWiFi = newValue.wifi; if newValue.wifi {wifiProfile = newValue} else {usbProfile = newValue}}
    }
    var selected:Binding<Profile> {Binding(get:{profile},set:{profile = $0})}
    var ready:Bool {useWiFi ? status.wifiReady : status.usb}
    @LocalState var file:URL?
    @LocalState var preview = false
    @LocalState var copies = 1
    @LocalState var confirm = ""
    @LocalState var busy = false
    let timer = Timer.publish(every:60,on:.main,in:.common).autoconnect()
    func save(_ value:Records) {
        guard !locked else {message = "No se pudo leer el registro. Se ha bloqueado la escritura para protegerlo.";return}
        do {try value.save();data = value} catch {message = error.localizedDescription}
    }
    func refresh(){
        guard !refreshing else {return}
        refreshing = true
        Task {
            let s = await Task.detached {Status.check()}.value
            status = s
            refreshing = false
        }
    }
    func command(_ path:String,_ args:[String], verifyWiFi:Bool = false, document:Prepared? = nil){
        busy = true
        Task {
            let r = await Task.detached {
                if verifyWiFi {
                    let live = Status.check()
                    guard live.wifiReady else {return ResultText(ok:false,text:live.wifiMessage)}
                }
                return run(path,args)
            }.value
            withExtendedLifetime(document) {}
            busy = false
            message = (r.ok ? "Solicitud aceptada por macOS. " : "No se pudo completar la solicitud. ")+r.text
            refresh()
        }
    }
    var body:some View {
        HStack(spacing:0){
            VStack(alignment:.leading,spacing:7){
                Label("Canon Studio",systemImage:"printer.fill").font(.title3.bold()).padding(.bottom,28)
                ForEach([0,1,5,2,3,4],id:\.self){ i in
                    Button {page = i} label:{
                        HStack(spacing:10){
                            Image(systemName:symbols[i]).frame(width:20)
                            Text(pages[i]).fontWeight(.medium)
                            Spacer()
                        }.padding(11).contentShape(Rectangle()).background(.white.opacity(page == i ? 0.16 : 0),in:RoundedRectangle(cornerRadius:9))
                    }.buttonStyle(.plain)
                }
                Spacer()
                Divider().overlay(.white.opacity(0.25))
                Text("PIXMA G3110").bold()
                Label(status.host.isEmpty ? "Wi-Fi sin verificar":"Wi-Fi conectado",systemImage:"wifi").foregroundStyle(.white.opacity(0.8))
            }.padding(18).frame(width:207).background(Color(red:0.055,green:0.15,blue:0.18)).foregroundStyle(.white)
            VStack(spacing:0){
                HStack{
                    Text(pages[page]).font(.largeTitle.bold())
                    Spacer()
                    if refreshing {ProgressView().controlSize(.small)}
                    if let d = status.checked {Text(d,style:.time).foregroundStyle(.secondary)}
                    if page == 0 {
                        Button {setup = true} label:{Label("Conectar",systemImage:"wifi")}
                            .disabled(refreshing || scanner.busy || busy)
                    }
                    Button {refresh()} label:{Label("Actualizar",systemImage:"arrow.clockwise")}.disabled(refreshing)
                }.padding(26)
                ScrollView {
                    VStack(alignment:.leading,spacing:18){
                        switch page {
                        case 0: hero; levels; shortcuts
                        case 1: printing
                        case 2: levels; history
                        case 3: jobs
                        case 5: ScanPanel(model:scanner,connected:status.host == wifiHost)
                        default: maintenance
                        }
                    }.padding(.horizontal,26).padding(.bottom,24)
                }.id(page)
            }.background(Color(red:0.953,green:0.964,blue:0.969))
        }
        .onAppear {
            #if GALLERY
            status = Status(state:"Lista para imprimir",host:wifiHost,usb:true,wifiInstalled:true,accepting:true,checked:Date())
            data.entries = [Entry(levels:[65,80,45,70],refill:[])]
            #else
            setup = uuid.isEmpty
            do {data = try Records.read()} catch {locked = true;message = "No se pudo abrir registro.json. "+error.localizedDescription}
            refresh()
            #endif
        }
        .sheet(isPresented:$setup){ PrinterSetup { refresh() } }
        .onReceive(timer){_ in refresh()}
        .sheet(isPresented:$editor){InkEditor(initial:data.levels){entry in
            var updated = data; updated.entries.insert(entry,at:0);save(updated)
        }}
        .alert("Canon Studio",isPresented:Binding(get:{!message.isEmpty},set:{if !$0 {message = ""}})){Button("Cerrar") {}} message:{Text(message)}
        .sheet(isPresented:$preview) {
            if let file {
                PrintPreview(file:file,profile:profile,copies:copies,ready:ready && !busy){ settings, document in
                    profile.layout = settings
                    if let document {
                        let args = profile.arguments(document.url.path,copies:copies,prepared:true)
                        command("/usr/bin/lp",args,verifyWiFi:useWiFi,document:document)
                    }
                }
            }
        }
        .alert("¿Cancelar este trabajo?",isPresented:Binding(get:{!confirm.isEmpty},set:{if !$0 {confirm = ""}}),presenting:confirm){action in
            Button("Volver",role:.cancel){}
            Button("Cancelar trabajo",role:.destructive){command("/usr/bin/cancel",[action])}
        } message:{action in Text(action)}
    }
    var hero:some View {
        HStack(spacing:20){
            VStack(alignment:.leading,spacing:10){
                Text("CANON PIXMA G3110").font(.caption.bold()).tracking(1.6)
                Text(status.state).font(.title.bold())
                if !status.detail.isEmpty {Text(status.detail)}
                Text(status.host.isEmpty ? "Comprueba la conexión de la impresora." : "Estado por Wi-Fi   ·   Serie G3010")
                Text(status.checked == nil ? "Verificando la cola…" : status.wifiMessage).font(.callout)
            }
            Spacer()
            Image(systemName:"printer.fill").font(.system(size:78)).foregroundStyle(.white.opacity(0.88)).padding(.trailing,20)
        }.padding(25).foregroundStyle(.white).background(LinearGradient(colors:[accent,Color(red:0.05,green:0.29,blue:0.36)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:18))
    }
    var levels:some View {
        VStack(alignment:.leading,spacing:16){
            HStack{
                Text("Niveles de tinta").font(.title2.bold())
                Spacer()
                Button("Registrar niveles"){editor = true}.buttonStyle(.borderedProminent).disabled(locked)
            }
            Text("Estimaciones manuales · Comprueba visualmente cada depósito.").foregroundStyle(.secondary)
            HStack(spacing:18){
                ForEach(0..<4,id:\.self){i in
                    let n = data.levels[i]
                    VStack(alignment:.leading,spacing:8){
                        HStack{Circle().fill(inks[i]).frame(width:10);Text(colors[i]).bold()}
                        Text(n.map{"\($0) %"} ?? "—").font(.system(size:26,weight:.semibold,design:.rounded))
                        GeometryReader { g in
                            Capsule().fill(Color.black.opacity(0.07)).overlay(alignment:.leading){
                                Capsule().fill(inks[i]).frame(width:g.size.width * CGFloat(n ?? 0)/100)
                            }
                        }.frame(height:9)
                    }
                }
            }
            Divider()
            Label(data.reminder,systemImage:"calendar").foregroundStyle(accent)
        }.card()
    }
    var shortcuts:some View {
        HStack(spacing:14){
            ForEach([1,5,4],id:\.self){i in
                Button{page = i} label:{
                    VStack(alignment:.leading,spacing:10){
                        Image(systemName:symbols[i]).font(.title2).foregroundStyle(accent)
                        Text(pages[i]).bold()
                    }.card().contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
        }
    }
    var history:some View {
        VStack(alignment:.leading,spacing:14){
            Picker("Aviso en la app",selection:Binding(get:{data.days},set:{n in var d = data;d.days = n;save(d)})){
                ForEach([0,7,14,30],id:\.self){n in Text(n == 0 ? "Desactivado":"Cada \(n) días").tag(n)}
            }.frame(width:270)
            Divider()
            Text("Historial de lecturas y recargas").font(.headline)
            if data.entries.isEmpty {Text("Aquí aparecerán tus registros.").foregroundStyle(.secondary)}
            ForEach(data.entries){e in
                VStack(alignment:.leading,spacing:6){
                    Text(e.date.formatted(date:.abbreviated,time:.shortened)).bold()
                    Text(colors.indices.map{i in colors[i]+" "+(e.levels[i].map{"\($0) %"} ?? "—")}.joined(separator:"   ·   "))
                    if !e.refill.isEmpty {Text("Recarga de "+e.refill.map{colors[$0]}.joined(separator:", ")).foregroundStyle(accent)}
                }
                Divider()
            }
        }.card()
    }
    @ViewBuilder var printing:some View {
        VStack(alignment:.leading,spacing:15){
            HStack {
                Text("Conexión").font(.headline)
                Spacer()
                Picker("Conexión",selection:$useWiFi){
                    Text("Wi-Fi").tag(true)
                    Text("USB · Gutenprint").tag(false)
                }.labelsHidden().pickerStyle(.segmented).frame(width:260)
            }
            Divider()
            HStack{
                Button("Elegir archivo…"){
                    let panel = NSOpenPanel()
                    panel.allowedContentTypes = [.pdf,.png,.jpeg,.tiff]
                    if panel.runModal() == .OK {file = panel.url}
                }
                Text(file?.lastPathComponent ?? "PDF, PNG, JPEG o TIFF").lineLimit(1).truncationMode(.middle)
            }
            Divider()
            Grid(alignment:.leading,horizontalSpacing:25,verticalSpacing:12){
                GridRow{
                    Text("Tipo de papel")
                    Picker("",selection:selected.paper){
                        ForEach(profile.paperOptions.keys.sorted(),id:\.self){k in Text(profile.paperOptions[k] ?? k).tag(k)}
                    }.labelsHidden()
                }
                GridRow{
                    Text("Tamaño")
                    Picker("",selection:selected.size){
                        ForEach(profile.sizeOptions.keys.sorted(),id:\.self){k in Text(profile.sizeOptions[k] ?? k).tag(k)}
                    }.labelsHidden()
                }
                GridRow{
                    Text(useWiFi ? "Calidad" : "Resolución")
                    Picker("",selection:selected.resolution){
                        if useWiFi {
                            Text("Normal · 600 ppp").tag("")
                            Text("Alta · 600 ppp").tag("High")
                        } else {
                        Text("Estándar de Gutenprint").tag("")
                        Text("300 ppp").tag("300dpi")
                        Text("600 ppp").tag("600dpi")
                        }
                    }.labelsHidden()
                }
                GridRow{
                    Text("Salida")
                    Picker("",selection:selected.gray){
                        Text("Color").tag(false)
                        Text("Escala de grises").tag(true)
                    }.labelsHidden().pickerStyle(.segmented)
                }
            }
            Stepper("Copias · \(copies)",value:$copies,in:1...99)
            Text(useWiFi ? "Carga el papel seleccionado antes de imprimir por Wi-Fi." : "Conecta la Canon por USB y carga el papel seleccionado.").foregroundStyle(.secondary)
            if ready && useWiFi && !status.accepting {Text(status.wifiMessage).foregroundStyle(.orange)}
            if !ready {Text(useWiFi ? status.wifiMessage : "La cola USB de Canon no está disponible.").foregroundStyle(.orange)}
            HStack{
                Button {preview = true} label:{Label("Vista previa e impresión…",systemImage:"doc.text.magnifyingglass")}
                    .buttonStyle(.borderedProminent).disabled(file == nil || busy)
                Spacer()
                Text((profile.layout ?? SheetLayout()).summary).font(.caption).foregroundStyle(.secondary)
            }
        }.card()
        VStack(alignment:.leading,spacing:12){
            Text("Perfiles de impresión · \(profile.connection)").font(.headline)
            HStack{
                TextField("Nombre del perfil",text:selected.name).textFieldStyle(.roundedBorder)
                Button(data.profiles.contains{$0.name == profile.name && $0.wifi == profile.wifi} ? "Actualizar perfil":"Guardar perfil"){
                    var d = data; d.profiles.removeAll{$0.name == profile.name && $0.wifi == profile.wifi};d.profiles.append(profile);save(d)
                }.disabled(profile.name.trimmingCharacters(in:.whitespaces).isEmpty || locked)
            }
            ForEach(data.profiles.filter{$0.wifi == useWiFi},id:\.name){p in
                HStack{
                    VStack(alignment:.leading){Text(p.name).bold();Text(p.summary).font(.caption); Text((p.layout ?? SheetLayout()).summary).font(.caption).foregroundStyle(.secondary)}
                    Spacer()
                    Button("Aplicar"){profile = p}
                    Button("Quitar"){var d = data;d.profiles.removeAll{$0 == p};save(d)}
                }
            }
        }.card()
    }
    @ViewBuilder var jobs:some View {
        jobList(true)
        jobList(false)
    }
    func jobList(_ wifi:Bool)->some View {
        let pending = wifi ? status.wifiJobs : status.jobs
        return queuePanel(wifi,pending)
    }
    func queuePanel(_ wifi:Bool,_ pending:[String])->some View {
        VStack(alignment:.leading,spacing:16){
            Text(wifi ? "Canon G3110 · Wi-Fi" : "Gutenprint · USB").font(.title2.bold())
            Text(wifi ? wifiQueue : queue).foregroundStyle(.secondary)
            if !(wifi ? status.wifiInstalled : status.usb) {Text("Cola no disponible.")}
            else if pending.isEmpty {Label("No hay trabajos pendientes.",systemImage:"checkmark.circle")}
            ForEach(pending,id:\.self){id in
                HStack{Text(id);Spacer();Button("Cancelar…"){confirm = id}.disabled(busy)}
            }
        }.card()
    }
    var maintenance:some View {
        VStack(alignment:.leading,spacing:16){
            Text("Panel de Canon").font(.title2.bold())
            Text("Abre el panel de tu impresora en el navegador e inicia sesión si te lo pide. Selecciona Utilidades y elige la operación.")
            ForEach(["Prueba de inyectores","Limpieza normal y a fondo","Alineación automática e impresión de alineación","Limpieza de rodillos y placa inferior"],id:\.self){item in Label(item,systemImage:"chevron.right.circle").foregroundStyle(accent)}
            Button("Abrir panel de Canon ↗"){
                NSWorkspace.shared.open(URL(string:"http://"+status.host+"/")!)
            }.buttonStyle(.borderedProminent).disabled(status.host.isEmpty)
            if status.host.isEmpty {Text("Conecta la impresora a la red y pulsa Actualizar.")}
            Divider()
            Text("Antes de comenzar").font(.headline)
            Text("Las limpiezas consumen tinta. Comprueba los depósitos antes de iniciarlas. El registro de esta app es independiente del contador de Canon. Solo reinicia ese contador con los cuatro depósitos llenos hasta la línea superior.")
        }.card()
    }
}
struct InkEditor:View {
    @Environment(\.dismiss) var dismiss
    @LocalState var values:[Int?]
    @LocalState var refills = Set<Int>()
    let submit:(Entry)->Void
    init(initial:[Int?],submit:@escaping(Entry)->Void){_values = State(initialValue:initial);self.submit = submit}
    var body:some View {
        VStack(alignment:.leading,spacing:20){
            Text("Registrar niveles").font(.title.bold())
            Text("Ajusta las barras según lo que ves en los depósitos. Marca solo los colores que hayas recargado.").fixedSize(horizontal:false,vertical:true)
            ForEach(0..<4,id:\.self){i in
                HStack{
                    Label(colors[i],systemImage:"drop.fill").foregroundStyle(inks[i]).frame(width:100,alignment:.leading)
                    Slider(value:Binding(get:{Double(values[i] ?? 0)},set:{values[i] = Int($0.rounded())}),in:0...100,step:1).tint(inks[i])
                    Text(values[i].map{"\($0) %"} ?? "—").monospacedDigit().frame(width:56)
                    Stepper("",onIncrement:{values[i] = min(100,(values[i] ?? 0)+1)},onDecrement:{values[i] = max(0,(values[i] ?? 0)-1)}).labelsHidden()
                    Toggle("Recarga",isOn:Binding(get:{refills.contains(i)},set:{on in if on {refills.insert(i)} else {refills.remove(i)}}))
                }
            }
            Text("Estos datos se guardan en tu Mac. El contador de la impresora seguirá intacto.").font(.callout).foregroundStyle(.secondary)
            HStack{
                Spacer()
                Button("Cancelar"){dismiss()}.keyboardShortcut(.cancelAction)
                Button("Guardar lectura"){submit(Entry(levels:values,refill:refills.sorted()));dismiss()}.keyboardShortcut(.defaultAction).disabled(values.allSatisfy{$0 == nil} || refills.contains{values[$0] == nil})
            }
        }.padding(28).frame(width:600)
    }
}
