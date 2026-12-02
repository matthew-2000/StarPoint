import SwiftUI

// Building blocks for the match and player editors: grouped surface cards with
// visible labels, large tap targets and night-court accents instead of a plain Form.

/// One titled group of fields on a surface card, with an optional explanation below.
struct EditorSection<Content: View>: View {
    let title: String
    var footer: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.scoreboard(.subheadline, weight: .bold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous).strokeBorder(Theme.line, lineWidth: 0.5))
            if let footer {
                Text(footer).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
        }
    }
}

/// Hairline between rows of an editor card.
struct EditorDivider: View {
    var body: some View {
        Rectangle().fill(Theme.line).frame(height: 0.5).padding(.leading, 16).accessibilityHidden(true)
    }
}

/// A label on the left and a control on the right; stacks vertically at accessibility sizes.
struct EditorRow<Control: View>: View {
    let title: String
    @ViewBuilder var control: Control
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title).font(.subheadline.weight(.semibold))
                    control
                }
            } else {
                HStack(spacing: 12) {
                    Text(title).font(.subheadline.weight(.semibold)).layoutPriority(1)
                    Spacer(minLength: 8)
                    control
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
    }
}

/// A text field with its label always visible above it.
struct EditorTextField: View {
    let title: String
    @Binding var text: String
    var prompt: String = ""
    var multiline = false
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Group {
                if multiline {
                    TextField(prompt, text: $text, axis: .vertical).lineLimit(3...8)
                } else {
                    TextField(prompt, text: $text)
                }
            }
            .font(.body)
            .keyboardType(keyboard)
            .textContentType(contentType)
            .accessibilityLabel(title)
        }
        .padding(.horizontal, 16).padding(.vertical, 11)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
    }
}

/// A labelled toggle row tinted with the interface accent.
struct EditorToggle: View {
    let title: String
    @Binding var isOn: Bool
    var body: some View {
        Toggle(isOn: $isOn) { Text(title).font(.subheadline.weight(.semibold)) }
            .tint(Theme.accent)
            .padding(.horizontal, 16).padding(.vertical, 8)
            .frame(minHeight: 52)
    }
}

/// A menu that shows the current choice next to its label, so the value wraps instead of truncating.
struct EditorMenuRow<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [(value: Value, label: String)]

    private var current: String { options.first(where: { $0.value == selection })?.label ?? "—" }

    var body: some View {
        Menu {
            Picker(title, selection: $selection) {
                ForEach(options, id: \.value) { option in Text(option.label).tag(option.value) }
            }
        } label: {
            EditorRow(title: title) {
                HStack(spacing: 6) {
                    Text(current).font(.subheadline).foregroundStyle(.primary).multilineTextAlignment(.trailing)
                    Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(current)
    }
}

/// A number with large minus and plus buttons, in scoreboard type.
struct EditorCounter: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step = 1
    var tint: Color = Theme.accent

    var body: some View {
        HStack(spacing: 4) {
            button("minus", enabled: value - step >= range.lowerBound) { value -= step }
                .accessibilityHidden(true)
            Text("\(value)")
                .font(.scoreboard(.title2, weight: .black)).monospacedDigit()
                .foregroundStyle(tint)
                .frame(minWidth: 40)
                .contentTransition(.numericText())
                .accessibilityHidden(true)
            button("plus", enabled: value + step <= range.upperBound) { value += step }
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(value)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if value + step <= range.upperBound { value += step }
            case .decrement: if value - step >= range.lowerBound { value -= step }
            @unknown default: break
            }
        }
    }

    private func button(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(enabled ? Color.primary : Color.secondary.opacity(0.4))
                .frame(width: 36, height: 36)
                .background(Theme.sunken, in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// Mutually exclusive choices as large chips; the selected one carries a check, not only colour.
struct EditorChoiceGrid<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [(value: Value, label: String)]
    var isEnabled = true
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 1 : 2)
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(options, id: \.value) { option in
                let selected = option.value == selection
                Button { selection = option.value } label: {
                    HStack(spacing: 6) {
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .font(.subheadline.weight(.semibold))
                        Text(option.label).font(.subheadline.weight(.semibold))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(selected ? Theme.night : Color.primary)
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                    .background(selected ? Theme.lime : Theme.sunken, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? [.isSelected] : [])
            }
        }
        .padding(12)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.5)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}
