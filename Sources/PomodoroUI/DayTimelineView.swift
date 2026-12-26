import PomodoroCore
import SwiftUI

struct DayTimelineView: View {
    @Environment(\.strings) private var strings
    @Environment(\.locale) private var locale
    let timeline: DayTimeline

    var body: some View {
        let start = timeline.startText(locale: locale)
        let end = timeline.endText(locale: locale)
        VStack(spacing: 2) {
            Canvas { context, size in
                for block in timeline.blocks {
                    let frame = CGRect(
                        x: block.position * size.width,
                        y: 0,
                        width: max(2, block.length * size.width - 1),
                        height: size.height
                    )
                    context.fill(Path(frame), with: .color(block.phase.tint))
                }
            }
            .background(Color.primary.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 3))
            .frame(height: 12)
            HStack {
                Text(start)
                Spacer()
                Text(end)
            }
            .font(.caption)
            .monospacedDigit()
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(strings("Sessions from \(start) to \(end)"))
        .accessibilityAddTraits(.isStaticText)
    }
}
