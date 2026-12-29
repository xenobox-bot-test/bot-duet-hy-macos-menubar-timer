import SwiftUI

struct FoldingSection<Content: View>: View {
    let title: String
    @Binding var isOpen: Bool
    @ViewBuilder var content: Content

    var body: some View {
        DisclosureGroup(isExpanded: $isOpen) {
            content
        } label: {
            Text(title)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { withAnimation { isOpen.toggle() } }
        }
    }
}
