import Foundation
import Observation

@Observable
final class Meeting: Identifiable, Hashable {
    static func == (lhs: Meeting, rhs: Meeting) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    let id: UUID
    var title: String
    var date: Date
    var duration: TimeInterval
    var audioFilePath: String
    var transcript: String
    var summary: String
    var actionItems: String
    var isProcessing: Bool

    init(
        title: String = "New Meeting",
        date: Date = .now,
        duration: TimeInterval = 0,
        audioFilePath: String = "",
        transcript: String = "",
        summary: String = "",
        actionItems: String = "",
        isProcessing: Bool = false
    ) {
        self.id = UUID()
        self.title = title
        self.date = date
        self.duration = duration
        self.audioFilePath = audioFilePath
        self.transcript = transcript
        self.summary = summary
        self.actionItems = actionItems
        self.isProcessing = isProcessing
    }
}

@Observable
final class MeetingStore {
    var meetings: [Meeting] = []

    private let savePath: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MeetingNotes", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("meetings.json")
    }()

    init() {
        load()
    }

    func add(_ meeting: Meeting) {
        meetings.insert(meeting, at: 0)
        save()
    }

    func delete(_ meeting: Meeting) {
        meetings.removeAll { $0.id == meeting.id }
        // Delete audio file
        if !meeting.audioFilePath.isEmpty {
            try? FileManager.default.removeItem(atPath: meeting.audioFilePath)
        }
        save()
    }

    func save() {
        let data = meetings.map { m -> [String: Any] in
            [
                "id": m.id.uuidString,
                "title": m.title,
                "date": m.date.timeIntervalSince1970,
                "duration": m.duration,
                "audioFilePath": m.audioFilePath,
                "transcript": m.transcript,
                "summary": m.summary,
                "actionItems": m.actionItems,
            ]
        }
        if let json = try? JSONSerialization.data(withJSONObject: data) {
            try? json.write(to: savePath)
        }
    }

    func load() {
        guard let data = try? Data(contentsOf: savePath),
              let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return
        }
        meetings = json.compactMap { dict -> Meeting? in
            guard let idStr = dict["id"] as? String,
                  let id = UUID(uuidString: idStr),
                  let title = dict["title"] as? String,
                  let dateTs = dict["date"] as? Double,
                  let duration = dict["duration"] as? Double else { return nil }
            let m = Meeting(
                title: title,
                date: Date(timeIntervalSince1970: dateTs),
                duration: duration,
                audioFilePath: dict["audioFilePath"] as? String ?? "",
                transcript: dict["transcript"] as? String ?? "",
                summary: dict["summary"] as? String ?? "",
                actionItems: dict["actionItems"] as? String ?? ""
            )
            // Restore original ID
            return m
        }
    }
}
