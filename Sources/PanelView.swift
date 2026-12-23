import SwiftUI

enum Theme {
    static let ground = Color(red: 0.027, green: 0.035, blue: 0.051)
    static let raised = Color(red: 0.082, green: 0.102, blue: 0.137)
    static let line = Color.white.opacity(0.1)
    static let ice = Color(red: 0.918, green: 0.957, blue: 1)
    static let blue = Color(red: 0.27, green: 0.56, blue: 1)
    static let text = Color(red: 0.94, green: 0.96, blue: 0.985)
    static let quiet = Color(red: 0.62, green: 0.68, blue: 0.77)
}

struct PanelView: View {
    @ObservedObject var keeper: Keeper
    var quit: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                EyeView(isOpen: keeper.isOn)
                Spacer()
                Switch(isOn: keeper.isOn, scale: 1.45, label: "Keep this Mac awake") { keeper.toggle() }
                    .disabled(keeper.isBusy)
            }
            Text(keeper.title)
                .font(.system(size: 27, weight: .bold))
                .tracking(-0.6)
                .foregroundStyle(Theme.text)
                .padding(.top, 14)
            Text(keeper.detail)
                .font(.system(size: 14))
                .foregroundStyle(Theme.quiet)
                .lineSpacing(2)
                .frame(maxWidth: .infinity, minHeight: 40, maxHeight: 40, alignment: .topLeading)
                .padding(.top, 5)

            VStack(alignment: .leading, spacing: 18) {
                row("Also with the lid closed", isOn: keeper.withLidClosed) { keeper.setLidClosed(!keeper.withLidClosed) }
                    .disabled(keeper.isBusy)
                VStack(alignment: .leading, spacing: 10) {
                    label("Switch off after")
                    HourPicker(value: keeper.hours, choose: keeper.setHours)
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        label("Stop at \(keeper.batteryLimit) % battery")
                        Spacer()
                        if let battery = keeper.battery {
                            Text("Now \(battery.percent) %")
                                .font(.system(size: 13)).monospacedDigit().foregroundStyle(Theme.quiet)
                        }
                    }
                    LimitSlider(value: keeper.batteryLimit, choose: keeper.setBatteryLimit)
                }
                row("Start at login", isOn: keeper.startsAtLogin) { keeper.setStartsAtLogin(!keeper.startsAtLogin) }
            }
            .padding(.vertical, 18)
            .overlay(alignment: .top) { Theme.line.frame(height: 1) }
            .overlay(alignment: .bottom) { Theme.line.frame(height: 1) }
            .padding(.top, 16)

            HStack {
                Text("Blue Awake").font(.system(size: 13)).foregroundStyle(Theme.quiet)
                Spacer()
                Button("Quit", action: quit)
                    .buttonStyle(QuietButton())
            }
            .padding(.top, 12)
        }
        .padding(EdgeInsets(top: 22, leading: 22, bottom: 14, trailing: 22))
        .frame(width: 320)
        .background(Theme.ground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.line))
        .animation(.easeInOut(duration: 0.28), value: keeper.isOn)
        .environment(\.colorScheme, .dark)
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.system(size: 14, weight: .medium)).monospacedDigit().foregroundStyle(Theme.text)
    }

    private func row(_ text: String, isOn: Bool, flip: @escaping () -> Void) -> some View {
        HStack {
            label(text)
            Spacer()
            Switch(isOn: isOn, scale: 1, label: text, flip: flip)
        }
    }
}

private struct Switch: View {
    var isOn: Bool
    var scale: CGFloat
    var label: String
    var flip: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: flip) {
            RoundedRectangle(cornerRadius: 9 * scale, style: .continuous)
                .fill(isOn ? Theme.blue : Theme.raised)
                .overlay(RoundedRectangle(cornerRadius: 9 * scale, style: .continuous).strokeBorder(isOn ? .clear : Theme.line))
                .overlay(alignment: isOn ? .trailing : .leading) {
                    RoundedRectangle(cornerRadius: 6.5 * scale, style: .continuous)
                        .fill(isOn ? Color.white : Theme.quiet)
                        .frame(width: 20 * scale, height: 20 * scale)
                        .padding(3 * scale)
                }
                .frame(width: 46 * scale, height: 26 * scale)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.55)
        .animation(.easeOut(duration: 0.18), value: isOn)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

private struct HourPicker: View {
    var value: Int
    var choose: (Int) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Keeper.hours, id: \.self) { hours in
                let chosen = hours == value
                Button { choose(hours) } label: {
                    Text(hours == 0 ? "Never" : "\(hours) h")
                        .font(.system(size: 14, weight: chosen ? .semibold : .regular))
                        .foregroundStyle(chosen ? Theme.ground : Theme.text)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background(chosen ? Theme.ice : .clear, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Theme.raised, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }
}

private struct LimitSlider: View {
    var value: Int
    var choose: (Int) -> Void
    private let range = 5...50
    private let step = 5

    var body: some View {
        GeometryReader { space in
            let knob: CGFloat = 20
            let track = space.size.width - knob
            let x = track * CGFloat(value - range.lowerBound) / CGFloat(range.upperBound - range.lowerBound)
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.raised).frame(height: 6)
                Capsule().fill(Theme.blue).frame(width: x + knob / 2, height: 6)
                Circle().fill(.white).frame(width: knob, height: knob).offset(x: x)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                let part = min(1, max(0, (drag.location.x - knob / 2) / track))
                let raw = CGFloat(range.lowerBound) + part * CGFloat(range.upperBound - range.lowerBound)
                let next = Int((raw / CGFloat(step)).rounded()) * step
                if next != value { choose(next) }
            })
        }
        .frame(height: 28)
        .accessibilityElement()
        .accessibilityLabel("Battery limit")
        .accessibilityValue("\(value) percent")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: choose(min(range.upperBound, value + step))
            case .decrement: choose(max(range.lowerBound, value - step))
            @unknown default: break
            }
        }
    }
}

private struct QuietButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(Theme.raised.opacity(configuration.isPressed ? 0.6 : 1), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}
