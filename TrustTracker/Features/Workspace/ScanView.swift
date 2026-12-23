import SwiftUI

struct ScanView: View {
    let image: UIImage
    @State private var scanning = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        VStack(spacing: 28) {
            Image(uiImage: image)
                .resizable().scaledToFit()
                .overlay {
                    if !reduced {
                        GeometryReader { geo in
                            Rectangle()
                                .fill(Color.rose)
                                .frame(height: 3)
                                .shadow(color: .rose, radius: 10)
                                .background(alignment: .bottom) {
                                    LinearGradient(
                                        colors: [.clear, Color.rose.opacity(0.4)],
                                        startPoint: .top, endPoint: .bottom
                                    )
                                    .frame(height: 70)
                                }
                                .offset(y: scanning ? geo.size.height - 3 : 0)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .padding(22)
            HStack(spacing: 12) {
                ProgressView().tint(.rose)
                Text("Removing background...").font(.headline)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.canvasBase.ignoresSafeArea())
        .onAppear {
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { scanning = true }
        }
    }
}
