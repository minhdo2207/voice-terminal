import SwiftUI
import SwiftData

@main
struct MeetingNotesApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: Meeting.self)
    }
}
