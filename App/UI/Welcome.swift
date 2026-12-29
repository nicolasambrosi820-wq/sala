import SwiftUI

/// Prima apertura: niente account, si sceglie da dove partire.
struct WelcomeView: View {
    enum Start: Identifiable, CaseIterable { case file, room, build, car, example; var id: Self { self } }
    let go: (Start) -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            if let u = Bundle.main.url(forResource: scheme == .dark ? "inizio_s" : "inizio", withExtension: "webp"), let i = UIImage(contentsOfFile: u.path(percentEncoded: false)) { Image(uiImage: i).resizable().scaledToFit().frame(maxWidth: .infinity).accessibilityHidden(true) }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 8) {
                Text(L("Senti cosa fa la tua stanza")).font(.largeTitle.weight(.bold)).tracking(-0.7).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                Text(L("Carica il file della tua stanza. Sala ti chiede com'è fatto ogni muro e ogni mobile, poi ti dice cosa cambiare.")).font(.body).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
            }.padding(.bottom, 18)
            BigButton(title: L("Carica la tua stanza"), icon: "folder") { go(.file) }
            VStack(spacing: 0) {
                Line(title: L("Guarda un esempio"), value: "", icon: "play.circle") { go(.example) }
                Line(title: L("Metto io le misure"), value: "", icon: "ruler") { go(.room) }
                Line(title: L("Costruisco un sub"), value: "", icon: "wrench.and.screwdriver", last: true) { go(.build) }
            }.padding(.top, 10)
            Text(L("Senza account. Resta tutto sul tuo dispositivo.")).font(.footnote).foregroundStyle(Theme.soft).padding(.top, 8)
        }
        .padding(.horizontal, 24).padding(.vertical, 12).frame(maxWidth: 560).frame(maxWidth: .infinity, maxHeight: .infinity).background(Theme.back)
    }
}
