import SwiftUI

struct ResonatorPage: View {
    @State var lab: ResonatorLab
    private func hz(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format:"%.1f Hz",value)
    }
    private func field(_ name: String, _ key: WritableKeyPath<ResonatorLab,Double>, _ range: ClosedRange<Double>, _ step: Double) -> some View {
        let binding = Binding(get:{lab[keyPath:key]},set:{lab[keyPath:key] = $0})
        return Stepper(name + "  " + String(format:"%.1f",binding.wrappedValue),value:binding,in:range,step:step)
    }
    var body: some View {
        Form {
            Section {
                Text(L("Stime ideali. Misura il prototipo e verifica il picco in più posti prima della posa."))
                field(L("Larghezza (cm)"),\.width,10...250,5)
                field(L("Altezza (cm)"),\.height,10...300,5)
                field(L("Profondità (cm)"),\.depth,1...100,1)
                LabeledContent(L("Volume netto"),value:String(format:"%.1f L",lab.volume*1000))
            } header: { Text(L("Cavità interna")) }
            Section {
                Stepper(L("Aperture") + "  \(lab.count)",value:$lab.count,in:1...500)
                field(L("Collo (mm)"),\.neck,1...500,1)
                field(L("Correzione totale alle estremità (mm)"),\.correction,0...250,1)
                field(L("Diametro (mm)"),\.diameter,2...250,1)
                LabeledContent(L("Area aperta"),value:String(format:"%.2f %%",100*lab.free/lab.area))
                LabeledContent("Helmholtz",value:hz(lab.resonance(lab.free)))
                field(L("Larghezza fessura (mm)"),\.slotWidth,1...60,1)
                field(L("Lunghezza fessura (mm)"),\.slotLength,10...1200,10)
                LabeledContent(L("Alternativa a fessure"),value:hz(lab.resonance(lab.slot)))
                Text(L("A parità di area, le perdite possono cambiare. Regola la correzione in base al montaggio.")).font(.footnote)
            } header: { Text(L("Fori o fessure")) }
            Section {
                field(L("Massa (kg/m²)"),\.mass,0.5...30,0.5)
                LabeledContent("f₀",value:hz(lab.membrane(1)))
                LabeledContent("+10% kg/m²",value:hz(lab.membrane(1.1)))
            } header: { Text(L("Membrana cedevole")) }
            Section {
                Picker("N",selection:$lab.prime) { ForEach([5,7,11,13,17,19,23],id:\.self) { Text(String($0)).tag($0) } }
                field("Hz",\.design,200...3000,25)
                field(L("Larghezza pozzo (mm)"),\.well,10...150,5)
                LabeledContent(L("Limite superiore indicativo"),value:hz(lab.upper))
                if lab.upper > lab.design {
                    Text(L("Profondità in mm") + "\n" + lab.depths.map { String(format:"%.1f",$0) }.joined(separator:" · "))
                } else { Text(L("Riduci la larghezza dei pozzi.")).foregroundStyle(.orange) }
            } header: { Text("QRD") }
        }.navigationTitle(L("Trattamenti su misura"))
    }
}
