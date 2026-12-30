import PomodoroCore
import SwiftUI

struct TagChoices: View {
    @Environment(\.strings) private var strings
    let names: [String]
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            ForEach(names, id: \.self) { name in
                Button { text = TagCompletion.finish(text, with: name) } label: {
                    Text(verbatim: "#\(name)").lineLimit(1)
                }
                .buttonStyle(.link)
                .help(strings("Finish the tag"))
            }
        }
    }
}

extension TypedTask {
    func details(today: DueDay, locale: Locale, in strings: Strings) -> String? {
        let details = [
            estimate.map { estimate in strings("Estimated focus sessions: \(estimate)") },
            focusMinutes.map { minutes in strings("\(minutes) min focus") },
            dueDay?.fullText(today: today, locale: locale, in: strings)
        ].compactMap { $0 }
        return details.isEmpty ? nil : details.joined(separator: ", ")
    }
}
