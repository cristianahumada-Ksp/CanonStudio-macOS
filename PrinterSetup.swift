import SwiftUI

struct PrinterSetup: View {
    @Environment(\.dismiss) var dismiss
    @LocalState private var address = ""
    @LocalState private var createQueue = false
    @LocalState private var working = false
    @LocalState private var error = ""
    let saved: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Conectar la Canon G3110", systemImage: "wifi").font(.title.bold())
            Text("Conecta ambos equipos a la misma red. Escribe el nombre Bonjour de la impresora o su dirección IP, sin http://.")
            TextField("Nombre de red o IPv4", text: $address).textFieldStyle(.roundedBorder)
            Toggle("Crear la cola de impresión Wi-Fi si falta", isOn: $createQueue)
            Text("La cola Canon_G3110_WiFi permite imprimir desde la app. No se modifica la impresora predeterminada.").foregroundStyle(.secondary)
            if !error.isEmpty { Text(error).foregroundStyle(.red).textSelection(.enabled) }
            HStack {
                if working { ProgressView().controlSize(.small) }
                Spacer()
                Button("Cancelar") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Verificar y guardar") {
                    working = true
                    error = ""
                    Task { [address, createQueue] in
                        let result = await Task.detached {
                            configurePrinter(address, createQueue: createQueue)
                        }.value
                        working = false
                        if result.ok { dismiss(); saved() } else { error = result.text }
                    }
                }.keyboardShortcut(.defaultAction).disabled(address.isEmpty)
            }
        }
        .padding(28).frame(width:490).fixedSize(horizontal:false, vertical:true)
        .disabled(working).interactiveDismissDisabled(working)
        .onAppear {
            if !uuid.isEmpty { address = wifiHost }
            else {
                let result = run("/usr/bin/lpstat", ["-v",wifiQueue])
                if result.ok, let uri = result.text.split(separator:" ").last,
                   let url = URL(string:String(uri)), url.scheme == "ipp" { address = url.host ?? "" }
            }
        }
    }
}
