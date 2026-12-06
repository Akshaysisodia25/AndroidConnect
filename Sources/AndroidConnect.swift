import SwiftUI
import Combine
import AppKit

struct AndroidDevice: Identifiable, Sendable {
    let id: String
    let model: String
    let wireless: Bool

    var name: String {
        if model == "SM_S928B" || model == "SM-S928B" {
            return "Galaxy S24 Ultra"
        }
        return model.replacingOccurrences(of: "_", with: " ")
    }
}

final class AndroidConnectState: ObservableObject {
    @Published var devices: [AndroidDevice] = []
    @Published var selected = ""
    @Published var status = "Searching for devices..."
    @Published var fps = 60
    @Published var bitrate = 8
    @Published var screenOff = true
    @Published var audio = true
    @Published var refreshing = false
    @Published var mirroring = false
    @Published var mirrorProcess: Process?
}

struct ContentView: View {
    @StateObject private var state = AndroidConnectState()

    private var devices: [AndroidDevice] {
        get { state.devices }
        nonmutating set { state.devices = newValue }
    }

    private var selected: String {
        get { state.selected }
        nonmutating set { state.selected = newValue }
    }

    private var status: String {
        get { state.status }
        nonmutating set { state.status = newValue }
    }

    private var fps: Int {
        get { state.fps }
        nonmutating set { state.fps = newValue }
    }

    private var bitrate: Int {
        get { state.bitrate }
        nonmutating set { state.bitrate = newValue }
    }

    private var screenOff: Bool {
        get { state.screenOff }
        nonmutating set { state.screenOff = newValue }
    }

    private var audio: Bool {
        get { state.audio }
        nonmutating set { state.audio = newValue }
    }

    private var refreshing: Bool {
        get { state.refreshing }
        nonmutating set { state.refreshing = newValue }
    }

    private var mirroring: Bool {
        get { state.mirroring }
        nonmutating set { state.mirroring = newValue }
    }

    private var mirrorProcess: Process? {
        get { state.mirrorProcess }
        nonmutating set { state.mirrorProcess = newValue }
    }

    private var engine: URL {
        Bundle.main.resourceURL!
            .appendingPathComponent("Engine")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                Image(systemName: "iphone.gen3")
                    .font(.system(size: 38))
                    .foregroundStyle(.blue)

                VStack(alignment: .leading) {
                    Text("Android Connect")
                        .font(.largeTitle.bold())
                    Text("Connect. Control. Seamlessly.")
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            HStack {
                Text("Available devices")
                    .font(.headline)

                Spacer()

                Button {
                    refresh()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(refreshing)
            }

            if devices.isEmpty {
                ContentUnavailableView(
                    "No devices found",
                    systemImage: "iphone.slash",
                    description: Text(
                        "Connect an Android phone with USB or wireless debugging."
                    )
                )
                .frame(height: 150)
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(devices) { device in
                            Button {
                                selected = device.id
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "iphone.gen3")
                                        .font(.system(size: 28))

                                    VStack(alignment: .leading) {
                                        Text(device.name)
                                            .font(.headline)

                                        Text(device.wireless
                                            ? "Wireless connection"
                                            : "USB connection")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    Image(systemName:
                                        selected == device.id
                                        ? "checkmark.circle.fill"
                                        : "circle")
                                        .foregroundStyle(.blue)
                                }
                                .padding(12)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color.primary.opacity(0.05))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxHeight: 180)
            }

            Divider()

            Picker("Frame rate", selection: $state.fps) {
                Text("30 FPS").tag(30)
                Text("60 FPS").tag(60)
                Text("120 FPS").tag(120)
            }

            Picker("Video quality", selection: $state.bitrate) {
                Text("4 Mbps").tag(4)
                Text("8 Mbps").tag(8)
                Text("16 Mbps").tag(16)
            }

            Toggle("Turn phone screen off", isOn: $state.screenOff)
            Toggle("Forward phone audio", isOn: $state.audio)

            Button {
                if mirroring {
                    mirrorProcess?.terminate()
                } else {
                    startMirroring()
                }
            } label: {
                Text(mirroring
                    ? "Stop Mirroring"
                    : "Start Mirroring")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(selected.isEmpty && !mirroring)

            Text(status)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)

            Text("Android Connect · v0.1")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity)
        }
        .padding(24)
        .frame(width: 440)
        .task {
            refresh()
        }
    }

    func refresh() {
        refreshing = true
        status = "Searching for devices..."

        let adb = engine.appendingPathComponent("adb")

        Task {
            let found = await Task.detached {
                let process = Process()
                let pipe = Pipe()

                process.executableURL = adb
                process.arguments = ["devices", "-l"]
                process.standardOutput = pipe
                process.standardError = FileHandle.nullDevice

                do {
                    try process.run()
                    let data = pipe.fileHandleForReading
                        .readDataToEndOfFile()
                    process.waitUntilExit()

                    let output = String(
                        decoding: data, as: UTF8.self
                    )

                    return output.split(separator: "\n")
                        .compactMap { line -> AndroidDevice? in
                            let parts = line.split {
                                $0.isWhitespace
                            }

                            guard parts.count >= 2,
                                  parts[1] == "device"
                            else { return nil }

                            let serial = String(parts[0])

                            let model = parts.first {
                                $0.hasPrefix("model:")
                            }.map {
                                String($0.dropFirst(6))
                            } ?? "Android device"

                            return AndroidDevice(
                                id: serial,
                                model: model,
                                wireless: serial.contains(":")
                                    || serial.contains("_adb-tls")
                            )
                        }
                } catch {
                    return [AndroidDevice]()
                }
            }.value

            devices = found

            if !devices.contains(where: {
                $0.id == selected
            }) {
                selected = devices.first(where: {
                    !$0.wireless
                })?.id ?? devices.first?.id ?? ""
            }

            refreshing = false
            status = devices.isEmpty
                ? "No authorized devices found"
                : "\(devices.count) connection(s) available"
        }
    }

    func startMirroring() {
        let process = Process()

        process.executableURL =
            engine.appendingPathComponent("scrcpy")

        var arguments = [
            "-s", selected,
            "--window-borderless",
            "--max-fps=\(fps)",
            "--video-bit-rate=\(bitrate)M",
            "--window-title=Android Connect",
            "--shortcut-mod=lctrl"
        ]

        if screenOff {
            arguments += ["--turn-screen-off", "--stay-awake"]
        }

        if !audio {
            arguments.append("--no-audio")
        }

        process.arguments = arguments

        var env = ProcessInfo.processInfo.environment

        env["ADB"] =
            engine.appendingPathComponent("adb").path

        env["SCRCPY_SERVER_PATH"] =
            engine.appendingPathComponent("scrcpy-server").path

        env["SCRCPY_ICON_DIR"] = engine.path

        process.environment = env

        process.terminationHandler = { finished in
            let code = finished.terminationStatus
            DispatchQueue.main.async {
                mirroring = false
                mirrorProcess = nil
                status = code == 0
                    ? "Mirroring ended"
                    : "Mirroring ended (code \(code))"
            }
        }

        do {
            try process.run()
            mirrorProcess = process
            mirroring = true
            status = "Mirroring Android device..."
        } catch {
            status = error.localizedDescription
        }
    }
}

@main
struct AndroidConnectApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowResizability(.contentSize)
    }
}
