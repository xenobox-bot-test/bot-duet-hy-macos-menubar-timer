import PomodoroCore
import SwiftUI

struct FocusForecastView: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    let controller: TimerController
    let tracker: Tracker

    var body: some View {
        if let forecast = FocusForecast(data: tracker.data, timer: controller.timer, now: controller.now) {
            Text(forecast.text(at: controller.now, locale: locale, timeZone: timeZone, in: strings))
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help(strings("Counts the estimated focus sessions of your open tasks and the breaks between them"))
        }
    }
}
