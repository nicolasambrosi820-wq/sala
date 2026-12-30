import SwiftUI

struct PorousPage: View {
    let c: Double
    @State private var phi = 95.0
    @State private var sigma = 10000.0
    @State private var tau = 1.1
    @State private var viscous = 90.0
    @State private var thermal = 180.0
    @State private var perm = 3.0
    @State private var thick = 100.0
    @State private var gap = 50.0
    @State private var angle = 0.0
    @State private var extended = false
    @State private var diameter = 0.5
    @State private var plate = 1.0
    @State private var fraction = 1.0
    private func field(_ label: String,_ value: Binding<Double>,_ range: ClosedRange<Double>,_ step: Double) -> some View {
        Stepper(label+"  "+String(format:"%.2f",value.wrappedValue),value:value,in:range,step:step)
    }
    private func model(_ k: Double?) -> PorousFluid {
        PorousFluid(phi:phi/100,sigma:sigma,tortuosity:tau,viscous:viscous*1e-6,thermal:thermal*1e-6,permeability:k)
    }
    private func alpha(_ m: PorousFluid?,_ d: Double,_ f: Double) -> String {
        guard let m, let r = LayerAudit.solve([.fluid(d/1000,m),.air(gap/1000)],frequency:f,speed:c,angle:angle,extended:extended) else { return "—" }
        return String(format:"%.2f",r.alpha)
    }
    var body: some View {
        Form {
            Section {
                Text(L("Parametri di esempio. Sostituiscili con dati di laboratorio. Il confronto non modifica i pannelli della stanza."))
                field(L("Aria dietro (mm)"),$gap,0...500,5)
                field(L("Incidenza") + " °",$angle,0...80,5)
                Toggle(L("Reazione estesa"),isOn:$extended)
            }
            Section {
                field(L("Spessore (mm)"),$thick,5...500,5)
                field("φ (%)",$phi,1...100,1)
                field("σ (Pa·s/m²)",$sigma,500...100000,500)
                field("α∞",$tau,1...5,0.05)
                field("Λ (µm)",$viscous,5...1000,5)
                field("Λ′ (µm)",$thermal,5...1500,5)
                field("k′₀ (10⁻⁹ m²)",$perm,0.1...50,0.1)
            } header: { Text(L("Poroso a struttura rigida")) }
            Section {
                ForEach(Bands.hz,id:\.self) { f in
                    let a = alpha(model(nil),thick,f)
                    let b = alpha(model(perm*1e-9),thick,f)
                    let lo = alpha(model(perm*0.9e-9),thick,f)
                    let hi = alpha(model(perm*1.1e-9),thick,f)
                    VStack(alignment:.leading) {
                        Text("\(Int(f)) Hz · JCA "+a+" · JCAL "+b)
                        Text("k′₀ −10% / +10%  "+lo+" / "+hi).font(.footnote)
                    }
                }
            } header: { Text(L("Assorbimento e sensibilità")) }
            Section {
                field(L("Diametro (mm)"),$diameter,0.1...2,0.05)
                field(L("Spessore (mm)"),$plate,0.1...10,0.1)
                field("φ (%)",$fraction,0.1...20,0.1)
                let sheet = PorousFluid.screen(radius:diameter/2000,thickness:plate/1000,fraction:fraction/100)
                ForEach(Bands.hz,id:\.self) { f in
                    LabeledContent("\(Int(f)) Hz",value:"α "+alpha(sheet,plate,f))
                }
            } header: { Text(L("Lamiera microforata su cavità")) }
        }.navigationTitle("JCA · JCAL")
    }
}
