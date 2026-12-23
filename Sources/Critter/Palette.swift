import CritterCore
import SwiftUI

enum Palette {
    static func color(_ state: ChatState) -> Color {
        switch state {
        case .needsYou: Color(.sRGB, red: 0.76, green: 0.23, blue: 0.13)
        case .failed: Color(.sRGB, red: 0.25, green: 0.38, blue: 0.51)
        case .finished: Color(.sRGB, red: 0.29, green: 0.43, blue: 0.17)
        case .working, .resting: Color(.sRGB, red: 0.42, green: 0.42, blue: 0.46)
        }
    }
}
