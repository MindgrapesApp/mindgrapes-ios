// ABOUTME: Value templates for the pre-canned Spotlight and Shortcuts capture moments.
// ABOUTME: Maps form inputs to a validated NoteDraft with structured people, place, and labels.

import Foundation

/// A pre-canned capture moment that compiles down to a standard ``NoteDraft``.
///
/// Keeping the formatting and metadata mapping in the kit lets every template
/// stay host-testable and ensures the app's shortcut forms write the same
/// structured `people`, `placeLabel`, `coordinate`, and `labels` fields the
/// server indexes.
public enum StructuredCapture: Sendable, Equatable {
    case metPerson(
        name: String,
        relationship: String? = nil,
        notes: String? = nil,
        coordinate: Coordinate? = nil,
        placeLabel: String? = nil
    )
    case visitedPlace(
        place: String,
        notes: String? = nil,
        coordinate: Coordinate? = nil
    )
    case hadIdea(
        idea: String,
        topic: String? = nil,
        location: LocationFix? = nil
    )
    case gotRec(
        item: String,
        from: String? = nil,
        notes: String? = nil,
        location: LocationFix? = nil
    )
    case clipboard(
        text: String,
        location: LocationFix? = nil
    )

    /// Converts the moment into a validated ``NoteDraft``, or `nil` when its
    /// primary required field is blank.
    public func noteDraft(now: Date = Date()) -> NoteDraft? {
        switch self {
        case let .metPerson(name, relationship, notes, coordinate, placeLabel):
            guard let person = Person(name: name, relationship: relationship) else { return nil }
            let trimmedPlace = placeLabel?.nonBlank
            var headline = "Met \(person.name)"
            if let relationship = person.relationship {
                headline += " (\(relationship))"
            }
            if let trimmedPlace {
                headline += " at \(trimmedPlace)"
            }
            let content = appendNotes(notes, to: headline)
            return NoteDraft(
                content: content,
                occurredAt: now,
                coordinate: coordinate,
                placeLabel: trimmedPlace,
                people: [person],
                labels: ["person"]
            )

        case let .visitedPlace(place, notes, coordinate):
            guard let trimmedPlace = place.nonBlank else { return nil }
            let content = appendNotes(notes, to: "Visited \(trimmedPlace)")
            return NoteDraft(
                content: content,
                occurredAt: now,
                coordinate: coordinate,
                placeLabel: trimmedPlace,
                labels: ["place"]
            )

        case let .hadIdea(idea, topic, location):
            guard let trimmedIdea = idea.nonBlank else { return nil }
            let prefix = topic?.nonBlank.map { "Idea (\($0))" } ?? "Idea"
            let content = trimmedIdea.contains("\n")
                ? "\(prefix)\n\n\(trimmedIdea)"
                : "\(prefix): \(trimmedIdea)"
            return NoteDraft(
                content: content,
                occurredAt: now,
                coordinate: location?.coordinate,
                placeLabel: location?.placeLabel,
                labels: ["idea"]
            )

        case let .gotRec(item, from, notes, location):
            guard let trimmedItem = item.nonBlank else { return nil }
            let recommender = from.flatMap { Person(name: $0) }
            let headline = recommender.map { "\($0.name) recommended \(trimmedItem)" }
                ?? "Recommendation: \(trimmedItem)"
            let content = appendNotes(notes, to: headline)
            return NoteDraft(
                content: content,
                occurredAt: now,
                coordinate: location?.coordinate,
                placeLabel: location?.placeLabel,
                people: recommender.map { [$0] } ?? [],
                labels: ["recommendation"]
            )

        case let .clipboard(text, location):
            return NoteDraft(
                content: text,
                occurredAt: now,
                coordinate: location?.coordinate,
                placeLabel: location?.placeLabel,
                labels: ["clipboard"]
            )
        }
    }

    private func appendNotes(_ notes: String?, to headline: String) -> String {
        guard let trimmedNotes = notes?.nonBlank else { return headline }
        return "\(headline)\n\n\(trimmedNotes)"
    }
}
