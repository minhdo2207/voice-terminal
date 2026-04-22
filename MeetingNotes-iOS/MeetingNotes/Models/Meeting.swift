import Foundation
import SwiftData

@Model
final class Meeting {
    var id: UUID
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
