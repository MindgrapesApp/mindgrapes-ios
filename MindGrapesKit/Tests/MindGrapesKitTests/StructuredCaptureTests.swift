// ABOUTME: Proves StructuredCapture builds validated NoteDrafts with expected text, people, labels, and location.
// ABOUTME: Host-testable value mapping for the pre-canned Shortcuts and Spotlight capture forms.

import Foundation
import Testing

@testable import MindGrapesKit

@Suite("StructuredCapture")
struct StructuredCaptureTests {
    private let sampleCoordinate = Coordinate(latitude: 37.7749, longitude: -122.4194)!
    private let fixedNow = Date(timeIntervalSince1970: 1_750_000_000)

    // MARK: - Blank input rejection

    @Test func blankRequiredInputsReturnNil() {
        #expect(StructuredCapture.metPerson(name: "   \n\t ").noteDraft(now: fixedNow) == nil)
        #expect(StructuredCapture.visitedPlace(place: "   ").noteDraft(now: fixedNow) == nil)
        #expect(StructuredCapture.hadIdea(idea: "\n  ").noteDraft(now: fixedNow) == nil)
        #expect(StructuredCapture.gotRec(item: "  \t ").noteDraft(now: fixedNow) == nil)
        #expect(StructuredCapture.clipboard(text: "   \n").noteDraft(now: fixedNow) == nil)
    }

    // MARK: - metPerson

    @Test func metPersonWithNameOnly() {
        let draft = StructuredCapture.metPerson(name: "  Alex Rivera  ").noteDraft(now: fixedNow)
        #expect(draft?.content == "Met Alex Rivera")
        #expect(draft?.occurredAt == fixedNow)
        #expect(draft?.people == [Person(name: "Alex Rivera")!])
        #expect(draft?.labels == ["person"])
        #expect(draft?.coordinate == nil)
        #expect(draft?.placeLabel == nil)
    }

    @Test func metPersonWithRelationship() {
        let draft = StructuredCapture.metPerson(
            name: "Alex Rivera",
            relationship: "  iOS dev  "
        ).noteDraft(now: fixedNow)
        #expect(draft?.content == "Met Alex Rivera (iOS dev)")
        #expect(draft?.people == [Person(name: "Alex Rivera", relationship: "iOS dev")!])
        #expect(draft?.labels == ["person"])
    }

    @Test func metPersonWithPlaceLabelWithAndWithoutCoordinate() {
        let withoutCoordinate = StructuredCapture.metPerson(
            name: "Alex Rivera",
            placeLabel: "  Blue Bottle  "
        ).noteDraft(now: fixedNow)
        #expect(withoutCoordinate?.content == "Met Alex Rivera at Blue Bottle")
        #expect(withoutCoordinate?.placeLabel == "Blue Bottle")
        #expect(withoutCoordinate?.coordinate == nil)

        let withCoordinate = StructuredCapture.metPerson(
            name: "Alex Rivera",
            coordinate: sampleCoordinate,
            placeLabel: "Blue Bottle"
        ).noteDraft(now: fixedNow)
        #expect(withCoordinate?.content == "Met Alex Rivera at Blue Bottle")
        #expect(withCoordinate?.placeLabel == "Blue Bottle")
        #expect(withCoordinate?.coordinate == sampleCoordinate)
    }

    @Test func metPersonWithAllFields() {
        let draft = StructuredCapture.metPerson(
            name: "Alex Rivera",
            relationship: "iOS dev",
            notes: "  Talked about App Intents.  ",
            coordinate: sampleCoordinate,
            placeLabel: "Blue Bottle"
        ).noteDraft(now: fixedNow)
        #expect(draft?.content == "Met Alex Rivera (iOS dev) at Blue Bottle\n\nTalked about App Intents.")
        #expect(draft?.occurredAt == fixedNow)
        #expect(draft?.people == [Person(name: "Alex Rivera", relationship: "iOS dev")!])
        #expect(draft?.labels == ["person"])
        #expect(draft?.coordinate == sampleCoordinate)
        #expect(draft?.placeLabel == "Blue Bottle")
    }

    // MARK: - visitedPlace

    @Test func visitedPlaceWithPlaceOnly() {
        let draft = StructuredCapture.visitedPlace(
            place: "  Osteria Mozza  ",
            coordinate: sampleCoordinate
        ).noteDraft(now: fixedNow)
        #expect(draft?.content == "Visited Osteria Mozza")
        #expect(draft?.placeLabel == "Osteria Mozza")
        #expect(draft?.labels == ["place"])
        #expect(draft?.people == [])
        #expect(draft?.coordinate == sampleCoordinate)
        #expect(draft?.occurredAt == fixedNow)
    }

    @Test func visitedPlaceWithNotes() {
        let draft = StructuredCapture.visitedPlace(
            place: "Osteria Mozza",
            notes: "  Great burrata.  ",
            coordinate: sampleCoordinate
        ).noteDraft(now: fixedNow)
        #expect(draft?.content == "Visited Osteria Mozza\n\nGreat burrata.")
        #expect(draft?.placeLabel == "Osteria Mozza")
        #expect(draft?.labels == ["place"])
        #expect(draft?.coordinate == sampleCoordinate)
    }

    // MARK: - hadIdea

    @Test func hadIdeaSingleLineWithoutAndWithTopic() {
        let plain = StructuredCapture.hadIdea(idea: "  Build Spotlight shortcuts  ").noteDraft(now: fixedNow)
        #expect(plain?.content == "Idea: Build Spotlight shortcuts")
        #expect(plain?.labels == ["idea"])
        #expect(plain?.people == [])

        let withTopic = StructuredCapture.hadIdea(
            idea: "Build Spotlight shortcuts",
            topic: "  MindGrapes  "
        ).noteDraft(now: fixedNow)
        #expect(withTopic?.content == "Idea (MindGrapes): Build Spotlight shortcuts")
        #expect(withTopic?.labels == ["idea"])
    }

    @Test func hadIdeaMultiLineUsesParagraphSeparatorAndForwardsLocation() {
        let fix = LocationFix(coordinate: sampleCoordinate, placeLabel: "Home Office")
        let withoutTopic = StructuredCapture.hadIdea(
            idea: "Line 1\nLine 2",
            location: fix
        ).noteDraft(now: fixedNow)
        #expect(withoutTopic?.content == "Idea\n\nLine 1\nLine 2")
        #expect(withoutTopic?.coordinate == sampleCoordinate)
        #expect(withoutTopic?.placeLabel == "Home Office")

        let withTopic = StructuredCapture.hadIdea(
            idea: "Line 1\nLine 2",
            topic: "MindGrapes"
        ).noteDraft(now: fixedNow)
        #expect(withTopic?.content == "Idea (MindGrapes)\n\nLine 1\nLine 2")
    }

    // MARK: - gotRec

    @Test func gotRecItemOnlyOrWhitespaceFrom() {
        let itemOnly = StructuredCapture.gotRec(item: "  The Bear  ").noteDraft(now: fixedNow)
        #expect(itemOnly?.content == "Recommendation: The Bear")
        #expect(itemOnly?.people == [])
        #expect(itemOnly?.labels == ["recommendation"])

        let blankFrom = StructuredCapture.gotRec(item: "The Bear", from: "   ").noteDraft(now: fixedNow)
        #expect(blankFrom?.content == "Recommendation: The Bear")
        #expect(blankFrom?.people == [])
    }

    @Test func gotRecWithFromNotesAndLocation() {
        let justFrom = StructuredCapture.gotRec(item: "The Bear", from: "  Sam  ").noteDraft(now: fixedNow)
        #expect(justFrom?.content == "Sam recommended The Bear")
        #expect(justFrom?.people == [Person(name: "Sam")!])
        #expect(justFrom?.labels == ["recommendation"])

        let fix = LocationFix(coordinate: sampleCoordinate, placeLabel: "Cafe")
        let full = StructuredCapture.gotRec(
            item: "The Bear",
            from: "Sam",
            notes: "  Season 1 is great.  ",
            location: fix
        ).noteDraft(now: fixedNow)
        #expect(full?.content == "Sam recommended The Bear\n\nSeason 1 is great.")
        #expect(full?.people == [Person(name: "Sam")!])
        #expect(full?.labels == ["recommendation"])
        #expect(full?.coordinate == sampleCoordinate)
        #expect(full?.placeLabel == "Cafe")
    }

    // MARK: - clipboard

    @Test func clipboardPreservesTrimmedTextAndForwardsLocation() {
        let fix = LocationFix(coordinate: sampleCoordinate, placeLabel: "Desk")
        let draft = StructuredCapture.clipboard(
            text: "  https://example.com/article  \n",
            location: fix
        ).noteDraft(now: fixedNow)
        #expect(draft?.content == "https://example.com/article")
        #expect(draft?.labels == ["clipboard"])
        #expect(draft?.coordinate == sampleCoordinate)
        #expect(draft?.placeLabel == "Desk")
        #expect(draft?.occurredAt == fixedNow)
    }
}
