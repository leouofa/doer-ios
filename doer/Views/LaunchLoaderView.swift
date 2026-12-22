import SwiftUI

struct LaunchLoaderView: View {
    let host: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasAppeared = false

    var body: some View {
        ZStack {
            Color("LaunchBackground")
                .ignoresSafeArea()

            // Keep the logo centered at the exact spot used by UILaunchScreen
            // so the handoff from the system launch screen is seamless.
            Image("LaunchLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 112, height: 112)
                .accessibilityHidden(true)

            VStack(spacing: 12) {
                Text("doer")
                    .font(.title2.weight(.bold))
                    .tracking(0.5)
                    .foregroundStyle(.primary)

                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Connecting to \(host)…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .padding(.horizontal, 24)
            }
            .offset(y: 108)
            .opacity(hasAppeared ? 1 : 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Loading doer. Connecting to \(host).")
        .onAppear {
            if reduceMotion {
                hasAppeared = true
            } else {
                withAnimation(.easeOut(duration: 0.22)) {
                    hasAppeared = true
                }
            }
        }
    }
}

#Preview("Light") {
    LaunchLoaderView(host: "localhost:3000")
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    LaunchLoaderView(host: "localhost:3000")
        .preferredColorScheme(.dark)
}
