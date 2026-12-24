import SwiftUI

struct ExportMenu: View {
    let transparent: Bool
    let completion: (ExportFormat?) -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.ink.opacity(0.34).ignoresSafeArea().onTapGesture { completion(nil) }
            VStack(spacing: 0) {
                Color.clear.firstLook(.export)
                choices
            }
        }
    }

    private var choices: some View {
        VStack(spacing: 10) {
            MainAction(title: transparent ? "PNG (transparent)" : "PNG", height: 54) { completion(.png) }
            Button {
                completion(.jpg)
            } label: {
                Text("JPG").frame(maxWidth: .infinity, minHeight: 54)
                    .background(Color.control, in: Capsule())
            }
            Button {
                completion(nil)
            } label: {
                Text("Cancel").frame(maxWidth: .infinity, minHeight: 46).contentShape(Rectangle())
            }
        }
        .font(.headline)
        .buttonStyle(.plain)
        .padding(20)
        .frame(maxWidth: 520)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 28))
        .padding(12)
        .accessibilityAddTraits(.isModal)
    }
}
