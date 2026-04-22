import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            MeetingListView()
                .tabItem {
                    Label("Meetings", systemImage: "list.bullet")
                }

            RecordView()
                .tabItem {
                    Label("Record", systemImage: "mic.fill")
                }

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Meeting.self, inMemory: true)
}
