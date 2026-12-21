import SwiftUI

struct ContentView: View {
    @State private var store = DoerStore()

    var body: some View {
        RootSplitView()
            .environment(store)
    }
}

#Preview {
    ContentView()
}
