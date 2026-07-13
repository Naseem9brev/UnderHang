import Foundation
import os.log

final class AdapterBackend: NSObject, NowPlayingBackend {
    var onChange: ((NowPlayingInfo?) -> Void)?

    private struct StreamEnvelope: Decodable {
        let type: String
        let diff: Bool?
        let payload: Payload?
    }

    private struct Payload: Decodable {
        let bundleIdentifier: String?
        let parentApplicationBundleIdentifier: String?
        let playing: Bool?
        let title: String?
        let artist: String?
        let album: String?
        let duration: Double?
        let elapsedTime: Double?
        let artworkData: Data?
        let trackNumber: Int?
        let totalTrackCount: Int?
        let shuffleMode: Int?
        let repeatMode: Int?
        let mediaType: String?
    }

    private enum Command: String {
        case stream = "stream"
        case get = "get"
        case send = "send"
        case seek = "seek"
        case shuffle = "shuffle"
        case repeatMode = "repeat"
    }

    private let decoder = JSONDecoder()
    private let ioQueue = DispatchQueue(label: "ai.underhang.adapter")
    private var process: Process?
    private var outputBuffer = Data()
    private var didLogMissingAdapter = false

    private var bundleDirectoryURL: URL? {
        Bundle.main.resourceURL?.appendingPathComponent("mediaremote-adapter", isDirectory: true)
    }

    private var scriptURL: URL? {
        bundleDirectoryURL?.appendingPathComponent("mediaremote-adapter.pl")
    }

    private var frameworkURL: URL? {
        Bundle.main.privateFrameworksURL?.appendingPathComponent("MediaRemoteAdapter.framework", isDirectory: true)
    }

    func start() {
        guard adapterIsAvailable else {
            publish(nil)
            logMissingAdapterOnce()
            return
        }
        startStream()
    }

    func stop() {
        process?.terminate()
        process = nil
    }

    func playPause() {
        run(command: .send, arguments: ["2"])
    }

    func next() {
        run(command: .send, arguments: ["4"])
    }

    func previous() {
        run(command: .send, arguments: ["5"])
    }

    func seek(to time: TimeInterval) {
        run(command: .seek, arguments: [String(Int((time * 1_000_000).rounded()))])
    }

    func toggleShuffle() {
        run(command: .send, arguments: ["6"])
    }

    func toggleRepeat() {
        run(command: .send, arguments: ["7"])
    }

    private var adapterIsAvailable: Bool {
        guard let scriptURL, let frameworkURL else { return false }
        return FileManager.default.fileExists(atPath: scriptURL.path) &&
        FileManager.default.fileExists(atPath: frameworkURL.path)
    }

    private func startStream() {
        stop()

        guard let scriptURL, let frameworkURL else {
            publish(nil)
            logMissingAdapterOnce()
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = [scriptURL.path, frameworkURL.path, Command.stream.rawValue, "--no-diff"]

        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = errorPipe

        outputPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            guard let self else { return }
            let data = handle.availableData
            guard !data.isEmpty else { return }
            self.ioQueue.async {
                self.outputBuffer.append(data)
                self.consumeOutputBuffer()
            }
        }

        process.terminationHandler = { [weak self] _ in
            self?.publish(nil)
        }

        do {
            try process.run()
            self.process = process
        } catch {
            publish(nil)
            logMissingAdapterOnce()
        }
    }

    private func consumeOutputBuffer() {
        while let newlineRange = outputBuffer.range(of: Data([0x0A])) {
            let lineData = outputBuffer.subdata(in: outputBuffer.startIndex..<newlineRange.lowerBound)
            outputBuffer.removeSubrange(outputBuffer.startIndex..<newlineRange.upperBound)
            guard !lineData.isEmpty else { continue }
            guard let line = String(data: lineData, encoding: .utf8) else { continue }
            parse(line: line)
        }
    }

    private func parse(line: String) {
        guard let data = line.data(using: .utf8) else { return }
        guard let envelope = try? decoder.decode(StreamEnvelope.self, from: data) else { return }
        guard envelope.type == "data" else { return }
        guard let payload = envelope.payload else {
            publish(nil)
            return
        }

        guard let title = payload.title, !title.isEmpty else {
            publish(nil)
            return
        }

        let nowPlaying = NowPlayingInfo(
            title: title,
            artist: payload.artist,
            album: payload.album,
            artwork: payload.artworkData,
            elapsed: payload.elapsedTime ?? 0,
            duration: payload.duration ?? 0,
            isPlaying: payload.playing ?? false,
            appBundleID: payload.bundleIdentifier ?? payload.parentApplicationBundleIdentifier,
            trackNumber: payload.trackNumber,
            totalTrackCount: payload.totalTrackCount
        )
        publish(nowPlaying)
    }

    private func run(command: Command, arguments: [String] = []) {
        guard let scriptURL, let frameworkURL, adapterIsAvailable else {
            logMissingAdapterOnce()
            publish(nil)
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = [scriptURL.path, frameworkURL.path, command.rawValue] + arguments
        process.standardOutput = Pipe()
        process.standardError = Pipe()

        do {
            try process.run()
        } catch {
            logMissingAdapterOnce()
        }
    }

    private func publish(_ info: NowPlayingInfo?) {
        DispatchQueue.main.async { [weak self] in
            self?.onChange?(info)
        }
    }

    private func logMissingAdapterOnce() {
        guard !didLogMissingAdapter else { return }
        didLogMissingAdapter = true
        os_log("UnderHang: mediaremote-adapter helper files are missing; using empty state", type: .error)
    }
}
