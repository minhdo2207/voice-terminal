import SwiftUI

struct MeetingListView: View {
    @Environment(MeetingStore.self) private var store
    @State private var selectedMeeting: Meeting?

    var body: some View {
        NavigationSplitView {
            List(store.meetings, selection: $selectedMeeting) { meeting in
                MeetingRow(meeting: meeting)
                    .tag(meeting)
                    .contextMenu {
                        Button("Delete", role: .destructive) {
                            store.delete(meeting)
                        }
                    }
            }
            .listStyle(.sidebar)
            .navigationTitle("Meetings")
            .overlay {
                if store.meetings.isEmpty {
                    ContentUnavailableView(
                        "No Meetings",
                        systemImage: "mic.slash",
                        description: Text("Record a meeting to get started.")
                    )
                }
            }
        } detail: {
            if let meeting = selectedMeeting {
                MeetingDetailView(meeting: meeting)
            } else {
                ContentUnavailableView("Select a Meeting", systemImage: "doc.text")
            }
        }
    }
}

struct MeetingRow: View {
    let meeting: Meeting

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(meeting.title)
                    .fontWeight(.medium)
                    .lineLimit(1)
                Spacer()
                if meeting.isProcessing {
                    ProgressView().controlSize(.small)
                }
            }
            HStack {
                Text(meeting.date, format: .dateTime.month().day().hour().minute())
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(formatDuration(meeting.duration))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private func formatDuration(_ d: TimeInterval) -> String {
        "\(Int(d) / 60)m \(Int(d) % 60)s"
    }
}
