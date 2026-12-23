import SwiftUI

struct PrintPreview: View {
    let file:URL
    let profile:Profile
    let copies:Int
    let ready:Bool
    let finish:(SheetLayout,Prepared?)->Void
    @Environment(\.dismiss) var dismiss
    @LocalState var layout:SheetLayout
    @LocalState var document:Prepared?
    @LocalState var rendered:SheetLayout?
    @LocalState var index = 0
    @LocalState var error = ""
    @LocalState var guides = true
    @LocalState var confirm = false
    init(file:URL, profile:Profile, copies:Int, ready:Bool, finish:@escaping(SheetLayout,Prepared?)->Void){
        self.file = file; self.profile = profile; self.copies = copies; self.ready = ready; self.finish = finish
        _layout = State(initialValue:profile.layout ?? SheetLayout())
    }
    var current:Prepared? {rendered == layout ? document : nil}
    var clipped:Int {current?.positions.filter{$0.clipped}.count ?? 0}
    var body:some View {
        VStack(spacing:0){
            HStack{
                VStack(alignment:.leading,spacing:4){
                    Text("Vista previa").font(.title2.bold())
                    Text(file.lastPathComponent).lineLimit(1).truncationMode(.middle).foregroundStyle(.secondary)
                }
                Spacer()
                Label(profile.connection,systemImage:profile.wifi ? "wifi":"cable.connector").bold()
                Text("·  \(copies) × \(profile.sizeOptions[profile.size] ?? profile.size)").foregroundStyle(.secondary)
            }.padding(.horizontal,22).padding(.vertical,15)
            Divider()
            HStack(spacing:0){
                VStack(spacing:14){
                    canvas
                    HStack(spacing:14){
                        Button {index -= 1} label:{Image(systemName:"chevron.left")}.disabled(index == 0).help("Página anterior")
                        Text("Página \(index+1) de \(document?.positions.count ?? 1)").monospacedDigit()
                        Button {index += 1} label:{Image(systemName:"chevron.right")}.disabled(index+1 >= (document?.positions.count ?? 0)).help("Página siguiente")
                        Spacer()
                        Toggle("Guías",isOn:$guides).help("Solo en pantalla")
                    }
                }.padding(22).frame(maxWidth:.infinity,maxHeight:.infinity).background(Color(red:0.91,green:0.93,blue:0.94))
                Divider()
                options.padding(18).frame(width:326)
            }
            Divider()
            HStack{
                Button("Cancelar"){dismiss()}.keyboardShortcut(.cancelAction)
                Spacer()
                Button("Aplicar ajustes"){finish(layout,nil);dismiss()}.disabled(current == nil)
                Button("Imprimir…"){confirm = true}.buttonStyle(.borderedProminent).disabled(!ready || current == nil)
            }.padding(16)
        }.frame(width:816,height:565)
        .task(id:layout){
            let requested = layout
            error = ""
            do {
                try await Task.sleep(for:.milliseconds(160))
                let task = Task.detached(priority:.userInitiated){[file,profile] in
                    try Prepared(file:file,profile:profile,layout:requested)
                }
                let result = try await withTaskCancellationHandler(operation:{try await task.value},onCancel:{task.cancel()})
                try Task.checkCancellation()
                index = min(index,result.positions.count-1)
                document = result
                rendered = requested
            } catch {if !Task.isCancelled {self.error = error.localizedDescription}}
        }
        .alert("¿Imprimir por \(profile.connection)?",isPresented:$confirm){
            Button("Volver",role:.cancel){}
            Button("Imprimir"){if let doc = current {finish(layout,doc);dismiss()}}
        } message:{
            Text("\(file.lastPathComponent) · \(current?.positions.count ?? 0) pág. · Copias: \(copies)\n\(profile.summary)\n\(layout.summary)" + (clipped > 0 ? "\nSe recortará contenido en \(clipped) pág." : ""))
        }
    }
    @ViewBuilder var canvas:some View {
        GeometryReader{ geo in
            ZStack{
                if let doc = document,doc.positions.indices.contains(index),let bitmap = doc.thumbnail(index,gray:profile.gray) {
                    let pos = doc.positions[index]
                    let s = min(geo.size.width/pos.canvas.width,geo.size.height/pos.canvas.height)
                    Image(decorative:bitmap,scale:1).resizable()
                        .frame(width:pos.canvas.width*s,height:pos.canvas.height*s)
                        .shadow(color:.black.opacity(0.16),radius:7,y:3)
                        .overlay(alignment:.topLeading){
                            if guides {
                                Rectangle().stroke(accent.opacity(0.7),style:StrokeStyle(lineWidth:1,dash:[4,3]))
                                    .frame(width:pos.area.width*s,height:pos.area.height*s)
                                    .offset(x:pos.area.minX*s,y:(pos.canvas.height-pos.area.maxY)*s)
                            }
                        }.opacity(current == nil ? 0.25 : 1)
                }
                if !error.isEmpty {Text(error).padding().background(.regularMaterial,in:RoundedRectangle(cornerRadius:10))}
                else if current == nil {ProgressView().controlSize(.small)}
            }.frame(width:geo.size.width,height:geo.size.height)
        }
    }
    var options:some View {
        VStack(alignment:.leading,spacing:11){
            HStack{
                Text("Orientación").font(.headline)
                Spacer()
                Button("Restablecer"){layout = SheetLayout()}.buttonStyle(.link)
            }
            Picker("Orientación",selection:$layout.orientation){
                Text("Auto").tag(0);Text("Vertical").tag(1);Text("Horizontal").tag(2)
            }.labelsHidden().pickerStyle(.segmented)
            Divider()
            HStack{
                Text("Márgenes · mm").font(.headline)
                Spacer()
                Toggle("Iguales",isOn:Binding(get:{layout.linked},set:{v in
                    layout.linked = v
                    if v {layout.margins = Array(repeating:layout.margins[0],count:4)}
                }))
            }
            if layout.linked {
                HStack{
                    Slider(value:Binding(get:{Double(layout.margins[0])},set:{layout.margins = Array(repeating:Int($0.rounded()),count:4)}),in:0...50,step:1)
                    margin(0)
                }
            } else {
                Grid(alignment:.leading,horizontalSpacing:10,verticalSpacing:7){
                    GridRow{Text("Arriba");margin(0);Text("Abajo");margin(2)}
                    GridRow{Text("Izq.");margin(3);Text("Der.");margin(1)}
                }
            }
            Text("La línea discontinua marca el área útil y no se imprime.").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            Divider()
            Text("Escala").font(.headline)
            Picker("Escala",selection:$layout.actual){
                Text("Ajustar al área").tag(false); Text("Tamaño real").tag(true)
            }.labelsHidden().pickerStyle(.segmented)
            if !layout.actual {
                HStack{
                    Slider(value:Binding(get:{Double(layout.percent)},set:{layout.percent = Int($0.rounded())}),in:10...200,step:1)
                    Stepper("\(layout.percent) %",value:$layout.percent,in:10...200).monospacedDigit()
                }
                Button("Volver al 100 % del ajuste"){layout.percent = 100}.buttonStyle(.link).font(.caption)
            }
            if clipped > 0 {Label("Recorte en \(clipped) pág. Reduce la escala.",systemImage:"exclamationmark.triangle").foregroundStyle(.orange)}
            if current?.positions.contains(where:{$0.limited}) == true {Text("Se respetan los bordes mínimos de la impresora.").foregroundStyle(.secondary)}
            if !ready {Text("Puedes aplicar ajustes sin conexión.").foregroundStyle(.secondary)}
            Spacer(minLength:0)
        }.font(.callout)
    }
    func margin(_ i:Int)->some View {
        Stepper("\(layout.margins[i])",value:Binding(get:{layout.margins[i]},set:{v in
            if layout.linked {layout.margins = Array(repeating:v,count:4)} else {layout.margins[i] = v}
        }),in:0...50).monospacedDigit().fixedSize()
    }
}
