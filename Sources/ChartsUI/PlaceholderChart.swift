import SwiftUI

public struct PlaceholderChart: View {
    public init() {}
    public var body: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Color.gray.opacity(0.1))
            .overlay(Text("Chart"))
            .frame(height: 160)
    }
}
