import SwiftUI

enum HomeSheetB: Int, Identifiable {
    case rooms, explore
    var id: Int { rawValue }
}

struct RoomTitleB: View {
    @Environment(Store.self) private var store
    @Environment(\.locale) private var locale
    let choose: () -> Void

    private var sizeLabel: String {
        let r = store.project.room.bounds
        let format = MeasurementFormatter()
        format.locale = locale
        format.unitOptions = .providedUnit
        format.unitStyle = .short
        format.numberFormatter.maximumFractionDigits = 2
        func length(_ metres: Double) -> String {
            format.string(from: Measurement(value: metres, unit: UnitLength.meters))
        }
        return "\(length(r.x1 - r.x0)) × \(length(r.y1 - r.y0))"
    }

    var body: some View {
        Button(action: choose) {
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(store.name).font(.headline).lineLimit(2)
                    Image(systemName: "chevron.down").font(.caption.bold())
                }
                Text(sizeLabel).font(.caption).monospacedDigit().foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Cambia o gestisci le stanze")
    }
}

struct HomeDockB: View {
    @Environment(Store.self) private var store
    @Environment(\.dynamicTypeSize) private var type
    let explore: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Button { store.startEvening() } label: {
                Label("Comincia la serata", systemImage: "moon.stars.fill")
                    .font(.headline).frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
            let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
            layout {
                Button { store.routes.show(.explore) } label: {
                    Label("Visita una sala", systemImage: "door.left.hand.open")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                Button(action: explore) {
                    Label("Esplora", systemImage: "safari")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            .font(.subheadline.weight(.semibold))
        }
        .multilineTextAlignment(.center)
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .frame(maxWidth: 480).padding(.horizontal, 16).padding(.bottom, 8)
    }
}
