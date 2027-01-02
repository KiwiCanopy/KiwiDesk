import KiwiDeskCore
import SwiftUI

/// A chip of the Clipboard side's filter line, for the pointer.
enum ClipboardChip: Hashable {
    case kind(ClipboardKind)
    case fileType
    case span
}

/// The line under the field (#4167): Text, Images, Files and the
/// files' type lead, the date chip trails. A chip that is on has the
/// View side's filled check and semibold name, never an accent fill.
struct ClipboardChips: View {
    @ObservedObject var model: JumpModel
    @Environment(\.kiwiHubPaint) private var paint

    static let height: CGFloat = 34

    private var filters: ClipboardFilters {
        model.clipboard?.filters ?? ClipboardFilters()
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(ClipboardKind.allCases, id: \.self, content: chip)
            if filters.kinds.contains(.files) { fileType }
            Spacer(minLength: 12)
            span
        }
        .padding(.horizontal, JumpPanelView.fieldInset)
        .frame(height: Self.height)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(ClipboardText.filterName)
    }

    private func chip(_ kind: ClipboardKind) -> some View {
        let isOn = filters.kinds.contains(kind)
        let chip = ClipboardChip.kind(kind)
        return Button {
            model.filterClipboard { $0.toggle(kind) }
        } label: {
            face(ClipboardText.kind(kind), isOn: isOn, chip: chip)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .accessibilityLabel(ClipboardText.kind(kind))
        .accessibilityAddTraits(isOn ? [.isToggle, .isSelected] : .isToggle)
        .hovers(chip, in: model)
    }

    /// It belongs to Files and is there only beside it (#4640).
    private var fileType: some View {
        menu(
            .fileType,
            name: ClipboardText.fileTypeName,
            options: [nil] + ClipboardFileType.allCases,
            value: filters.fileType,
            title: ClipboardText.fileType
        ) { type in model.filterClipboard { $0.pick(type) } }
    }

    private var span: some View {
        menu(
            .span,
            name: ClipboardText.spanName,
            options: ClipboardSpan.allCases,
            value: filters.span,
            title: ClipboardText.span
        ) { span in model.filterClipboard { $0.span = span } }
    }

    /// A chip that opens its choices, the first of which filters
    /// nothing.
    private func menu<Value: Hashable>(
        _ chip: ClipboardChip,
        name: String,
        options: [Value],
        value: Value,
        title: @escaping (Value) -> String,
        pick: @escaping @MainActor (Value) -> Void
    ) -> some View {
        Menu {
            Picker(name, selection: Binding(get: { value }, set: pick)) {
                ForEach(options, id: \.self) { Text(title($0)).tag($0) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            face(
                title(value),
                isOn: value != options.first,
                chip: chip,
                opens: true
            )
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .focusable(false)
        .accessibilityLabel(name)
        .accessibilityValue(title(value))
        .hovers(chip, in: model)
    }

    private func face(
        _ name: String,
        isOn: Bool,
        chip: ClipboardChip,
        opens: Bool = false
    ) -> some View {
        let isLifted = model.hover == .clipChip(chip)
        return HStack(spacing: 4) {
            if isOn { Image(systemName: "checkmark.circle.fill") }
            Text(name)
                .fontWeight(.semibold)
                .hidden()
                .overlay {
                    Text(name)
                        .fontWeight(isOn ? .semibold : .regular)
                        .fixedSize()
                }
            if opens {
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
            }
        }
        .font(ViewChip.font)
        .foregroundStyle(
            isLifted
                ? paint.hoverInk.map { AnyShapeStyle($0) }
                    ?? AnyShapeStyle(.primary)
                : AnyShapeStyle(.primary)
        )
        .lineLimit(1)
        .padding(.horizontal, 10)
        .padding(.vertical, 3)
        .background(
            Capsule()
                .fill(
                    isLifted
                        ? paint.fill(paint.chipHover) : AnyShapeStyle(.clear)
                )
                .overlay(Capsule().strokeBorder(.separator))
        )
        .contentShape(Capsule())
    }
}

extension View {
    @MainActor
    fileprivate func hovers(
        _ chip: ClipboardChip,
        in model: JumpModel
    ) -> some View {
        onContinuousHover { phase in
            if case .active = phase {
                model.hoverClipboard(
                    .clipChip(chip),
                    pointer: model.currentPointer()
                )
            } else {
                model.endHover(.clipChip(chip))
            }
        }
    }
}
