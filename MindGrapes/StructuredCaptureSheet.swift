// ABOUTME: Compact single-screen SwiftUI form sheet for the pre-canned capture shortcuts.
// ABOUTME: Fetches location when appropriate, preserves input on failure, and saves via CaptureIntentRunner.

import MindGrapesKit
import SwiftUI

/// Presents a focused form for a structured capture shortcut (`Met Person`,
/// `Visited Place`, `Had Idea`, or `Got Rec`) and saves through ``CaptureIntentRunner``.
struct StructuredCaptureSheet: View {
    let kind: StructuredCaptureFormKind
    let runner: CaptureIntentRunner
    let onComplete: (CaptureStatus) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var primaryText = ""
    @State private var secondaryText = ""
    @State private var notesText = ""
    @State private var placeText = ""

    @State private var includeLocation = SharedDefaults(appGroup: AppGroup.identifier)?.includeLocation ?? true
    @State private var fetchedFix: LocationFix?
    @State private var isLocating = false
    @State private var locationJustDenied = false

    @State private var isSaving = false
    @State private var errorMessage: String?

    @FocusState private var primaryFocused: Bool

    private var canSave: Bool {
        !isSaving && nonBlank(primaryText) != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                            .foregroundStyle(.red)
                            .font(.footnote)
                    }
                }

                primarySection

                if kind == .metPerson || kind == .visitedPlace {
                    locationSection
                }
            }
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Save", action: save)
                            .fontWeight(.semibold)
                            .disabled(!canSave)
                    }
                }
            }
            .onAppear {
                primaryFocused = true
            }
            .task {
                await fetchLocationIfNeededOnAppear()
            }
            .onChange(of: includeLocation) { _, enabled in
                guard enabled, fetchedFix == nil, !isLocating else { return }
                Task { await fetchLocation() }
            }
        }
    }

    @ViewBuilder
    private var primarySection: some View {
        switch kind {
        case .metPerson:
            Section {
                TextField("Name", text: $primaryText)
                    .focused($primaryFocused)
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
                TextField("Relationship / How we met", text: $secondaryText)
                    .textInputAutocapitalization(.sentences)
                TextField("Notes", text: $notesText, axis: .vertical)
                    .lineLimit(3...8)
                    .textInputAutocapitalization(.sentences)
            }

        case .visitedPlace:
            Section {
                TextField("Place", text: $primaryText)
                    .focused($primaryFocused)
                    .textInputAutocapitalization(.words)
                TextField("What stood out?", text: $notesText, axis: .vertical)
                    .lineLimit(3...8)
                    .textInputAutocapitalization(.sentences)
            }

        case .hadIdea:
            Section {
                TextField("What's the idea?", text: $primaryText, axis: .vertical)
                    .focused($primaryFocused)
                    .lineLimit(4...10)
                    .textInputAutocapitalization(.sentences)
                TextField("Topic (optional)", text: $secondaryText)
                    .textInputAutocapitalization(.words)
            }

        case .gotRec:
            Section {
                TextField("Book, restaurant, show, tool…", text: $primaryText)
                    .focused($primaryFocused)
                    .textInputAutocapitalization(.sentences)
                TextField("From who (optional)", text: $secondaryText)
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
                TextField("Notes (optional)", text: $notesText, axis: .vertical)
                    .lineLimit(3...8)
                    .textInputAutocapitalization(.sentences)
            }
        }
    }

    private var locationSection: some View {
        Section {
            if kind == .metPerson {
                TextField("Place (optional)", text: $placeText)
                    .textInputAutocapitalization(.words)
            }
            Toggle("Include GPS location", isOn: $includeLocation)
                .disabled(isSaving)
            locationStatusRow
        } header: {
            Text("Location")
        } footer: {
            if locationJustDenied {
                Text("Location is off in iOS Settings.")
            }
        }
    }

    @ViewBuilder
    private var locationStatusRow: some View {
        if includeLocation {
            HStack(spacing: 8) {
                if isLocating {
                    ProgressView().controlSize(.small)
                    Text("Finding location…")
                } else if fetchedFix != nil {
                    Image(systemName: "location.fill")
                        .foregroundStyle(.secondary)
                    Text("Location attached")
                } else {
                    Image(systemName: "location.slash")
                        .foregroundStyle(.secondary)
                    Text("Location unavailable")
                }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
    }

    private func fetchLocationIfNeededOnAppear() async {
        guard (kind == .metPerson || kind == .visitedPlace), includeLocation else { return }
        await fetchLocation()
    }

    private func fetchLocation() async {
        isLocating = true
        defer { isLocating = false }

        let fix = await LocationProvider.system().currentFix()
        if let fix {
            fetchedFix = fix
            locationJustDenied = false
            // Auto-fill the editable place name only when the user has not typed one yet.
            if let label = nonBlank(fix.placeLabel) {
                if kind == .metPerson, nonBlank(placeText) == nil {
                    placeText = label
                } else if kind == .visitedPlace, nonBlank(primaryText) == nil {
                    primaryText = label
                }
            }
            return
        }

        if LocationPermission.status == .denied {
            SharedDefaults(appGroup: AppGroup.identifier)?.includeLocation = false
            WatchSessionCoordinator.shared.pushSettings()
            includeLocation = false
            locationJustDenied = true
        }
    }

    private func resolveQuietLocationForSave() async -> (fix: LocationFix?, justDenied: Bool) {
        let defaults = SharedDefaults(appGroup: AppGroup.identifier)
        guard defaults?.includeLocation ?? true else { return (nil, false) }
        let fix = await LocationProvider.system().currentFix()
        guard fix == nil, LocationPermission.status == .denied else { return (fix, false) }
        defaults?.includeLocation = false
        WatchSessionCoordinator.shared.pushSettings()
        return (nil, true)
    }

    private func save() {
        guard canSave else { return }
        isSaving = true
        errorMessage = nil

        Task {
            defer { isSaving = false }

            let capture: StructuredCapture
            let resolvedDenied: Bool

            switch kind {
            case .metPerson:
                let coordinate = includeLocation ? fetchedFix?.coordinate : nil
                let place = nonBlank(placeText) ?? (includeLocation ? fetchedFix?.placeLabel : nil)
                capture = .metPerson(
                    name: primaryText,
                    relationship: secondaryText,
                    notes: notesText,
                    coordinate: coordinate,
                    placeLabel: place
                )
                resolvedDenied = locationJustDenied

            case .visitedPlace:
                let coordinate = includeLocation ? fetchedFix?.coordinate : nil
                capture = .visitedPlace(
                    place: primaryText,
                    notes: notesText,
                    coordinate: coordinate
                )
                resolvedDenied = locationJustDenied

            case .hadIdea:
                let (fix, justDenied) = await resolveQuietLocationForSave()
                capture = .hadIdea(idea: primaryText, topic: secondaryText, location: fix)
                resolvedDenied = justDenied

            case .gotRec:
                let (fix, justDenied) = await resolveQuietLocationForSave()
                capture = .gotRec(item: primaryText, from: secondaryText, notes: notesText, location: fix)
                resolvedDenied = justDenied
            }

            let outcome = await runner.captureNote(capture)
            let result = CaptureStatus(outcome: outcome).resolving(locationJustDenied: resolvedDenied)
            if result.draftBecameDurable {
                onComplete(result)
                dismiss()
            } else {
                errorMessage = result.message
            }
        }
    }

    private func nonBlank(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty
        else { return nil }
        return trimmed
    }
}
