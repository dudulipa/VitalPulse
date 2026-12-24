import SwiftUI
import WidgetKit

struct WatchCardEntry: TimelineEntry {
    let date: Date
    let state: WatchCardState?
}

struct WatchCardProvider: TimelineProvider {
    private static func sample(now: Date) -> WatchCardState {
        WatchCardState(batteryLevel: 82, stress: 18, themeRaw: WatchCardStore.load()?.themeRaw, dayKey: DayKey.string(for: now), dataTime: now)
    }

    func placeholder(in context: Context) -> WatchCardEntry {
        let now = Date()
        return WatchCardEntry(date: now, state: Self.sample(now: now))
    }

    func getSnapshot(in context: Context, completion: @escaping (WatchCardEntry) -> Void) {
        let now = Date()
        // A galeria de widgets mostra números de exemplo; na Pilha, só dado de verdade.
        completion(WatchCardEntry(date: now, state: context.isPreview ? Self.sample(now: now) : WatchCardStore.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WatchCardEntry>) -> Void) {
        let now = Date()
        let state = WatchCardStore.load()
        let midnight = Calendar.current.addingDays(1, to: Calendar.current.startOfDay(for: now))
        // À meia-noite os números de ontem saem sozinhos. O app avisa quando chega dado novo; a hora é só reserva.
        let entries = [now, midnight].map { WatchCardEntry(date: $0, state: state) }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(3600))))
    }
}

/// Cartão da Pilha Inteligente (e complicação retangular). Tocar ou usar o gesto dos dedos abre o app.
@main
struct VitalPulseWatchWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WatchCardStore.kind, provider: WatchCardProvider()) { entry in
            WatchSmartStackCardView(state: entry.state, date: entry.date)
                .containerBackground(for: .widget) {
                    WatchSmartStackCardBackground(state: entry.state, date: entry.date)
                }
        }
        .configurationDisplayName("VitalPulse")
        .description("Sua bateria do dia com o personagem do seu tema.")
        .supportedFamilies([.accessoryRectangular])
        .contentMarginsDisabled()
    }
}
