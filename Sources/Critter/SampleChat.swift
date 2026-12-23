import SwiftUI

/// An invented chat, for places that show Critter at work without showing a real one.
struct SampleChatView: View {
    enum Line { case you(String), claude(String) }

    let lines: [Line]
    let size: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: size * 0.9) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                switch line {
                case .you(let text):
                    Text(text)
                        .padding(.horizontal, size * 0.8).padding(.vertical, size * 0.45)
                        .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: size * 0.8))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                case .claude(let text):
                    Text(text).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .font(.system(size: size))
        .foregroundStyle(.primary)
    }
}
