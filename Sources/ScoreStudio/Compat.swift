import SwiftUI
import AppKit

// Compatibility layer so the app runs on macOS 13 Ventura (e.g. Intel Macs from 2017
// that cannot upgrade to Sonoma). On macOS 14+ the native SwiftUI APIs are used.

extension View {
    /// Two-value onChange (old, new) that also works on macOS 13.
    @ViewBuilder
    func onChangeCompat<V: Equatable>(of value: V, perform action: @escaping (V, V) -> Void) -> some View {
        #if compiler(>=5.9)
        if #available(macOS 14.0, *) {
            self.onChange(of: value) { old, new in action(old, new) }
        } else {
            self.modifier(OnChangeOldNew(value: value, action: action))
        }
        #else
        self.modifier(OnChangeOldNew(value: value, action: action))
        #endif
    }

    @ViewBuilder
    func focusEffectDisabledCompat() -> some View {
        #if compiler(>=5.9)
        if #available(macOS 14.0, *) {
            self.focusEffectDisabled()
        } else {
            self
        }
        #else
        self
        #endif
    }

    /// Right-hand inspector panel. Uses `.inspector` on macOS 14+, a plain side column on macOS 13.
    @ViewBuilder
    func inspectorCompat<C: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> C) -> some View {
        #if compiler(>=5.9)
        if #available(macOS 14.0, *) {
            self.inspector(isPresented: isPresented) {
                content().inspectorColumnWidth(min: 300, ideal: 340, max: 460)
            }
        } else {
            legacyInspector(isPresented: isPresented, content: content)
        }
        #else
        legacyInspector(isPresented: isPresented, content: content)
        #endif
    }

    private func legacyInspector<C: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> C) -> some View {
        HStack(spacing: 0) {
            self.frame(maxWidth: .infinity, maxHeight: .infinity)
            if isPresented.wrappedValue {
                Divider()
                content().frame(minWidth: 300, idealWidth: 340, maxWidth: 460, maxHeight: .infinity)
            }
        }
    }

    /// Keyboard shortcuts for a list. Uses `.onKeyPress` on macOS 14+, an AppKit key monitor on macOS 13.
    @ViewBuilder
    func keyHandlerCompat(_ handler: @escaping (CompatKey) -> Bool) -> some View {
        #if compiler(>=5.9)
        if #available(macOS 14.0, *) {
            self
                .onKeyPress(.space) { handler(.space) ? .handled : .ignored }
                .onKeyPress(.return) { handler(.return) ? .handled : .ignored }
                .onKeyPress(.leftArrow) { handler(.left) ? .handled : .ignored }
                .onKeyPress(.rightArrow) { handler(.right) ? .handled : .ignored }
                .onKeyPress(characters: CharacterSet(charactersIn: "fFaA")) { press in
                    handler(.char(Character(press.characters.lowercased()))) ? .handled : .ignored
                }
        } else {
            self.modifier(LegacyKeyMonitor(handler: handler))
        }
        #else
        self.modifier(LegacyKeyMonitor(handler: handler))
        #endif
    }
}

enum CompatKey: Equatable {
    case space, `return`, left, right
    case char(Character)
}

private struct OnChangeOldNew<V: Equatable>: ViewModifier {
    let value: V
    let action: (V, V) -> Void
    @State private var previous: V?

    func body(content: Content) -> some View {
        content
            .onAppear { previous = value }
            .onChange(of: value) { new in
                let old = previous ?? new
                previous = new
                action(old, new)
            }
    }
}

private struct LegacyKeyMonitor: ViewModifier {
    let handler: (CompatKey) -> Bool
    @State private var monitor: Any?

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard monitor == nil else { return }
                monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    // Don't steal keys while the user is typing in a text field (search, prompts…).
                    if let responder = event.window?.firstResponder, responder is NSText { return event }
                    if !event.modifierFlags.intersection([.command, .control, .option]).isEmpty { return event }
                    let key: CompatKey?
                    switch event.keyCode {
                    case 49: key = .space
                    case 36, 76: key = .return
                    case 123: key = .left
                    case 124: key = .right
                    default:
                        if let c = event.charactersIgnoringModifiers?.lowercased().first, c == "f" || c == "a" {
                            key = .char(c)
                        } else { key = nil }
                    }
                    if let key, handler(key) { return nil }
                    return event
                }
            }
            .onDisappear {
                if let monitor { NSEvent.removeMonitor(monitor) }
                monitor = nil
            }
    }
}
