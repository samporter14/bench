// Demo.swift — `Capsid --demo <mode>`: Capsid's real UI filled with made-up
// data, so README screenshots show nothing from anyone's research. A demo
// starts nothing real: no daemon, no `claude-science`, no web page, no read of
// Claude Science's data. It also writes nothing to UserDefaults, which the
// real Bench shares (same bundle id) and may be running against.
//
// Run the binary itself: launched that way it is a second instance, even
// while the real Bench is open. Quit it with ⌘Q.
//
//   build/Capsid.app/Contents/MacOS/Capsid --demo working  -showLabPanel YES -panelWhileFront YES
//   build/Capsid.app/Contents/MacOS/Capsid --demo card     -showLabPanel YES -panelWhileFront YES
//   build/Capsid.app/Contents/MacOS/Capsid --demo plan     -showLabPanel YES -panelWhileFront YES
//   build/Capsid.app/Contents/MacOS/Capsid --demo progress -showLabPanel YES -panelWhileFront YES -showSpecimenCaption YES
//   build/Capsid.app/Contents/MacOS/Capsid --demo finished -showLabPanel YES -panelWhileFront YES [--one-figure]
//   build/Capsid.app/Contents/MacOS/Capsid --demo note     -showLabPanel YES -panelWhileFront YES
//   build/Capsid.app/Contents/MacOS/Capsid --demo stack    -showLabPanel YES -panelWhileFront YES [--hover]
//   build/Capsid.app/Contents/MacOS/Capsid --demo toolbar
//   build/Capsid.app/Contents/MacOS/Capsid --demo settings -settingsTab scenes -ApplePersistenceIgnoreState YES
//   build/Capsid.app/Contents/MacOS/Capsid --demo welcome --page 2
//   build/Capsid.app/Contents/MacOS/Capsid --demo whatsnew --page 3
//   build/Capsid.app/Contents/MacOS/Capsid --demo remote --quiet
//   build/Capsid.app/Contents/MacOS/Capsid --demo quick-start
//   open -g -n build/Capsid.app --args --demo phone-settings --step 3 --quiet -ApplePersistenceIgnoreState YES
//
// Add `--quiet` (and launch with `open -g -n build/Capsid.app --args …`) to keep
// the demo from taking the keyboard: its windows open without activating.
//
// The `-key value` pairs are command-line defaults: they read like settings
// and are never saved. The panel shows only when `showLabPanel` is on, and
// while Bench is in front only when `panelWhileFront` is on. `settingsTab`
// picks the Settings tab, and `ApplePersistenceIgnoreState` keeps the Settings
// window (which is not ours to configure) out of the saved window state the
// real Bench shares. Don't click the Settings controls or the toolbar's Scenes
// button: those are real settings and would be saved.
import AppKit
import OSLog
import SwiftUI

@MainActor
enum Demo {
    enum Mode: String, CaseIterable {
        /// One session working: the panel's compact face.
        case working
        /// One session asking a question: the panel's card face, with the
        /// question and Reply; behind it a second card, a request to run
        /// code, with Review (and Next after a reply). The window sends
        /// nothing anywhere.
        case card
        /// One session with a plan to approve, its made-up summary on the
        /// card with Approve and Request changes. Both show their sent state
        /// and send nothing anywhere.
        case plan
        /// One session that stopped with an error: the failure card, with a
        /// made-up reason on it and Copy.
        case failed
        /// One session working while the reads fail: "Not updating".
        case stale
        /// A plan notice, then the week in review behind it.
        case notice
        /// A window with only the toolbar, its readouts filled in.
        case toolbar
        /// The real Settings window.
        case settings
        /// The Usage popover's content in a window: plan limits and a made-up
        /// activity history since Claude Science's launch.
        case usage
        /// Settings > General, or Settings > Specimens, each in a plain
        /// window: unlike the Settings scene, it opens without activating
        /// Bench, so a quiet demo can be captured while you type elsewhere.
        case general, specimens
        /// Settings > Panel, Alerts and Usage, the same way.
        case panelSettings = "panel-settings", alerts, usageSettings = "usage-settings"
        /// The first-run welcome in its plain window. Closing it doesn't mark
        /// it as seen. Its updates switch is the real setting, so leave it be.
        case welcome
        /// What's New in Capsid in the same plain window, on the newest
        /// release's pages. Closing it doesn't mark them as seen. Page 3's
        /// switch is the real setting, so leave it be.
        case whatsNew = "whatsnew"
        /// Capsid on your phone with the activity list's made-up sessions, on
        /// http://127.0.0.1:<port> (printed), pairing code 000000. No window,
        /// no Tailscale, no Keychain, no setting saved.
        case remote
        /// Settings > Phone in a plain window, with `--step N`: 1 to 6 opens
        /// that step of the checklist with every one before it done, 7 is
        /// ready with one device. Made up: no Tailscale, no files, no
        /// Keychain, and its buttons do nothing.
        case phoneSettings = "phone-settings"
        /// Keep (Kept/KeptDemo.swift), with `--step`: `sheet` (the Keep sheet
        /// filled from made-up reads, in a plain window), `sheet-partial`
        /// (the same after a keep in which one file couldn't be copied),
        /// `window` (the Kept window on made-up folders in a temporary root),
        /// `window-empty`, `papers` (the same on the Papers page, with a
        /// made-up paper) or `stale` (on Fig 2B, out of date, with its
        /// sentences). Nothing is read from Claude Science and
        /// nothing lands outside the temporary root.
        case kept
        /// The reference window (Reference/ReferenceDemo.swift) on a made-up
        /// session whose pages and pictures are answered from here; with
        /// `--step figures`, on the answer with two figures and two
        /// documents, with `--step documents`, scrolled to the documents,
        /// with `--step document`, on that answer with its Markdown document
        /// open, and with `--step failed`, on reads that fail. Nothing is
        /// read from Claude Science.
        case reference
        /// Quick Start (QuickStart/QuickStartDemo.swift): its panel on made-up
        /// projects, recipes and a file; Start shows its sent state and sends
        /// nothing. No global key is registered.
        case quickStart = "quick-start"
        /// The working panel with its plan's progress, "Step 4 of 6 · …" over a
        /// bar (`-showSpecimenCaption YES` adds the specimen picked for the
        /// session's title). Made-up insights; nothing is read.
        case progress
        /// The Finished card: the plate that fills, two figures, "3 files", the
        /// reviewer's line. `--one-figure` makes it one, which offers Keep….
        case finished
        /// A note Claude sent mid-run, over the session working.
        case note
        /// Three sessions working; `--hover` opens the panel into a row each.
        case stack
        /// The working face with its plan's progress, which finishes after
        /// three seconds: the well stays as the face becomes its Finished card.
        case morph
        /// The working face just after a reply to its session landed: the
        /// phage lands in the well once, then the rotation (since 1.1.8).
        case sent
        /// Since You Left (SinceYouLeft/SinceYouLeftDemo.swift): the sheet on a
        /// made-up return, in a plain window; `--step card` shows the panel's
        /// card instead. Nothing is read from Claude Science, and answering
        /// sends nothing anywhere.
        case sinceYouLeft = "since-you-left"
        /// The menu bar home (Companion/CompanionDemo.swift): its popover's content in a plain window,
        /// on made-up sessions, files and a limit; `--step since`, `empty` or `busy` for the other states.
        case menuBar = "menubar"
        /// The Shelf window (Kept/ShelfPDF*.swift) on the made-up shelf with two figures picked; the
        /// PDF that Export 2 Figures as PDF… would make from them is written into a temporary folder (its path is printed).
        case shelfPdf = "shelf-pdf"
        /// Find any figure (Find/FindDemo.swift): the Shelf window with a search
        /// typed in it (`--query "<words>"`, "heatmap" when missing), so the shelf's
        /// own matches and "In your sessions" both show, from made-up files.
        case find
    }

    /// `--step` with `--demo since-you-left`; `sheet` when missing.
    static let sinceYouLeftStep: String = {
        let arguments = CommandLine.arguments
        guard mode == .sinceYouLeft, let flag = arguments.firstIndex(of: "--step") else { return "sheet" }
        return arguments.dropFirst(flag + 1).first ?? "sheet"
    }()

    /// `--step` with `--demo kept`; `sheet` when missing.
    static let keptStep: String = {
        let arguments = CommandLine.arguments
        guard mode == .kept, let flag = arguments.firstIndex(of: "--step") else { return "sheet" }
        return arguments.dropFirst(flag + 1).first ?? "sheet"
    }()

    /// `--step` with `--demo reference`; `answer` when missing.
    static let referenceStep: String = {
        let arguments = CommandLine.arguments
        guard mode == .reference, let flag = arguments.firstIndex(of: "--step") else { return "answer" }
        return arguments.dropFirst(flag + 1).first ?? "answer"
    }()

    /// Nil in a normal launch.
    static let mode: Mode? = parse()

    /// `--page N` with `--demo welcome`: starts on page N of 4, counting from
    /// 1, for a screenshot of each.
    static let welcomePage: Int? = pageArgument(for: .welcome)

    /// `--page N` with `--demo whatsnew`, the same way.
    static let whatsNewPage: Int? = pageArgument(for: .whatsNew)

    private static func pageArgument(for expected: Mode) -> Int? {
        let arguments = CommandLine.arguments
        guard mode == expected, let flag = arguments.firstIndex(of: "--page") else { return nil }
        return arguments.dropFirst(flag + 1).first.flatMap { Int($0) }
    }

    /// `--step N` with `--demo phone-settings`: 1 to 6 opens step N of the
    /// checklist, 7 is ready. 1 when missing.
    static let phoneStep: Int = {
        let arguments = CommandLine.arguments
        guard mode == .phoneSettings, let flag = arguments.firstIndex(of: "--step"),
              let step = arguments.dropFirst(flag + 1).first.flatMap({ Int($0) }) else { return 1 }
        return min(max(step, 1), 7)
    }()

    /// `--open-options` with `--demo toolbar`: the Specimens options popover
    /// opens by itself, for a screenshot.
    static let opensSpecimenOptions = mode == .toolbar && CommandLine.arguments.contains("--open-options")
    /// `--log-dock-menu`: asks the app's delegate for the Dock menu the way
    /// the Dock does, and logs what came back, to check SwiftUI passes the
    /// request on.
    static let logsDockMenu = mode != nil && CommandLine.arguments.contains("--log-dock-menu")

    static func logDockMenu() {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            let delegate = NSApp.delegate
            let responds = delegate?.responds(to: #selector(NSApplicationDelegate.applicationDockMenu(_:))) ?? false
            let menu = delegate?.applicationDockMenu?(NSApp)
            Logger.app.notice("Dock menu check: delegate responds \(responds, privacy: .public), items \(menu?.items.map(\.title) ?? [], privacy: .public)")
        }
    }

    /// `--open-activity` with `--demo toolbar`: the activity list opens by
    /// itself, filled with made-up sessions.
    static let opensActivity = mode == .toolbar && CommandLine.arguments.contains("--open-activity")

    /// `--hover-row "<title>"` with `--demo toolbar --open-activity`: that row of
    /// Needs you shows its actions as if the pointer were on it (a capture can't
    /// hover), and the list gains what showing every kind needs: the plan not put off
    /// and a session asking to use a read-only tool, "Literature lookup". Their
    /// answers send nothing anywhere.
    static let hoveredRow: String? = {
        let arguments = CommandLine.arguments
        guard mode == .toolbar, let flag = arguments.firstIndex(of: "--hover-row") else { return nil }
        return arguments.dropFirst(flag + 1).first
    }()

    /// Whether the activity list shows this row's actions as if hovered.
    static func showsActions(for session: SessionStatus) -> Bool {
        hoveredRow != nil && hoveredRow == session.displayTitle
    }

    /// Held so the windows stay up.
    private static var windows: [NSWindow] = []

    /// `--quiet`: the demo never makes Bench the active app, so its windows
    /// come up behind whatever you are typing in, for `screencapture -l`.
    /// Launch it with `open -g -n` so the launch doesn't either.
    static let isQuiet = mode != nil && CommandLine.arguments.contains("--quiet")

    /// NSApp.activate(), except in a quiet demo.
    static func activateUnlessQuiet() {
        if !isQuiet { NSApp.activate() }
    }

    /// Reads `mode` at launch. A misspelt `--demo` value ends here: falling
    /// through to a normal start would load the real Claude Science.
    static func validate() {
        _ = mode
    }

    static func start() {
        switch mode {
        case .working?:
            // `--several` adds two more, for the panel's "+2 more".
            let others = CommandLine.arguments.contains("--several")
                ? [session(.running, id: "demo-2", title: "Buffer screen"), session(.running, id: "demo-3", title: "Assay plan")] : []
            showPanel(working: [session(.running)] + others, cards: [])
        case .card?:
            let asking = session(.needsInput)
            // Its question on the card, with Reply; sending it sends nothing anywhere.
            QuestionReplier.shared.showDemo(sessionID: asking.id, ask: QuestionAsk(toolID: "demo", items: [
                .init(question: "Which buffer should the screen use for the first plate?", header: "Buffer", multi: false,
                      options: [.init(label: "HEPES", detail: "Most stable across the temperature range"),
                                .init(label: "Tris", detail: nil), .init(label: "PBS", detail: "Cheapest")]),
            ]))
            // A second card, a request to run code, for Next and Review.
            let requesting = session(.needsInput, id: "demo-2", title: "Colony counts", reason: .other)
            QuestionReplier.shared.showDemo(sessionID: requesting.id, request: PermissionRequest(
                requestID: "demo-request", toolID: "demo-tool", kind: "local_exec", frame: requesting.id, tool: "python",
                code: "import pandas as pd\n\nplates = pd.read_csv(\"plates.csv\")\nprint(plates.groupby(\"buffer\")[\"colonies\"].sum())\n"))
            showPanel(working: [], cards: [.needsInput(asking), .needsInput(requesting)])
        case .plan?:
            let waiting = session(.needsInput, reason: .plan)
            // Ten steps, so the list shows "and 2 more…"; one title is long
            // enough to be cut at the end of its line.
            PlanApprover.shared.showDemo(sessionID: waiting.id, preview: PlanPreview(
                summary: "Screen 24 buffer conditions", steps: 10, confidence: "high",
                stepTitles: [
                    "Prepare the buffer stocks",
                    "Lay out the 24-well plate map",
                    "Dispense buffers and protein into every well of the plate",
                    "Equilibrate the plate at 20 °C",
                    "Read the baseline absorbance",
                    "Heat the plate to 37 °C",
                    "Read the absorbance again",
                    "Flag the wells that cloud over",
                    "Rank the conditions by stability",
                    "Write up the top three",
                ],
                versionID: "demo", artifactID: nil))
            // Request Changes sends nothing anywhere either.
            QuestionReplier.shared.markDemo(waiting.id)
            showPanel(working: [], cards: [.needsInput(waiting)])
        case .failed?:
            let failed = session(.error)
            // A made-up reason, through the real parser: its first line on the
            // card, cut at the line's end, and all of it for Copy (the `\n`
            // in the message is JSON's own line break, as the daemon's text has it).
            let message = "The example input file has no header row, so the plate columns can't be matched to wells.\\nCheck the first line of plates.csv."
            let error = #"400 {"type":"error","error":{"type":"invalid_request_error","message":"\#(message)"},"request_id":"req_example0001"}"#
            if let reason = FailureReason(frame: FailureFrame(status: "failed", error: error, httpStatus: 400)) {
                FailureReasoner.shared.showDemo(sessionID: failed.id, reason: reason)
            }
            showPanel(working: [], cards: [.failed(failed)])
        case .notice?:
            let plan = PlanLimit(kind: .session, usedPercent: 91, resetsAt: Date().addingTimeInterval(47 * 60))
            let week = NoticeRules.Week(key: "demo", sessions: 23, messages: 640, busiestDay: "Wednesday")
            showPanel(working: [], cards: NoticeRules.plan(limits: [plan], announced: [:], now: Date()).notices.map(LabCard.notice)
                      + [.notice(NoticeRules.weekNotice(week))])
        case .stale?:
            LabModel.shared.showDemo(working: [session(.running)], cards: [],
                                     problem: .databaseUnreadable("demo"), staleSince: Date().addingTimeInterval(-3 * 60))
            showBackdrop()
            LabPanelController.shared.start()
        case .toolbar?:
            showToolbar()
        case .settings?:
            showSettings()
        case .usage?:
            showUsage()
        case .general?:
            showPage(GeneralSettingsView(), title: "General")
        case .specimens?:
            showPage(SceneSettingsView(), title: "Specimens")
        case .panelSettings?:
            showPage(PanelSettingsView(), title: "Panel")
        case .alerts?:
            showPage(AlertSettingsView(), title: "Alerts")
        case .usageSettings?:
            showPage(UsageSettingsView(), title: "Usage")
        case .welcome?:
            WelcomeWindowController.shared.showDemo(page: welcomePage, quiet: isQuiet)
        case .whatsNew?:
            WhatsNewWindowController.shared.showDemo(page: whatsNewPage, quiet: isQuiet)
        case .remote?:
            showRemote()
        case .phoneSettings?:
            showPage(PhoneSetupPage(model: phoneSettings(step: phoneStep), actions: .none), title: "Phone")
        case .kept?:
            KeptDemo.show(step: keptStep, quiet: isQuiet) { view, title in showPage(view, title: title) }
        case .reference?:
            ReferenceDemo.show(step: referenceStep, quiet: isQuiet)
        case .quickStart?:
            QuickStartDemo.show()
        case .progress?, .finished?, .note?, .stack?:
            // `mode` is one of the four, whose names are `PanelDemo.Step`'s.
            if let step = mode.flatMap({ PanelDemo.Step(rawValue: $0.rawValue) }) {
                let shown = PanelDemo.prepare(step, oneFigure: CommandLine.arguments.contains("--one-figure"))
                showPanel(working: shown.working, cards: shown.cards)
            }
        case .morph?:
            let shown = PanelDemo.prepare(.progress)
            showPanel(working: shown.working, cards: [])
            if let working = shown.working.first {
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(3))
                    LabModel.shared.showDemo(working: [], cards: [PanelDemo.finish(working)])
                }
            }
        case .sent?:
            let shown = PanelDemo.prepare(.progress)
            if let working = shown.working.first { SpecimenMoments.shared.sent(working.id) }
            showPanel(working: shown.working, cards: [])
        case .sinceYouLeft?:
            if sinceYouLeftStep == "card" {
                let made = SinceYouLeftDemo.made()
                let summary = SinceYouLeftSummary.make(since: made.since, back: made.back, events: made.events,
                                                       waiting: [made.ask], working: [])
                showPanel(working: [], cards: SinceYouLeftModel.notice(for: summary, now: made.back).map { [.notice($0)] } ?? [])
            } else {
                SinceYouLeftDemo.show(quiet: isQuiet)
            }
        case .menuBar?:
            CompanionDemo.show(quiet: isQuiet)
        case .shelfPdf?:
            ShelfPDFDemo.show()
        case .find?:
            FindDemo.show(quiet: isQuiet)
        case nil:
            break
        }
    }

    private static func parse() -> Mode? {
        let arguments = CommandLine.arguments
        guard let flag = arguments.firstIndex(of: "--demo") else { return nil }
        if let name = arguments.dropFirst(flag + 1).first, let mode = Mode(rawValue: name) {
            return mode
        }
        let valid = Mode.allCases.map(\.rawValue).joined(separator: ", ")
        FileHandle.standardError.write(Data("Capsid: --demo takes one of: \(valid)\n".utf8))
        exit(1)
    }

    // MARK: Made-up data

    private static func session(_ state: SessionState, id: String = "demo-1",
                                title: String = "Protein stability screen",
                                reason: WaitingReason = .question) -> SessionStatus {
        let now = Date()
        return SessionStatus(
            id: id, projectID: "demo", projectName: "Example project",
            title: title, state: state,
            updatedAt: now, startedAt: now.addingTimeInterval(-(4 * 60 + 12)),
            waitingReason: reason)
    }

    /// Made-up sessions in every state, for the activity list. `fullIDs`
    /// gives them ids shaped like real ones (36 characters), which the phone's
    /// routes need.
    @discardableResult
    private static func showActivity(fullIDs: Bool = false) -> [SessionStatus] {
        func make(_ id: String, _ title: String, _ project: String, _ state: SessionState,
                  _ reason: WaitingReason? = nil, minutes: Double) -> SessionStatus {
            let now = Date()
            // Phase 3 browse: with full ids, each in its made-up project.
            return SessionStatus(id: fullIDs ? "00000000-0000-4000-8000-0000000000\(id)" : id,
                                 projectID: fullIDs ? DemoBrowseStore.projectID(for: project) : "demo",
                                 projectName: project, title: title, state: state,
                                 updatedAt: now, startedAt: now.addingTimeInterval(-minutes * 60), waitingReason: reason)
        }
        let question = make("d1", "Protein stability screen", "Example project", .needsInput, .question, minutes: 6)
        let plan = make("d2", "Batch effect check", "Sequencing pilot", .needsInput, .plan, minutes: 12)
        let failed = make("d3", "Figure 2 rebuild", "Example project", .error, minutes: 3)
        let afterFocus = make("d7", "Gel quantification", "Assay design", .needsInput, .question, minutes: 9)
        let working = [make("d4", "Literature sweep", "Reading group", .running, minutes: 4.2),
                       make("d5", "Plate layout", "Assay design", .running, minutes: 17.5)]
        let finished = make("d6", "Primer design", "Cloning", .finished, minutes: 40)
        // Phase 4 permissions: one waits to run a Python cell, one to reach a website,
        // and one has a helper (sub-agent) asking to use a read-only tool.
        let exec = make(DemoLive.Suffix.exec, "Peak calling script", "Sequencing pilot", .needsInput, .other, minutes: 2)
        let network = make(DemoLive.Suffix.network, "Reference genome download", "Cloning", .needsInput, .web, minutes: 5)
        let helper = make(DemoLive.Suffix.helper, "Citation check", "Reading group", .needsInput, .tool, minutes: 3)
        let recent = [
            LabEvent(.finished, session: finished, at: Date().addingTimeInterval(-9 * 60)),
            LabEvent(.failed, session: failed, at: Date().addingTimeInterval(-2 * 60)),
            LabEvent(.needsInput(.plan), session: plan, at: Date().addingTimeInterval(-11 * 60)),
            LabEvent(.saved(URL(fileURLWithPath: "/tmp/example-results.csv")), session: nil,
                     at: Date().addingTimeInterval(-25 * 60)),
        ].sorted { $0.at > $1.at }
        // The plan and the gel question were put off with Later. Their cards
        // stay in the queue only because showDemo reads `waiting` from it.
        // (`--hover-row` leaves the plan on, so its Approve can show.)
        var snoozed = [SnoozedReminder(session: afterFocus, due: nil)]
        if hoveredRow == nil { snoozed.insert(SnoozedReminder(session: plan, due: Date().addingTimeInterval(11 * 60)), at: 0) }
        var asking = [exec, network, helper]
        if hoveredRow != nil {
            asking.append(make("dc", "Literature lookup", "Reading group", .needsInput, .tool, minutes: 1))
        }
        LabModel.shared.showDemo(working: working,
                                 cards: [.needsInput(question), .needsInput(plan), .needsInput(afterFocus), .failed(failed)]
                                     + asking.map(LabCard.needsInput),
                                 recent: recent, snoozed: snoozed)
        return [question, plan, failed, afterFocus] + working + [finished] + asking
    }

    // MARK: The modes

    private static func showPanel(working: [SessionStatus], cards: [LabCard]) {
        LabModel.shared.showDemo(working: working, cards: cards)
        showBackdrop()
        LabPanelController.shared.start()
        // `-showMenuBarSpecimen YES` shows it too, for a look and a CPU check.
        MenuBarHome.shared.start()
    }

    /// The panel's glass samples whatever is behind it, which could be
    /// anyone's private window. This puts a neutral backdrop of ours there.
    private static func showBackdrop() {
        guard let screen = NSScreen.screens.first else { return }
        let size = CGSize(width: 560, height: 460)
        let area = screen.visibleFrame
        let frame = NSRect(x: area.maxX - size.width, y: area.minY, width: size.width, height: size.height)

        let hosting = NSHostingView(rootView: DemoBackdrop())
        hosting.sizingOptions = []
        let backdrop = NSPanel(contentRect: frame, styleMask: [.nonactivatingPanel, .borderless],
                               backing: .buffered, defer: false)
        backdrop.contentView = hosting
        // Just under the panel's `.floating`.
        backdrop.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue - 1)
        backdrop.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        backdrop.hidesOnDeactivate = false
        backdrop.ignoresMouseEvents = true
        backdrop.isOpaque = false
        backdrop.backgroundColor = .clear
        backdrop.hasShadow = false
        backdrop.animationBehavior = .none
        backdrop.isExcludedFromWindowsMenu = true
        backdrop.isReleasedWhenClosed = false
        // Saved window state lives beside the real Bench's, under the same id.
        backdrop.isRestorable = false
        backdrop.orderFrontRegardless()
        windows.append(backdrop)
    }

    private static func showToolbar() {
        ContextModel.shared.showDemo(used: 18_400, window: 200_000, turns: [2_100, 5_300, 9_800, 14_200, 18_400])
        PlanUsageModel.shared.showDemo(limits: [
            PlanLimit(kind: .session, usedPercent: 46, resetsAt: Date(timeIntervalSinceNow: 87 * 60)),
            PlanLimit(kind: .week, usedPercent: 32, resetsAt: Date(timeIntervalSinceNow: 3 * 24 * 3600)),
        ])
        if opensActivity {
            showRowDemos(showActivity())
        } else {
            LabModel.shared.showDemo(working: [session(.running)], cards: [])
        }

        // Built like MainWindowController's window, with a placeholder where
        // the web view is, and no frame autosave: that would be a default.
        let hosting = NSHostingController(rootView: DemoToolbarWindow())
        hosting.sceneBridgingOptions = [.toolbars]
        let window = NSWindow(contentViewController: hosting)
        window.title = "Claude Science"
        window.titleVisibility = .hidden
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.toolbarStyle = .unifiedCompact
        window.setContentSize(NSSize(width: 1100, height: 640))
        window.center()
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.tabbingMode = .disallowed
        windows.append(window)
        activateUnlessQuiet()
        window.makeKeyAndOrderFront(nil)
    }

    /// What each Needs-you row of the activity list would offer, as its card
    /// would read it: a question, a plan, and permission requests (the Mac's table
    /// says what each may do). Made up, and answering sends nothing anywhere.
    private static func showRowDemos(_ sessions: [SessionStatus]) {
        let now = Date()
        for session in sessions where session.state == .needsInput {
            switch session.title {
            case "Protein stability screen":
                QuestionReplier.shared.showDemo(sessionID: session.id, ask: QuestionAsk(toolID: "demo", items: [
                    .init(question: "Which buffer should the screen use for the first plate?", header: "Buffer", multi: false,
                          options: [.init(label: "HEPES", detail: nil), .init(label: "Tris", detail: nil)]),
                ]))
            case "Batch effect check":
                PlanApprover.shared.showDemo(sessionID: session.id, preview: PlanPreview(
                    summary: "Check the sequencing pilot for batch effects", steps: 4, confidence: "high",
                    stepTitles: ["Load the count tables", "Plot the samples by run date",
                                 "Fit a model with run as a covariate", "Write up what changes"],
                    versionID: "demo", artifactID: nil))
                QuestionReplier.shared.markDemo(session.id)
            case "Peak calling script", "Reference genome download", "Citation check":
                if let request = DemoLive.read(title: session.title, id: session.id, now: now)?.permission {
                    QuestionReplier.shared.showDemo(sessionID: session.id, request: request)
                }
            case "Literature lookup":
                QuestionReplier.shared.showDemo(sessionID: session.id, request: PermissionRequest(
                    requestID: "demo-request-lookup", toolID: "demo-tool-lookup", mode: "parked", kind: "mcp_tool",
                    frame: session.id, tool: "search_papers", server: "Paper search", source: "directory", readOnly: true))
            default:
                break
            }
        }
    }

    private static func showUsage() {
        PlanUsageModel.shared.showDemo(limits: [
            PlanLimit(kind: .session, usedPercent: 46, resetsAt: Date(timeIntervalSinceNow: 87 * 60)),
            PlanLimit(kind: .week, usedPercent: 32, resetsAt: Date(timeIntervalSinceNow: 3 * 24 * 3600)),
        ])
        // A fixed, made-up pattern: busy weekdays, quiet weekends, a few gaps.
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.dateFormat = "yyyy-MM-dd"
        var sessions: [String: Int] = [:], messages: [String: Int] = [:], tokens: [String: Int] = [:]
        var day = calendar.startOfDay(for: ActivityGraph.launch)
        var n = 0
        while day <= Date() {
            let weekday = calendar.component(.weekday, from: day)
            let base = (weekday == 1 || weekday == 7) ? 0 : [1, 3, 0, 5, 2, 4, 6, 2, 0, 3][n % 10]
            if base > 0 {
                let key = formatter.string(from: day)
                sessions[key] = base
                messages[key] = base * 14 + n % 9
                tokens[key] = base * 2_100_000 + (n % 7) * 350_000
            }
            n += 1
            day = calendar.date(byAdding: .day, value: 1, to: day)!
        }
        UsageModel.shared.showDemo(history: ActivityHistory(
            sessions: DailyCounts(counts: sessions),
            messages: DailyCounts(counts: messages),
            tokens: DailyCounts(counts: tokens)))

        let hosting = NSHostingController(rootView: UsageView())
        let window = NSWindow(contentViewController: hosting)
        window.title = "Usage"
        window.styleMask = [.titled, .closable]
        window.center()
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        windows.append(window)
        activateUnlessQuiet()
        window.makeKeyAndOrderFront(nil)
    }

    /// The activity list's sessions and the toolbar's limits, a plan ready
    /// on the plan's card, and the phone's server for them.
    private static func showRemote() {
        // No Dock icon and no menu bar: there is no window to go with them.
        NSApp.setActivationPolicy(.accessory)
        let sessions = showActivity(fullIDs: true)
        PlanUsageModel.shared.showDemo(limits: [
            PlanLimit(kind: .session, usedPercent: 54, resetsAt: Date(timeIntervalSinceNow: 87 * 60)),
            PlanLimit(kind: .week, usedPercent: 32, resetsAt: Date(timeIntervalSinceNow: 3 * 24 * 3600)),
        ])
        if let plan = sessions.first(where: { $0.waitingReason == .plan }) {
            PlanApprover.shared.showDemo(sessionID: plan.id, preview: PlanPreview(
                summary: "Check the sequencing pilot for batch effects", steps: 4, confidence: "high",
                stepTitles: ["Load the count tables", "Plot the samples by run date",
                             "Fit a model with run as a covariate", "Write up what changes"],
                versionID: "demo", artifactID: nil))
        }
        RemoteController.startDemo(reads: remoteReads(sessions))
    }

    /// What the phone reads of the made-up sessions (Phase 2): replies,
    /// turns, a message to you, a question with three options, the plan's
    /// version. Each session's `can` comes out differently; one is left
    /// unreadable, to show the phone's fallback. All made up.
    static func remoteReads(_ sessions: [SessionStatus]) -> [String: SessionProjection] {
        let now = Date()
        func ago(_ minutes: Double) -> Date { now.addingTimeInterval(-minutes * 60) }
        func turn(_ role: SessionProjection.Turn.Role, _ minutes: Double, _ text: String) -> SessionProjection.Turn {
            SessionProjection.Turn(role: role, at: ago(minutes), text: text)
        }
        var reads: [String: SessionProjection] = [:]
        for session in sessions {
            switch session.title {
            case "Protein stability screen":
                reads[session.id] = SessionProjection(
                    status: "awaiting_user_response", agentName: "demo", projectID: "demo",
                    statusLine: "Waiting for your answer",
                    asks: [SessionProjection.Ask(toolID: "demo-ask", items: [SessionProjection.Question(
                        question: "Which buffer should the screen start with?", header: "Buffer", multi: false,
                        options: [
                            SessionProjection.Option(label: "HEPES pH 7.5", detail: "Most stable in the pilot"),
                            SessionProjection.Option(label: "Tris pH 8.0", detail: "Cheapest; its pH drifts with temperature"),
                            SessionProjection.Option(label: "Phosphate pH 7.0", detail: "Matches the assay buffer"),
                        ])])],
                    turns: [
                        turn(.you, 6, "Screen the protein in a few buffers and tell me which keeps it soluble longest."),
                        turn(.claude, 5, "I'll set up a **24-well** screen. Before I order anything:\n\n- three buffers are on hand\n- each needs about 2 mL"),
                    ])
            case "Batch effect check":
                reads[session.id] = SessionProjection(
                    status: "awaiting_plan_approval", agentName: "demo", projectID: "demo",
                    statusLine: "Plan ready for review", planVersion: "demo",
                    turns: [
                        turn(.you, 12, "Do the two sequencing runs differ more than the samples do?"),
                        turn(.claude, 11, "Here's a plan in four steps. It compares the runs before anything else."),
                    ])
            case "Figure 2 rebuild":
                reads[session.id] = SessionProjection(
                    status: "failed", agentName: "demo", projectID: "demo",
                    statusLine: "Stopped: the plotting step ran out of memory",
                    reply: "The panel with every replicate didn't fit in memory. Send a message to try again with one panel per condition.",
                    replyAt: ago(3),
                    turns: [
                        turn(.you, 4, "Rebuild figure 2 with the new colours."),
                        turn(.claude, 3, "The panel with every replicate didn't fit in memory."),
                    ])
            case "Literature sweep":
                reads[session.id] = SessionProjection(
                    status: "processing", agentName: "demo", projectID: "demo",
                    statusLine: "Reading 14 papers on thermal shift assays",
                    toYou: [SessionProjection.Note(text: "Found two reviews that compare dyes. I'm summarising those first.", at: ago(2))],
                    queued: 1,
                    turns: [turn(.you, 4, "Find what's been published on dye choice for thermal shift assays.")])
            case "Plate layout":
                reads[session.id] = SessionProjection(
                    status: "processing", agentName: "demo", projectID: "demo",
                    statusLine: "Laying out the 96-well plate",
                    turns: [turn(.you, 17, "Lay out a 96-well plate: 8 conditions, 3 replicates, controls on the edge.")])
            case "Primer design":
                reads[session.id] = SessionProjection(
                    status: "completed", agentName: "demo", projectID: "demo",
                    reply: "Designed **6 primer pairs**. All have a melting point between 58 and 62 °C.\n\n1. Pair 1 spans the first exon\n2. Pair 2 is the backup\n\nThe table is in the session.",
                    replyAt: ago(9),
                    turns: [
                        turn(.you, 40, "Design primers for the three target genes."),
                        turn(.claude, 9, "Designed 6 primer pairs. All have a melting point between 58 and 62 °C."),
                    ])
            case "Peak calling script", "Reference genome download", "Citation check": // Phase 4 permissions
                reads[session.id] = DemoLive.read(title: session.title, id: session.id, now: now)
            default:
                // "Gel quantification": unreadable, so the phone shows its
                // status and Open on Mac.
                break
            }
        }
        return reads
    }

    /// Settings > Phone on step `step` (1 to 6 open, 7 ready): everything
    /// before it done, nothing after. All made up.
    static func phoneSettings(step: Int, now: Date = Date()) -> PhoneSetupModel {
        var status = RemoteController.Status()
        let phone = TailscalePeer(hostName: "iPhone", os: "iOS", online: true, sameUser: true)
        switch step {
        case ...1:
            status.tailscale = .notInstalled
        case 2:
            status.tailscale = .status(TailscaleStatus(running: false, login: nil, dnsName: nil, httpsEnabled: false))
        default:
            status.tailscale = .status(TailscaleStatus(running: true, login: "you@example.com",
                                                       dnsName: "your-mac.your-tailnet.ts.net",
                                                       httpsEnabled: step >= 4, peers: step >= 5 ? [phone] : []))
        }
        if step >= 6 {
            status.serve = .serving
            status.port = 47280
        }
        let device = RemoteDevice(id: "demo-iphone", name: "iPhone", tokenHash: Data(count: 32),
                                  pairedAt: now, lastSeen: now)
        return PhoneSetupModel(status: status, enabled: step >= 6, phoneSkipped: false,
                               devices: step >= 7 ? [device] : [],
                               code: PairingCode(digits: "123456", issuedAt: now))
    }

    private static func showPage<V: View>(_ view: V, title: String) {
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = title
        window.styleMask = [.titled, .closable]
        window.center()
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        windows.append(window)
        if isQuiet {
            window.orderFrontRegardless()
        } else {
            NSApp.activate()
            window.makeKeyAndOrderFront(nil)
        }
    }

    /// The same way "Choose specimens…" opens Settings. The tab comes from
    /// the command line (`-settingsTab`), so nothing is written.
    private static func showSettings() {
        SettingsWindow.open()
    }
}

/// The toolbar window's content: the window's own colour, and the app's
/// toolbar. Same minimum size as the real content.
private struct DemoToolbarWindow: View {
    var body: some View {
        Color(nsColor: .windowBackgroundColor)
            .frame(minWidth: 900, minHeight: 560)
            .benchToolbar()
    }
}


/// Ivory to a warm clay tint, or slate to a slightly lighter warm dark. It
/// fades out at the top and left, where nothing sits on it, so it has no hard
/// edge to show in a screenshot.
private struct DemoBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
            .mask(fade(from: .leading, to: .trailing, over: 0.2))
            .mask(fade(from: .top, to: .bottom, over: 0.25))
    }

    private var colors: [Color] {
        colorScheme == .dark
            ? [Theme.slate.mix(with: Theme.clay, by: 0.06), Theme.slate.mix(with: Theme.clay, by: 0.2)]
            : [Theme.ivory, Theme.ivory.mix(with: Theme.clay, by: 0.32)]
    }

    /// Clear at the start, solid after `fraction` of the way.
    private func fade(from start: UnitPoint, to end: UnitPoint, over fraction: Double) -> LinearGradient {
        LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: fraction)],
                       startPoint: start, endPoint: end)
    }
}
