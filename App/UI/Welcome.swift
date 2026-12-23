import SwiftUI

/// Prima apertura: niente account, si sceglie da dove partire.
struct WelcomeView: View {
    enum Start: Identifiable, CaseIterable { case room, photo, build, car; var id: Self { self } }
    let go: (Start) -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Benvenuto in Sala").font(.largeTitle.weight(.bold))
                    Text("Scopri come suonano i bassi da te e cosa fare per sistemarli.").font(.title3).foregroundStyle(Color.secondary)
                }
                VStack(spacing: 12) { ForEach(Start.allCases) { s in Button { go(s) } label: { row(s) }.buttonStyle(.plain) } }
                Label("Senza account. I progetti restano sul tuo dispositivo.", systemImage: "lock.fill").font(.subheadline).foregroundStyle(Color.secondary)
            }
            .padding(24).padding(.top, 36).frame(maxWidth: 560).frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: UIColor(hex: 0xEEF0F3))).preferredColorScheme(.light)
    }
    private func row(_ s: Start) -> some View {
        let t: (String, String, String, Color) = switch s {
        case .room: ("La mia stanza", "Metti misure e casse, il resto lo calcola Sala", "square.split.bottomrightquarter", .blue)
        case .photo: ("Parto da una foto", "Quattro punti sulla parete e la stanza è pronta", "camera.fill", .teal)
        case .build: ("Costruisco un sub", "Altoparlante, misure, tagli e montaggio", "hammer.fill", .orange)
        case .car: ("La mia auto", "Casse, sub e cavi giusti", "car.side.fill", .purple)
        }
        return HStack(spacing: 15) {
            Image(systemName: t.2).font(.system(size: 21, weight: .semibold)).foregroundStyle(Color.white).frame(width: 50, height: 50).background(RoundedRectangle(cornerRadius: 14).fill(t.3))
            VStack(alignment: .leading, spacing: 2) { Text(t.0).font(.headline).foregroundStyle(Color.primary); Text(t.1).font(.subheadline).foregroundStyle(Color.secondary).fixedSize(horizontal: false, vertical: true) }
            Spacer(minLength: 0); Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.secondary)
        }
        .padding(16).background(RoundedRectangle(cornerRadius: 22).fill(Color.white)).contentShape(.rect)
    }
}
