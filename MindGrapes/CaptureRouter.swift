// ABOUTME: Foreground route queue handed from App Intents to CaptureView across cold and warm launches.
// ABOUTME: Stored pending state avoids losing a Spotlight launch that arrives before the view prepares.

import Foundation
import Observation

/// Where a foreground App Intent wants ``CaptureView`` to land.
enum CaptureDestination: Equatable, Hashable, Sendable {
    case metPerson
    case visitedPlace
    case hadIdea
    case gotRec
    case snapThing
    case saveClipboard

    var formKind: StructuredCaptureFormKind? {
        switch self {
        case .metPerson: .metPerson
        case .visitedPlace: .visitedPlace
        case .hadIdea: .hadIdea
        case .gotRec: .gotRec
        case .snapThing, .saveClipboard: nil
        }
    }
}

/// The subset of shortcut destinations that present a structured capture sheet.
enum StructuredCaptureFormKind: String, Identifiable, Equatable, Sendable {
    case metPerson
    case visitedPlace
    case hadIdea
    case gotRec

    var id: String { rawValue }

    var title: String {
        switch self {
        case .metPerson: "Met Person"
        case .visitedPlace: "Visited Place"
        case .hadIdea: "Had Idea"
        case .gotRec: "Got Rec"
        }
    }
}

/// One pending shortcut route, tagged with a unique id so repeated taps of the
/// same shortcut still trigger observation and cannot double-consume.
struct PendingCaptureRequest: Identifiable, Equatable, Sendable {
    let id: UUID
    let destination: CaptureDestination

    init(id: UUID = UUID(), destination: CaptureDestination) {
        self.id = id
        self.destination = destination
    }
}

/// Coordinates foreground shortcut navigation between `AppIntent.perform()`
/// and `CaptureView`.
@MainActor
@Observable
final class CaptureRouter {
    static let shared = CaptureRouter()

    private(set) var pending: PendingCaptureRequest?

    private init() {}

    func open(_ destination: CaptureDestination) {
        pending = PendingCaptureRequest(destination: destination)
    }

    func consume(_ request: PendingCaptureRequest) {
        if pending?.id == request.id {
            pending = nil
        }
    }
}
