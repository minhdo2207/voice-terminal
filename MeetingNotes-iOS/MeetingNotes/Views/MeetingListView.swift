import SwiftUI
import SwiftData

struct MeetingListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Meeting.date, order: .reverse) private var meetings: [Meeting]

    var body: some View {
        NavigationStack {
            Group {
                if meetings.isEmpty {
                    ContentUnavailableView(
                        "No Meetings Yet",
                        systemImage: "mic.slash",
                        description: Text("Record your first meeting using the Record tab.")
                    )
                } else {
                    List {
                        ForEach(meetings) { meeting in
                            NavigationLink(destination: MeetingDetailView(meeting: meeting)) {
                                MeetingRow(meeting: meeting)
                            }
                        }
                        .onDelete(perform: deleteMeetings)
                    }
                }
            }
            .navigationTitle("Meetings")
        }
    }

    private func deleteMeetings(at offsets: IndexSet) {
        for index in offsets {
            let meeting = meetings[index]
            // Delete audio file
            if !meeting.audioFilePath.isEmpty {
                let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let audioURL = documentsPath.appendingPathComponent(meeting.audioFilePath)
                try? FileManager.default.removeItem(at: audioURL)
            }
            modelContext.delete(meeting)
        }
    }
}

struct MeetingRow: View {
    let meeting: Meeting

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(meeting.title)
                    .font(.headline)

                Spacer()

                if meeting.isProcessing {
                    ProgressView()
                        .controlSize(.small)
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

            if !meeting.summary.isEmpty {
                Text(meeting.summary)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return "\(minutes)m \(seconds)s"
    }
}

#Preview {
    MeetingListView()
        .modelContainer(for: Meeting.self, inMemory: true)
}
