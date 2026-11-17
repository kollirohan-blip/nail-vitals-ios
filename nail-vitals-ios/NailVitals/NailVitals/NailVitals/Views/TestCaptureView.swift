//
//  TestCaptureView.swift
//  NailVitals
//
//  Settings > Research tools > Test capture. A short guided session that
//  records the raw material for the new assessment steps, so their
//  accuracy can be tested on the Mac before they are built:
//
//    - nail photos from above with the flashlight on and then off, under
//      three kinds of room light, and after raising and resting the hand
//    - press-and-release clips at 60 frames per second
//
//  Everything is saved under Documents/Captures (Tools/pull-captures.sh
//  copies it off the phone). Shown only while saveCapturesForTesting is
//  on; never part of the normal assessment.
//

import AVFoundation
import Combine
import SwiftUI

/// One line of the test session.
nonisolated enum TestTask: String, CaseIterable, Identifiable, Codable {
    case daylight, ceiling, warmLamp, raised, rested, refillSelf, refillHelper

    var id: String { rawValue }

    var title: String {
        switch self {
        case .daylight: return "Daylight"
        case .ceiling: return "Ceiling light"
        case .warmLamp: return "Warm lamp"
        case .raised: return "Hand raised"
        case .rested: return "Hand rested"
        case .refillSelf: return "Press, self"
        case .refillHelper: return "Press, helper"
        }
    }

    var instruction: String {
        switch self {
        case .daylight: return "Stand by a window in daylight. Put your nail in the box, facing the camera, about a hand's length away."
        case .ceiling: return "Stand under the normal ceiling light, away from the window. Nail in the box, facing the camera."
        case .warmLamp: return "Stand next to a warm lamp, with other lights off if you can. Nail in the box, facing the camera."
        case .raised: return "Tap Timer and hold this hand above your head. When it ends, take 3 photos straight away."
        case .rested: return "Tap Timer and rest this hand on a table. When it ends, take 3 photos."
        case .refillSelf: return "Hold the phone yourself. Nail in the box. Tap Start and follow the voice: press your nail with your thumb, then let go."
        case .refillHelper: return "Someone else holds the phone. Nail in the box. Tap Start and follow the voice."
        }
    }

    /// How many captures the session asks for.
    var target: Int {
        switch self {
        case .refillSelf: return 5
        default: return 3
        }
    }

    var isRefill: Bool { self == .refillSelf || self == .refillHelper }

    /// Seconds to wait before these photos, when the task has a wait.
    var timerSeconds: Int? {
        switch self {
        case .raised: return 60
        case .rested: return 120
        default: return nil
        }
    }
}

/// What's written next to each test capture.
nonisolated struct TestCaptureNote: Codable {
    var kind: String
    var task: String
    var createdAt: Date
    var participant: String?
    var measuredHand: String?
    var format: String
    /// The guide box as a share of the frame: x, y, width, height.
    var guideBox: [Double]
    var lock: TestCaptureLock?
    /// Top photos: seconds and guide-box colour of each saved frame.
    var onFrames: [FrameNote]?
    var offFrames: [FrameNote]?
    var hasStill: Bool?
    /// Refill: when each spoken cue began, in seconds from the clip's start.
    var cues: [CueNote]?
    var clipSeconds: Double?
    var clipFrameRate: Double?

    nonisolated struct FrameNote: Codable {
        var file: String
        var seconds: Double
        var boxMean: [Double]
        var clipped: Double
    }

    nonisolated struct CueNote: Codable {
        var name: String
        var seconds: Double
    }
}

final class TestCaptureModel: ObservableObject {
    let camera = TestCaptureCamera()

    @Published var task: TestTask = .daylight
    /// nil while starting; false when there's no camera (the simulator).
    @Published var cameraReady: Bool?
    @Published var busy = false
    /// The big word in the middle of the screen while something runs.
    @Published var prompt: String?
    @Published var note = ""
    @Published var warning: String?
    @Published var counts: [TestTask: Int] = [:]
    @Published var timerLeft: Int?

    private let voice = VoiceCoach()
    private var timerTask: Task<Void, Never>?

    var allDone: Bool { TestTask.allCases.allSatisfy { (counts[$0] ?? 0) >= $0.target } }

    func start() async {
        refreshCounts()
        if let next = TestTask.allCases.first(where: { (counts[$0] ?? 0) < $0.target }) { task = next }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraReady = await camera.start()
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            cameraReady = granted ? await camera.start() : false
        default:
            cameraReady = false
        }
    }

    func stop() {
        timerTask?.cancel()
        voice.stop()
        camera.stop()
    }

    // MARK: - Top photos

    func takeTopPhotos() async {
        guard !busy else { return }
        busy = true
        warning = nil
        defer { busy = false; prompt = nil }

        for count in [2, 1] {
            prompt = "\(count)"
            try? await Task.sleep(for: .milliseconds(700))
        }
        prompt = "Hold still"
        let lock = await camera.lock()
        try? await Task.sleep(for: .milliseconds(250))
        let on = await camera.grabFrames(count: 3)
        await camera.setTorch(false)
        try? await Task.sleep(for: .milliseconds(350))
        let off = await camera.grabFrames(count: 3)
        await camera.setTorch(true)
        try? await Task.sleep(for: .milliseconds(300))
        let still = await camera.takeStill()
        await camera.unlock()

        guard on.count == 3, off.count == 3, let folder = Self.newFolder(for: task) else {
            warning = "That one didn't save (\(on.count) + \(off.count) frames). Take it again."
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            return
        }
        var record = baseNote(kind: "top", lock: lock)
        record.onFrames = Self.write(on, named: "on", in: folder)
        record.offFrames = Self.write(off, named: "off", in: folder)
        if let still { try? still.write(to: folder.appendingPathComponent("still.jpg")) }
        record.hasStill = still != nil
        Self.write(record, in: folder)

        let lit = on[1].boxMean, dark = off[1].boxMean
        let glare = on.map(\.clipped).max() ?? 0
        note = String(format: "Saved 3 + 3 frames%@. Light on %.0f / %.0f / %.0f, off %.0f / %.0f / %.0f.",
                      still == nil ? "" : " and a photo", lit[0], lit[1], lit[2], dark[0], dark[1], dark[2])
        if lit[1] < dark[1] + 8 {
            warning = "The flashlight made almost no difference. Move a little closer, or check the light is on."
        } else if glare > 0.03 {
            warning = String(format: "Shine on the nail (%.0f%% of the box is washed out). Tilt it slightly next time.", glare * 100)
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        finishedOne()
    }

    // MARK: - Press and release

    /// The spoken steps, in seconds from the clip's start: 2 s of the
    /// resting nail, 5 s pressed, then 5.5 s of the pink coming back.
    private static let refillScript: [(seconds: Double, name: String, say: String, show: String)] = [
        (2.0, "press", "Press your nail now. Keep pressing.", "PRESS"),
        (4.0, "three", "Three", "PRESS  3"),
        (5.0, "two", "Two", "PRESS  2"),
        (6.0, "one", "One", "PRESS  1"),
        (7.0, "release", "Let go", "LET GO"),
    ]
    private static let refillLength = 12.5

    func recordRefill() async {
        guard !busy else { return }
        busy = true
        warning = nil
        defer { busy = false; prompt = nil }

        prompt = "Keep still"
        voice.speak("Nail in the box. Keep still.")
        try? await Task.sleep(for: .milliseconds(2600))
        let lock = await camera.lock()
        try? await Task.sleep(for: .milliseconds(250))

        guard let folder = Self.newFolder(for: task) else { warning = "Couldn't make a folder to save in."; return }
        let url = folder.appendingPathComponent("clip.mov")
        guard await camera.startClip(to: url) else {
            await camera.unlock()
            try? FileManager.default.removeItem(at: folder)
            warning = "The recording didn't start. Try again."
            return
        }
        let began = Date()
        var cues: [TestCaptureNote.CueNote] = []
        for step in Self.refillScript {
            await Self.sleep(until: began.addingTimeInterval(step.seconds))
            cues.append(.init(name: step.name, seconds: Date().timeIntervalSince(began)))
            prompt = step.show
            voice.speak(step.say)
            if step.name == "release" { UIImpactFeedbackGenerator(style: .rigid).impactOccurred() }
        }
        try? await Task.sleep(for: .milliseconds(1200))
        prompt = "Keep still"
        await Self.sleep(until: began.addingTimeInterval(Self.refillLength))
        let written = await camera.stopClip()
        await camera.unlock()

        guard written else {
            try? FileManager.default.removeItem(at: folder)
            warning = "The clip didn't save. Try again."
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            return
        }
        var record = baseNote(kind: "refill", lock: lock)
        record.cues = cues
        let asset = AVURLAsset(url: url)
        let seconds = (try? await asset.load(.duration).seconds) ?? 0
        var rate = 0.0
        if let track = try? await asset.loadTracks(withMediaType: .video).first {
            rate = Double((try? await track.load(.nominalFrameRate)) ?? 0)
        }
        record.clipSeconds = seconds
        record.clipFrameRate = rate
        Self.write(record, in: folder)

        let megabytes = Double((try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0) / 1_000_000
        note = String(format: "Saved a %.1f s clip at %.0f frames per second (%.0f MB).", seconds, rate, megabytes)
        if rate < 50 {
            warning = String(format: "The clip is only %.0f frames per second; 60 was expected.", rate)
        }
        voice.speak("Done")
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        finishedOne()
    }

    // MARK: - Timer

    func startTimer(seconds: Int) {
        timerTask?.cancel()
        timerLeft = seconds
        voice.speak("Timer started")
        timerTask = Task { [weak self] in
            let end = Date().addingTimeInterval(Double(seconds))
            while !Task.isCancelled {
                let left = Int(end.timeIntervalSinceNow.rounded(.up))
                if left <= 0 { break }
                self?.timerLeft = left
                try? await Task.sleep(for: .milliseconds(250))
            }
            guard !Task.isCancelled else { return }
            self?.timerLeft = nil
            self?.voice.speak("Time. Take the photos now.")
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
    }

    func cancelTimer() {
        timerTask?.cancel()
        timerLeft = nil
    }

    // MARK: - Saving

    private func finishedOne() {
        refreshCounts()
        guard (counts[task] ?? 0) >= task.target,
              let next = TestTask.allCases.first(where: { (counts[$0] ?? 0) < $0.target }) else { return }
        task = next
    }

    private func baseNote(kind: String, lock: TestCaptureLock?) -> TestCaptureNote {
        let box = TestCaptureCamera.guideBox
        return TestCaptureNote(
            kind: kind, task: task.rawValue, createdAt: Date(),
            participant: UserDefaults.standard.string(forKey: StudyRoster.currentKey),
            measuredHand: UserDefaults.standard.string(forKey: "measuredHand"),
            format: camera.formatNote,
            guideBox: [box.minX, box.minY, box.width, box.height].map(Double.init),
            lock: lock)
    }

    private static var capturesFolder: URL? {
        try? FileManager.default
            .url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("Captures", isDirectory: true)
    }

    private static func dayStamp(_ date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd"
        return formatter.string(from: date)
    }

    /// Documents/Captures/test-20261116-153012-daylight/
    private static func newFolder(for task: TestTask) -> URL? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        guard let folder = capturesFolder?
            .appendingPathComponent("test-\(formatter.string(from: Date()))-\(task.rawValue)", isDirectory: true),
              (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil
        else { return nil }
        return folder
    }

    private static func write(_ frames: [TestFrame], named name: String, in folder: URL) -> [TestCaptureNote.FrameNote] {
        frames.enumerated().map { index, frame in
            let file = "\(name)-\(index + 1).jpg"
            try? frame.jpeg.write(to: folder.appendingPathComponent(file))
            return .init(file: file, seconds: frame.seconds, boxMean: frame.boxMean, clipped: frame.clipped)
        }
    }

    private static func write(_ record: TestCaptureNote, in folder: URL) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        try? encoder.encode(record).write(to: folder.appendingPathComponent("meta.json"))
    }

    /// Today's finished captures for each task, counted from what's on disk
    /// (a capture counts once its meta.json exists).
    private func refreshCounts() {
        var found: [TestTask: Int] = [:]
        let prefix = "test-\(Self.dayStamp())-"
        if let folder = Self.capturesFolder,
           let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) {
            for name in names where name.hasPrefix(prefix) {
                guard let task = TestTask.allCases.first(where: { name.hasSuffix("-\($0.rawValue)") }),
                      FileManager.default.fileExists(atPath: folder.appendingPathComponent(name).appendingPathComponent("meta.json").path)
                else { continue }
                found[task, default: 0] += 1
            }
        }
        counts = found
    }

    private static func sleep(until date: Date) async {
        let wait = date.timeIntervalSinceNow
        if wait > 0 { try? await Task.sleep(for: .milliseconds(Int(wait * 1000))) }
    }
}

struct TestCaptureView: View {
    @StateObject private var model = TestCaptureModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if model.cameraReady == true {
                CameraPreviewView(session: model.camera.session)
                    .ignoresSafeArea()
                GeometryReader { geo in
                    guideBox(in: geo.size)
                }
                .ignoresSafeArea()
            }
            VStack(spacing: 0) {
                header
                if model.cameraReady == false {
                    Spacer()
                    Text("The camera isn't available here. Open Test capture on the iPhone, and allow camera access in Settings if it asks.")
                        .font(.body)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(32)
                    Spacer()
                } else {
                    Spacer()
                    if let prompt = model.prompt {
                        Text(prompt)
                            .font(.system(size: 54, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.7), radius: 6)
                            .transition(.opacity)
                    }
                    Spacer()
                    footer
                }
            }
        }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .task {
            UIApplication.shared.isIdleTimerDisabled = true
            await model.start()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            model.stop()
        }
    }

    /// The box the nail goes in, drawn where the saved frames have it. The
    /// preview fills the screen from a 9:16 frame, so the frame's sides
    /// are cropped off-screen.
    private func guideBox(in size: CGSize) -> some View {
        let frameWidth = max(size.width, size.height * 9 / 16)
        let frameHeight = max(size.height, size.width * 16 / 9)
        let box = TestCaptureCamera.guideBox
        let rect = CGRect(x: (size.width - frameWidth) / 2 + box.minX * frameWidth,
                          y: (size.height - frameHeight) / 2 + box.minY * frameHeight,
                          width: box.width * frameWidth, height: box.height * frameHeight)
        return RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(model.busy ? Theme.adjusting : Color.white, style: StrokeStyle(lineWidth: 3, dash: model.busy ? [] : [10, 8]))
            .frame(width: rect.width, height: rect.height)
            .position(x: rect.midX, y: rect.midY)
            .accessibilityHidden(true)
    }

    private var header: some View {
        VStack(spacing: 10) {
            HStack {
                Button("Close") { dismiss() }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text("Test capture")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                // Balances the Close button so the title sits in the middle.
                Text("Close").font(.body.weight(.semibold)).hidden()
            }
            ScrollViewReader { scroller in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(TestTask.allCases) { task in
                            taskChip(task).id(task)
                        }
                    }
                }
                .onChange(of: model.task) { _, task in
                    withAnimation { scroller.scrollTo(task, anchor: .center) }
                }
            }
            Text(model.allDone ? "All done. Plug the phone into the Mac and tell Claude." : model.task.instruction)
                .font(.subheadline)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.black.opacity(0.72))
    }

    private func taskChip(_ task: TestTask) -> some View {
        let done = model.counts[task] ?? 0
        let selected = model.task == task
        return Button {
            guard !model.busy else { return }
            model.cancelTimer()
            model.task = task
        } label: {
            HStack(spacing: 6) {
                if done >= task.target {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.aligned)
                }
                Text("\(task.title) \(done)/\(task.target)")
                    .font(.footnote.weight(.semibold))
                    .monospacedDigit()
            }
            .foregroundStyle(selected ? Color.black : Color.white)
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .background(selected ? Color.white : Color.white.opacity(0.16), in: Capsule())
        }
        .accessibilityLabel("\(task.title), \(done) of \(task.target) done")
    }

    private var footer: some View {
        VStack(spacing: 12) {
            if let warning = model.warning {
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.adjusting)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !model.note.isEmpty {
                Text(model.note)
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 12) {
                if let seconds = model.task.timerSeconds {
                    Button {
                        if model.timerLeft == nil { model.startTimer(seconds: seconds) } else { model.cancelTimer() }
                    } label: {
                        Label(model.timerLeft.map { "\($0) s" } ?? "Timer", systemImage: "timer")
                            .font(.headline)
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .disabled(model.busy)
                }
                Button {
                    Task {
                        if model.task.isRefill { await model.recordRefill() } else { await model.takeTopPhotos() }
                    }
                } label: {
                    Label(model.task.isRefill ? "Start" : "Take photo",
                          systemImage: model.task.isRefill ? "record.circle" : "camera.fill")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(model.busy ? Color.white.opacity(0.4) : Color.white,
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .disabled(model.busy || model.cameraReady != true)
            }
        }
        .padding(16)
        .background(.black.opacity(0.72))
    }
}
