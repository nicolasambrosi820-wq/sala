import SwiftUI
import Charts

struct ImpulsePage: View {
    let detail: ImpulseDetail
    @State private var band = 0
    @State private var metric = 0
    @State private var cursor = 0
    var body: some View {
        List {
            spectrum
            energy
            tail
        }.navigationTitle(L("Analisi dell’impulso")).navigationBarTitleDisplayMode(.inline)
    }
    private func value(_ p: ImpulseDetail.Point) -> Double? {
        switch metric {
        case 1: return p.phase.map { $0 * 180 / .pi }
        case 2: return p.delay
        default: return p.db
        }
    }
    private struct Sample: Identifiable {
        let id: Int
        let group: Int
        let frequency, y: Double
    }
    private var samples: [Sample] {
        var group = 0, rows = [Sample]()
        for (i,p) in detail.points.enumerated() {
            if let y = value(p) { rows.append(Sample(id:i,group:group,frequency:p.frequency,y:y)) }
            else { group += 1 }
        }
        return rows
    }
    private var spectrum: some View {
        Section {
            Picker(L("Grandezza"),selection:$metric) {
                Text("dB").tag(0)
                Text(L("Fase (°)")).tag(1)
                Text(L("Ritardo (ms)")).tag(2)
            }.pickerStyle(.segmented)
            let rows = samples
            if !rows.isEmpty {
                Chart(rows) { v in
                    LineMark(x:.value("Hz",v.frequency),y:.value("Y",v.y),series:.value("Segment",v.group))
                }.frame(height:180)
            } else { Text(L("Segnale insufficiente")) }
            Text("20–500 Hz · Δf " + String(format:"%.2f Hz",detail.binHz))
            Text(L("Livello relativo senza taratura. Fase e ritardo di gruppo riferiti al picco più forte. I tratti sotto la soglia di rumore sono esclusi.")).font(.footnote)
        } header: { Text(L("Spettro")) }
    }
    private var energy: some View {
        Section {
            Picker(L("Banda"),selection:$band) {
                Text(L("Tutte")).tag(0)
                ForEach(Bands.hz.indices,id:\.self) { i in Text("\(Int(Bands.hz[i])) Hz").tag(i+1) }
            }
            if detail.traces.indices.contains(band) {
                let v = detail.traces[band]
                Chart {
                    ForEach(v.indices,id:\.self) { i in
                        LineMark(x:.value("ms",Double(i)*detail.stepMS),y:.value("dB",v[i]))
                    }
                }.chartYScale(domain:-80.0...0.0).frame(height:165)
            }
            Text(L("Tempo in ms. Energia in dB rispetto al massimo di ciascuna banda. I filtri allargano i picchi.")).font(.footnote)
        } header: { Text(L("Energia nel tempo")) }
    }
    private var tail: some View {
        Section {
            if detail.waterfall.indices.contains(cursor) && !detail.lowBins.isEmpty {
                Canvas { ctx,size in
                    let w = size.width/CGFloat(detail.lowBins.count)
                    let h = size.height/CGFloat(detail.waterfall.count)
                    for (i,row) in detail.waterfall.enumerated() {
                        for (j,v) in row.enumerated() {
                            let t = max(0,min(1,1+v/60))
                            let rect = CGRect(x:CGFloat(j)*w,y:CGFloat(i)*h,width:w+0.3,height:h+0.3)
                            ctx.fill(Path(rect),with:.color(Color(hue:0.68-0.64*t,saturation:0.82,brightness:0.15+0.85*t)))
                        }
                    }
                    ctx.stroke(Path(CGRect(x:0,y:CGFloat(cursor)*h,width:size.width,height:h)),with:.color(.white))
                }.frame(height:165).clipShape(RoundedRectangle(cornerRadius:Theme.small))
                HStack { Text(String(format:"%.1f Hz",detail.lowBins.first ?? 0)); Spacer(); Text(String(format:"%.1f Hz",detail.lowBins.last ?? 0)) }
                Text(L("Dall’alto in basso, un passo ogni 20 ms. Blu −60 dB, rosso 0 dB. Finestra di Hann in ms") + " " + String(format:"%.1f",detail.windowMS)).font(.footnote)
                Stepper("\(cursor*20) ms",value:$cursor,in:0...max(0,detail.waterfall.count-1))
                let row = detail.waterfall[cursor]
                Chart {
                    ForEach(detail.lowBins.indices,id:\.self) { i in
                        if row.indices.contains(i) { LineMark(x:.value("Hz",detail.lowBins[i]),y:.value("dB",row[i])) }
                    }
                }.chartYScale(domain:-60.0...0.0).frame(height:130)
            }
        } header: { Text(L("Spettrogramma dei bassi")) }
    }
}
