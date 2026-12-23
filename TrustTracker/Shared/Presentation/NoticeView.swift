import SwiftUI

struct NoticeView: View {
    let notice: Notice
    let dismiss: () -> Void

    var body: some View {
        ZStack {
            Color.ink.opacity(0.34).ignoresSafeArea()
            VStack(spacing: 20) {
                VStack(spacing: 8) {
                    Text(notice.text)
                        .font(.headline)
                    if let detail = notice.detail {
                        Text(detail)
                            .font(.subheadline)
                            .foregroundStyle(Color.secondaryText)
                            .lineSpacing(2)
                    }
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    if let cancel = notice.cancel {
                        Button(action: dismiss) {
                            Text(cancel).frame(maxWidth: .infinity, minHeight: 48)
                                .background(Color.control, in: Capsule())
                        }
                    }
                    Button {
                        dismiss()
                        notice.action()
                    } label: {
                        Text(notice.primary).frame(maxWidth: .infinity, minHeight: 48)
                            .foregroundStyle(.white)
                            .background(LinearGradient.action, in: Capsule())
                    }
                }
                .font(.system(size: 16, weight: .semibold))
                .buttonStyle(.plain)
            }
            .foregroundStyle(Color.ink)
            .padding(22)
            .frame(maxWidth: 345)
            .background(Color.panel, in: RoundedRectangle(cornerRadius: 26))
            .padding(.horizontal, 20)
        }
        .accessibilityAddTraits(.isModal)
    }
}
