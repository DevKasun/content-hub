import SwiftUI

/// The frame of every editor sheet: a title row with a close button, a scrolling body and a footer row.
/// It draws no background of its own, so the system sheet's material and glass show through.
struct SheetChrome<Body: View, Footer: View>: View {
    let title: String
    var wide: Bool = false
    var onClose: () -> Void
    @ViewBuilder var body_: Body
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title).font(.system(size: 17, weight: .semibold))
                Spacer()
                Button("Close", systemImage: "xmark", action: onClose)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(16)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    body_
                }
                .padding(18)
            }

            Divider()

            HStack(spacing: 8) {
                footer
            }
            .padding(14)
        }
        .frame(width: wide ? 760 : 560)
        .frame(maxHeight: 680)
    }
}

struct FieldLabel: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Theme.muted)
    }
}

struct FieldBlock<Content: View>: View {
    let label: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            FieldLabel(text: label)
            content
        }
    }
}

struct DarkTextField: View {
    var placeholder: String
    @Binding var text: String
    var isInvalid: Bool = false
    var body: some View {
        TextField(placeholder, text: $text)
            .textFieldStyle(.plain)
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(Theme.panel2)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(isInvalid ? Theme.danger : Theme.border, lineWidth: isInvalid ? 1.5 : 1))
    }
}

/// Small red helper text shown under a field when its validation fails.
struct FieldError: View {
    let message: String
    var body: some View {
        Text(message).font(.system(size: 11.5)).foregroundStyle(Theme.danger)
    }
}

struct DarkTextArea: View {
    var placeholder: String
    @Binding var text: String
    var minHeight: CGFloat = 90

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 8).fill(Theme.panel2)
            RoundedRectangle(cornerRadius: 8).stroke(Theme.border, lineWidth: 1)
            TextEditor(text: $text)
                .scrollContentBackground(.hidden)
                .font(.system(size: 13))
                .padding(6)
            if text.isEmpty {
                Text(placeholder)
                    .foregroundStyle(Theme.faint)
                    .font(.system(size: 13))
                    .padding(.horizontal, 10).padding(.vertical, 12)
                    .allowsHitTesting(false)
            }
        }
        .frame(minHeight: minHeight)
    }
}

/// A menu picker over String-valued options, with an optional "" placeholder row (e.g. "Choose a brand").
struct StringPicker: View {
    var placeholder: String? = nil
    @Binding var selection: String
    let options: [(value: String, label: String)]

    private var selectedLabel: String {
        options.first { $0.value == selection }?.label ?? placeholder ?? ""
    }

    var body: some View {
        Menu {
            if let placeholder {
                Button(placeholder) { selection = "" }
            }
            ForEach(options, id: \.value) { opt in
                Button(opt.label) { selection = opt.value }
            }
        } label: {
            HStack(spacing: 6) {
                Text(selectedLabel)
                    .font(.system(size: 13))
                    .foregroundStyle(selection.isEmpty ? Theme.faint : Theme.text)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Theme.faint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(Theme.panel2)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.border, lineWidth: 1))
    }
}
