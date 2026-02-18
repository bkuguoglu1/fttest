import SwiftUI

#if os(iOS) || os(tvOS) || os(visionOS)
import UIKit

public struct FocusableTextView: UIViewRepresentable {
    @Binding private var text: String
    @Binding private var isFirstResponder: Bool

    public init(text: Binding<String>, isFirstResponder: Binding<Bool>) {
        self._text = text
        self._isFirstResponder = isFirstResponder
    }

    public func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    public func makeUIView(context: Context) -> UITextView {
        let tv = UITextView()
        tv.delegate = context.coordinator
        tv.font = .preferredFont(forTextStyle: .body)
        tv.backgroundColor = .clear
        tv.isScrollEnabled = true
        tv.textContainerInset = UIEdgeInsets(top: 8, left: 4, bottom: 8, right: 4)
        tv.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return tv
    }

    public func updateUIView(_ uiView: UITextView, context: Context) {
        if uiView.text != text { uiView.text = text }
        if isFirstResponder && !uiView.isFirstResponder {
            uiView.becomeFirstResponder()
        } else if !isFirstResponder && uiView.isFirstResponder {
            uiView.resignFirstResponder()
        }
    }

    public final class Coordinator: NSObject, UITextViewDelegate {
        private let parent: FocusableTextView
        init(parent: FocusableTextView) { self.parent = parent }
        public func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
        }
        public func textViewDidBeginEditing(_ textView: UITextView) {
            if parent.isFirstResponder == false { parent.isFirstResponder = true }
        }
        public func textViewDidEndEditing(_ textView: UITextView) {
            if parent.isFirstResponder == true { parent.isFirstResponder = false }
        }
    }
}
#else
public struct FocusableTextView: View {
    @Binding private var text: String
    @Binding private var isFirstResponder: Bool

    public init(text: Binding<String>, isFirstResponder: Binding<Bool>) {
        self._text = text
        self._isFirstResponder = isFirstResponder
    }

    public var body: some View {
        _ = isFirstResponder
        return TextEditor(text: $text)
    }
}
#endif
