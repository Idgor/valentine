import SwiftUI

struct LegalSheet: View {
    let page: LegalPage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ForEach(page.sections.indices, id: \.self) { index in
                        let section = page.sections[index]
                        VStack(alignment: .leading, spacing: 6) {
                            Text(section.title)
                                .font(.headline)
                                .accessibilityAddTraits(.isHeader)
                            Text(section.text)
                                .lineSpacing(4)
                                .foregroundStyle(Color.ink.opacity(0.83))
                        }
                    }
                }
                .frame(maxWidth: 640, alignment: .leading)
                .padding(22)
            }
            .frame(maxWidth: .infinity)
            .background(Color.canvasBase.ignoresSafeArea())
            .navigationTitle(page.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .preferredColorScheme(.light)
    }
}
