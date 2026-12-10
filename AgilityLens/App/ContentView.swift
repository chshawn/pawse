import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            Tab("Runs", systemImage: "figure.run") {
                RunHistoryView()
            }

            Tab("Settings", systemImage: "gearshape.fill") {
                SettingsView()
            }
        }
    }
}
