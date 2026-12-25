import SwiftUI

/// Prima apertura: niente account, si sceglie da dove partire.
struct WelcomeView: View {
    enum Start: Identifiable, CaseIterable { case room, photo, build, car; var id: Self { self } }
    let go: (Start) -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            if let u = Bundle.main.url(forResource: scheme == .dark ? "inizio_s" : "inizio", withExtension: "webp"), let i = UIImage(contentsOfFile: u.path(percentEncoded: false)) { Image(uiImage: i).resizable().scaledToFit().frame(maxWidth: .infinity).accessibilityHidden(true) }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 8) {
                Text(L("Senti cosa fa la tua stanza")).font(.system(size: 34, weight: .bold)).tracking(-0.7).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                Text(L("Metti misure e casse. Sala ti dice cosa non va e la mossa che conta di più.")).font(.system(size: 17)).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
            }.padding(.bottom, 18)
            BigButton(title: L("Inizia")) { go(.room) }
            VStack(spacing: 0) {
                Line(title: L("Parto da una foto"), value: "", icon: "camera") { go(.photo) }
                Line(title: L("Costruisco un sub"), value: "", icon: "wrench.and.screwdriver") { go(.build) }
                Line(title: L("La mia auto"), value: "", icon: "car.side", last: true) { go(.car) }
            }.padding(.top, 10)
            Text(L("Senza account. Resta tutto sul tuo dispositivo.")).font(.system(size: 13)).foregroundStyle(Theme.soft).padding(.top, 8)
        }
        .padding(.horizontal, 24).padding(.vertical, 12).frame(maxWidth: 560).frame(maxWidth: .infinity, maxHeight: .infinity).background(Theme.back)
    }
}
