import SwiftUI

extension View {
    func accessibilityAdjustable(
        _ label: String,
        value: String,
        current: Int,
        in range: ClosedRange<Int>,
        onChange: @escaping (Int) -> Void
    ) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityValue(value)
            .accessibilityAdjustableAction { direction in
                let next = direction == .increment ? current + 1 : current - 1
                if range.contains(next) { onChange(next) }
            }
    }
}
