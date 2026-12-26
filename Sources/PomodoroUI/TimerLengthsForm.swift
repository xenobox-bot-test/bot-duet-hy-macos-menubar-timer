import PomodoroCore
import SwiftUI

struct TimerLengthsForm: View {
    @Environment(\.strings) private var strings
    let configuration: TimerConfiguration
    let onChange: (TimerConfiguration) -> Void

    var body: some View {
        VStack(spacing: 6) {
            presets
            minutes(strings("Focus"), configuration.focusDuration, 1...180) { apply(focus: $0) }
            minutes(strings("Short break"), configuration.shortBreakDuration, 1...60) { apply(shortBreak: $0) }
            minutes(strings("Long break"), configuration.longBreakDuration, 1...120) { apply(longBreak: $0) }
            Stepper(
                strings("Long break after \(configuration.focusesPerLongBreak) sessions"),
                value: Binding(
                    get: { configuration.focusesPerLongBreak },
                    set: { apply(focusesPerLongBreak: $0) }
                ),
                in: 1...12
            )
            .accessibilityAdjustable(
                strings("Long break"),
                value: strings("after \(configuration.focusesPerLongBreak) sessions"),
                current: configuration.focusesPerLongBreak,
                in: 1...12
            ) { apply(focusesPerLongBreak: $0) }
            .frame(maxWidth: .infinity, alignment: .leading)
            Toggle(strings("Start breaks automatically"), isOn: Binding(
                get: { configuration.startsBreaksAutomatically },
                set: { apply(startsBreaksAutomatically: $0) }
            ))
            .frame(maxWidth: .infinity, alignment: .leading)
            Toggle(strings("Start focus automatically"), isOn: Binding(
                get: { configuration.startsFocusAutomatically },
                set: { apply(startsFocusAutomatically: $0) }
            ))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var presets: some View {
        HStack {
            Text(strings("Presets"))
            Spacer()
            ForEach(LengthPreset.all, id: \.self) { preset in
                let name = name(of: preset)
                Toggle("\(preset.focusMinutes)/\(preset.shortBreakMinutes)", isOn: Binding(
                    get: { preset.matches(configuration) },
                    set: { _ in onChange(preset.applied(to: configuration)) }
                ))
                .toggleStyle(.button)
                .help(name)
                .accessibilityLabel(name)
            }
        }
    }

    private func name(of preset: LengthPreset) -> String {
        let (focus, rest, long) = (preset.focusMinutes, preset.shortBreakMinutes, preset.longBreakMinutes)
        return strings("Focus \(focus) min, short break \(rest) min, long break \(long) min")
    }

    private func minutes(
        _ title: String,
        _ duration: TimeInterval,
        _ range: ClosedRange<Int>,
        set: @escaping (TimeInterval) -> Void
    ) -> some View {
        let value = Int((duration / 60).rounded())
        return Stepper(
            strings("\(title): \(value) min"),
            value: Binding(get: { value }, set: { set(TimeInterval($0 * 60)) }),
            in: range
        )
        .accessibilityAdjustable(title, value: strings("\(value) min"), current: value, in: range) {
            set(TimeInterval($0 * 60))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func apply(
        focus: TimeInterval? = nil,
        shortBreak: TimeInterval? = nil,
        longBreak: TimeInterval? = nil,
        focusesPerLongBreak: Int? = nil,
        startsBreaksAutomatically: Bool? = nil,
        startsFocusAutomatically: Bool? = nil
    ) {
        onChange(TimerConfiguration(
            focusDuration: focus ?? configuration.focusDuration,
            shortBreakDuration: shortBreak ?? configuration.shortBreakDuration,
            longBreakDuration: longBreak ?? configuration.longBreakDuration,
            focusesPerLongBreak: focusesPerLongBreak ?? configuration.focusesPerLongBreak,
            startsBreaksAutomatically: startsBreaksAutomatically ?? configuration.startsBreaksAutomatically,
            startsFocusAutomatically: startsFocusAutomatically ?? configuration.startsFocusAutomatically
        ))
    }
}
