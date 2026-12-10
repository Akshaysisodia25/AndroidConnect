import CoreImage
import SwiftUI
import Combine
import AppKit

struct AndroidDevice: Identifiable, Sendable {
    let id: String
    let model: String
    let wireless: Bool

    var hardwareSerial: String = ""
    var marketName: String = ""

    var physicalID: String {
        hardwareSerial.isEmpty ? id : hardwareSerial
    }


    var name: String {
        if !marketName.isEmpty {
            return marketName
        }
        return model.replacingOccurrences(of: "_", with: " ")
    }
}

final class AndroidConnectState: ObservableObject {

    @Published var hotspotBusy = false
    @Published var hotspotConfirmation = false
    @Published var hotspotMessage = "Connect USB and join your phone's hotspot."
    @Published var hotspotEndpoint = ""
    @Published var hotspotUSBSerial = ""

    @Published var usbSwitchTarget = ""
    @Published var activeWirelessSession = false
    @Published var activeHardwareSerial = ""

    @Published var devices: [AndroidDevice] = []
    @Published var selected =
        UserDefaults.standard.string(
            forKey: "connection.lastSelectedDevice"
        ) ?? "" {
        didSet {
            if !selected.isEmpty {
                UserDefaults.standard.set(
                    selected,
                    forKey: "connection.lastSelectedDevice"
                )
            }
        }
    }
    @Published var status = "Searching for devices..."
    @Published var fps = 60
    @Published var bitrate = 8
    @Published var screenOff = true
    @Published var audio = true
    @Published var refreshing = false
    @Published var mirroring = false
    @Published var reconnectTarget = ""
    @Published var reconnectAttempts = 0
    @Published var manualStop = false
    @Published var mirrorProcess: Process?
}

struct ContentView: View {
    @StateObject private var state = AndroidConnectState()

    private var usbSwitchTarget: String {
        get { state.usbSwitchTarget }
        nonmutating set { state.usbSwitchTarget = newValue }
    }
    private var activeWirelessSession: Bool {
        get { state.activeWirelessSession }
        nonmutating set { state.activeWirelessSession = newValue }
    }
    private var activeHardwareSerial: String {
        get { state.activeHardwareSerial }
        nonmutating set { state.activeHardwareSerial = newValue }
    }


    @AppStorage("connection.preferUSB")
    private var preferUSB = false


    private var reconnectTarget: String {
        get { state.reconnectTarget }
        nonmutating set { state.reconnectTarget = newValue }
    }

    private var reconnectAttempts: Int {
        get { state.reconnectAttempts }
        nonmutating set { state.reconnectAttempts = newValue }
    }

    private var manualStop: Bool {
        get { state.manualStop }
        nonmutating set { state.manualStop = newValue }
    }

    @StateObject private var navigation = DashboardNavigation()
    @AppStorage("connection.autoReconnect")
    private var autoReconnect = true

    @AppStorage("dashboard.theme") private var theme = "System"
    @AppStorage("dashboard.titleBar") private var titleBar = true
    @AppStorage("dashboard.rememberLayout")
    private var rememberLayout = true

    @AppStorage("dashboard.cornerRadius")
    private var cornerRadius = 24.0

    @AppStorage("dashboard.windowTitle") private var windowTitle = "Android Connect"
    @AppStorage("dashboard.alwaysOnTop") private var alwaysOnTop = false
    @AppStorage("dashboard.fps") private var savedFPS = 60
    @AppStorage("dashboard.bitrate") private var savedBitrate = 25
    @AppStorage("dashboard.audio") private var savedAudio = true
    @AppStorage("dashboard.screenOff") private var savedScreenOff = true

    private let pages = [
        ("Overview", "house"),
        ("Devices", "iphone"),
        ("Connection", "cable.connector"),
        ("Appearance", "macwindow"),
        ("Controls", "computermouse"),
        ("Display", "display"),
        ("Audio", "speaker.wave.2"),
        ("Shortcuts", "keyboard"),
        ("General", "gearshape"),
        ("How to Use", "book"),
        ("About", "info.circle")
    ]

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
        NavigationSplitView {
            List {
                Section("Android Connect") {
                    ForEach(pages, id: \.0) { item in
                        Button {
                            navigation.page = item.0
                        } label: {
                            Label(item.0, systemImage: item.1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 5)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(
                            navigation.page == item.0
                            ? Color.accentColor.opacity(0.16)
                            : Color.clear
                        )
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 190, ideal: 220)
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text(navigation.page)
                        .font(.largeTitle.bold())

                    Divider()

                    pageContent
                }
                .padding(28)
                .frame(maxWidth: 760, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .frame(minWidth: 850, minHeight: 580)
        .preferredColorScheme(
            theme == "Dark" ? .dark :
            theme == "Light" ? .light : nil
        )
        .task {
                while !Task.isCancelled {
                    do {
                        try await Task.sleep(
                            nanoseconds: 3_000_000_000
                        )
                    } catch {
                        break
                    }

                    if !refreshing && (!mirroring || preferUSB) {
                        refresh()
                    }
                }
            }
            .task {
            refresh()
        }
    }

    @ViewBuilder
    private var pageContent: some View {
        switch navigation.page {
        case "Overview":
            Label("Your Android. On your Mac.", systemImage: "iphone")
                .font(.title2.bold())

            Text("Connect, control and mirror your Android device.")
                .foregroundStyle(.secondary)

            GroupBox("USB connection") {
                Text("Connect your phone using a USB data cable and enable USB debugging.")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }

            GroupBox("Mobile hotspot") {
                Text("Connect your Mac to your phone's hotspot. Wireless ADB setup is required.")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }

            devicePanel

        case "Devices":
            devicePanel

        case "Connection":
        GroupBox("Automatic reconnection") {
            VStack(alignment: .leading, spacing: 10) {
                Toggle("Automatically reconnect",
                       isOn: $autoReconnect)

                Text("Resume mirroring after an unexpected connection loss.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(10)
        }

        GroupBox("Connection preference") {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("Prefer USB when available",
                               isOn: $preferUSB)

                        Text("Switch to USB when the same phone is connected by cable. Mirroring may briefly pause.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(10)
                }

                hotspotPanel

                WirelessPairingPanel(
                    adb: engine.appendingPathComponent("adb"),
                    onPaired: { refresh() }
                )

                GroupBox("Wi-Fi connection") {
            Text("Connect to the same Wi-Fi network and enable wireless debugging.")
                .padding(10)
        }

            GroupBox("Connection methods") {
                VStack(alignment: .leading, spacing: 12) {
                    Label("USB — recommended", systemImage: "cable.connector")
                    Label("Mobile hotspot", systemImage: "wifi")
                    Text("Hotspot mirroring supports USB-assisted activation.")
                        .foregroundStyle(.secondary)
                    Button("Refresh devices") { refresh() }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
            }

        case "Appearance":
            GroupBox("Mirroring window") {
                VStack(alignment: .leading, spacing: 16) {
                    Toggle("Show title bar", isOn: $titleBar)
                    TextField("Window title", text: $windowTitle)
                    Toggle("Always on top", isOn: $alwaysOnTop)

                    Toggle(
                        "Remember window size and position",
                        isOn: $rememberLayout
                    )

                    Text("Restore your previous mirroring window layout.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Divider()

                    HStack {
                        Text("Corner radius")
                        Spacer()
                        Text("\(Int(cornerRadius)) pt")
                            .monospacedDigit()
                    }

                    Slider(
                        value: $cornerRadius,
                        in: 0...50,
                        step: 1
                    )

                    HStack {
                        Text("Square")
                        Spacer()
                        Text("Rounded")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)

                    RoundedRectangle(cornerRadius: CGFloat(cornerRadius))
                        .fill(Color.accentColor.opacity(0.15))
                        .overlay {
                            RoundedRectangle(
                                cornerRadius: CGFloat(cornerRadius)
                            )
                            .strokeBorder(Color.secondary, lineWidth: 1)
                        }
                        .frame(width: 110, height: 200)
                        .frame(maxWidth: .infinity)

                    Button("Reset corner radius") {
                        rememberLayout = true
                cornerRadius = 24
                    }

                    Text("Custom radius applies to borderless mirroring. Restart mirroring to apply.")

                        .foregroundStyle(.secondary)
                    Text("Window changes apply when mirroring starts again.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(10)
            }

        case "Controls":
            GroupBox("Input profiles") {
                VStack(alignment: .leading, spacing: 12) {
                    Label("Trackpad", systemImage: "trackpad")
                    Text("Click, drag and two-finger scrolling.")
                    Divider()
                    Label("Mouse", systemImage: "computermouse")
                    Text("Left click, right click and scroll wheel.")
                    Divider()
                    Text("Custom input profiles and gesture mapping are planned for the next engine update.")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
            }

        case "Display":
            GroupBox("Video quality") {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("Maximum frame rate", selection: $savedFPS) {
                        ForEach([30, 60, 90, 120], id: \.self) {
                            Text("\($0) FPS").tag($0)
                        }
                    }
                    Picker("Video bitrate", selection: $savedBitrate) {
                        ForEach([4, 8, 12, 16, 20, 25, 30, 40], id: \.self) {
                            Text("\($0) Mbps").tag($0)
                        }
                    }
                    Toggle("Turn phone screen off", isOn: $savedScreenOff)
                    Text("Changes apply to the next mirroring session.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(10)
            }

        case "Audio":
            GroupBox("Audio forwarding") {
                Toggle("Play phone audio on Mac", isOn: $savedAudio)
                    .padding(10)
            }

        case "Shortcuts":
            GroupBox("Mirroring shortcuts") {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Control + H — Android Home")
                    Text("Control + B — Android Back")
                    Text("Control + S — Recent apps")
                    Text("Control + F — Fullscreen")
                    Text("Custom shortcut mapping is planned.")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
            }

        case "General":
            GroupBox("Application appearance") {
                Picker("Theme", selection: $theme) {
                    Text("System").tag("System")
                    Text("Light").tag("Light")
                    Text("Dark").tag("Dark")
                }
                .padding(10)
            }

            Button("Reset preferences") {
                    preferUSB = false
                autoReconnect = true
                cornerRadius = 24
                theme = "System"
                titleBar = true
                windowTitle = "Android Connect"
                alwaysOnTop = false
                savedFPS = 60
                savedBitrate = 25
                savedAudio = true
                savedScreenOff = true
            }

        case "How to Use":
            GroupBox("1. Prepare your Android phone") {
                Text("Open Settings, find Build number and tap it seven times to enable Developer options. Then enable USB debugging.")
                    .padding(10)
            }

            GroupBox("2. Connect using USB") {
                Text("Connect a USB data cable, unlock your phone and approve the debugging authorization prompt. Select your device and start mirroring.")
                    .padding(10)
            }

            GroupBox("3. Connect using hotspot") {
                Text("Enable your phone's mobile hotspot and join it from your Mac. Wireless ADB must be enabled and authorized. Availability depends on the phone.")
                    .padding(10)
            }

            GroupBox("Troubleshooting") {
                Text("Check your cable, debugging authorization and network connection. Refresh the device list before starting mirroring.")
                    .padding(10)
            }

        default:
            Image(systemName: "iphone.gen3")
                .font(.system(size: 64))
                .foregroundStyle(.blue)
            Text("Android Connect")
                .font(.title.bold())
            Text("v0.2 — Dashboard development build")
                .foregroundStyle(.secondary)
            Text("Powered by scrcpy, ADB, SDL3, FFmpeg and libusb.")
            Text("Open-source notices and release compliance are being prepared separately.")
                .foregroundStyle(.secondary)
        }
    }



    @MainActor
    private func disableHotspot() {

        let usbDevices = devices.filter {
            !$0.wireless
        }

        guard usbDevices.count == 1,
              let device = usbDevices.first,
              !state.hotspotBusy,
              !mirroring else {
            return
        }

        guard state.hotspotUSBSerial.isEmpty ||
              state.hotspotUSBSerial == device.id else {
            state.hotspotMessage =
                "Reconnect the original USB phone."
            return
        }

        let adb = engine.appendingPathComponent("adb")
        let serial = device.id
        let savedEndpoint = state.hotspotEndpoint

        state.hotspotBusy = true
        state.hotspotMessage = "Disabling legacy wireless ADB..."

        Task {
            defer {
                state.hotspotBusy = false
                refresh()
            }

            do {
                let endpoint: String
                if savedEndpoint.isEmpty,
                   let address = try? await HotspotBackend.hotspotAddress(
                       adb: adb,
                       usbSerial: serial
                   ) {
                    endpoint = address + ":5555"
                } else {
                    endpoint = savedEndpoint
                }

                try await HotspotBackend.disable(
                    adb: adb,
                    usbSerial: serial
                )

                if !endpoint.isEmpty {
                    _ = try? await HotspotBackend.run(
                        adb,
                        ["disconnect", endpoint]
                    )
                }

                state.hotspotEndpoint = ""
                state.hotspotUSBSerial = ""

                state.hotspotMessage =
                    "Legacy wireless ADB is disabled. USB mirroring is available."

            } catch {
                state.hotspotMessage =
                    "Unable to confirm deactivation. " +
                    error.localizedDescription +
                    " Restart the phone if necessary."
            }
        }
    }

    private var hotspotPanel: some View {

        GroupBox("Mobile Hotspot") {
            VStack(alignment: .leading, spacing: 12) {

                Label("Offline wireless mirroring",
                      systemImage: "wifi")
                    .font(.headline)

                Text("Connect your phone using USB and join its mobile hotspot from your Mac.")
                    .foregroundStyle(.secondary)

                HStack {
                    Text("USB device")
                    Spacer()
                    Text(devices.contains(where: {
                        !$0.wireless
                    }) ? "Connected" : "Not connected")
                        .foregroundStyle(.secondary)
                }

                Button("Enable Hotspot Mirroring") {
                    state.hotspotConfirmation = true
                }
                .buttonStyle(.borderedProminent)
                .disabled(
                    state.hotspotBusy ||
                    mirroring ||
                    devices.filter {
                        !$0.wireless
                    }.count != 1
                )

                Button("Disable Hotspot Mirroring") {
                    disableHotspot()
                }
                .buttonStyle(.bordered)
                .disabled(
                    state.hotspotBusy ||
                    mirroring ||
                    devices.filter {
                        !$0.wireless
                    }.count != 1
                )

                if state.hotspotBusy {
                    ProgressView()
                        .controlSize(.small)
                }

                Text(state.hotspotMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text("Legacy wireless ADB is unencrypted. Use only on trusted, password-protected networks.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text("USB activation may be required after restarting your phone.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
        }
        .alert(
            "Enable legacy wireless ADB?",
            isPresented: $state.hotspotConfirmation
        ) {
            Button("Cancel", role: .cancel) {}

            Button("Enable") {
                enableHotspot()
            }
        } message: {
            Text("This enables unencrypted ADB on your phone's network interfaces. Continue only on a trusted network.")
        }
    }

    @MainActor
    private func enableHotspot() {

        let usbDevices = devices.filter {
            !$0.wireless
        }

        guard usbDevices.count == 1,
              let device = usbDevices.first,
              !state.hotspotBusy,
              !mirroring else {
            return
        }

        let adb = engine.appendingPathComponent("adb")
        let serial = device.id

        state.hotspotUSBSerial = serial
        state.hotspotBusy = true
        state.hotspotMessage = "Verifying phone and hotspot network..."

        Task {
            defer {
                state.hotspotBusy = false
                refresh()
            }

            do {
                let endpoint = try await HotspotBackend.enable(
                    adb: adb,
                    usbSerial: serial
                )

                state.hotspotEndpoint = endpoint

                state.hotspotMessage =
                    "Hotspot connected. You can disconnect USB."

            } catch {
                state.hotspotMessage =
                    error.localizedDescription +
                    " Legacy ADB may still be enabled. Keep USB connected and disable USB debugging or restart the phone if necessary."
            }
        }
    }

    private var devicePanel: some View {

        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Available devices").font(.headline)
                Spacer()
                Button {
                    refresh()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(refreshing)
            }

            if devices.isEmpty {
                ContentUnavailableView(
                    "No devices found",
                    systemImage: "iphone.slash",
                    description: Text("Connect and authorize your Android phone.")
                )
                .frame(height: 150)
            } else {
                ForEach(devices) { device in
                    Button {
                        selected = device.id
                    } label: {
                        HStack {
                            Image(systemName: "iphone")
                            VStack(alignment: .leading) {
                                Text(device.name).font(.headline)
                                Text(device.wireless ? "Wireless" : "USB")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: selected == device.id
                                ? "checkmark.circle.fill" : "circle")
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.primary.opacity(0.06))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            Button(mirroring ? "Stop Mirroring" :
        (!reconnectTarget.isEmpty ? "Cancel Reconnection" : "Start Mirroring")) {
                if mirroring {
                manualStop = true
                reconnectTarget = ""
                mirrorProcess?.terminate()
            } else if !reconnectTarget.isEmpty {
                reconnectTarget = ""
                reconnectAttempts = 0
                status = "Reconnection cancelled"
            } else {
                reconnectAttempts = 0
                startMirroring()
            }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(selected.isEmpty && !mirroring && reconnectTarget.isEmpty)

            Text(status)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    func refresh() {
        guard !refreshing && (!mirroring || preferUSB) else { return }

        refreshing = true
        if !mirroring {
            status = "Searching for devices..."
        }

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
                                  String(parts[1]) == "device"
                            else { return nil }

                            let serial = String(parts[0])
                            guard !serial.hasPrefix("emulator-")
                            else { return nil }

                            let model = parts.first {
                                $0.hasPrefix("model:")
                            }.map {
                                String($0.dropFirst(6))
                            } ?? "Android device"

                            let identityProcess = Process()
                    let identityPipe = Pipe()

                    identityProcess.executableURL = adb
                    identityProcess.arguments = [
                        "-s", serial, "shell",
                        "getprop", "ro.serialno"
                    ]

                    identityProcess.standardInput = FileHandle.nullDevice
                    identityProcess.standardOutput = identityPipe
                    identityProcess.standardError = FileHandle.nullDevice

                    var hardwareSerial = ""

                    do {
                        try identityProcess.run()

                        let deadline = Date().addingTimeInterval(2)

                        while identityProcess.isRunning &&
                              Date() < deadline {
                            Thread.sleep(forTimeInterval: 0.02)
                        }

                        if identityProcess.isRunning {
                            identityProcess.terminate()
                        } else if identityProcess.terminationStatus == 0 {
                            let data = identityPipe.fileHandleForReading
                                .readDataToEndOfFile()

                            hardwareSerial = String(
                                decoding: data, as: UTF8.self
                            ).trimmingCharacters(
                                in: .whitespacesAndNewlines
                            )

                            if hardwareSerial.lowercased() == "unknown" {
                                hardwareSerial = ""
                            }
                        }
                    } catch {
                        hardwareSerial = ""
                    }

                    var marketName = ""
                    do {
                        let propProcess = Process()
                        let propPipe = Pipe()
                        propProcess.executableURL = adb
                        propProcess.arguments = ["-s", serial, "shell", "getprop", "ro.product.marketname"]
                        propProcess.standardOutput = propPipe
                        propProcess.standardError = FileHandle.nullDevice
                        try propProcess.run()

                        let propDeadline = Date().addingTimeInterval(0.35)
                        while propProcess.isRunning && Date() < propDeadline {
                            Thread.sleep(forTimeInterval: 0.02)
                        }
                        if propProcess.isRunning {
                            propProcess.terminate()
                        } else if propProcess.terminationStatus == 0 {
                            let data = propPipe.fileHandleForReading.readDataToEndOfFile()
                            let value = String(decoding: data, as: UTF8.self)
                                .trimmingCharacters(in: .whitespacesAndNewlines)
                            if !value.isEmpty && value.lowercased() != "unknown" {
                                marketName = value
                            }
                        }
                    } catch {
                        marketName = ""
                    }

                    return AndroidDevice(
                                id: serial,
                                model: model,
                                wireless: serial.contains(":")
                                    || serial.contains("_adb-tls"),
                        hardwareSerial: hardwareSerial,
                        marketName: marketName
                            )
                        }
                } catch {
                    return [AndroidDevice]()
                }
            }.value

            if mirroring {
                refreshing = false

                guard preferUSB,
                      activeWirelessSession,
                      !manualStop,
                      usbSwitchTarget.isEmpty,
                      !activeHardwareSerial.isEmpty,
                      let running = mirrorProcess,
                      running.isRunning
                else { return }

                guard let candidate = found.first(where: {
                    !$0.wireless &&
                    $0.hardwareSerial == activeHardwareSerial
                }) else { return }

                devices = found
                usbSwitchTarget = candidate.id
                status = "Switching to USB..."
                running.terminate()
                return
            }

            devices = found

            if !reconnectTarget.isEmpty {
                if !autoReconnect {
                    reconnectTarget = ""
                    reconnectAttempts = 0
                } else if let candidate = devices.filter({
                    if reconnectTarget.hasPrefix("hardware:") {
                        return !$0.hardwareSerial.isEmpty &&
                            "hardware:" + $0.hardwareSerial == reconnectTarget
                    }
                    return $0.id == reconnectTarget
                }).sorted(by: {
                    !$0.wireless && $1.wireless
                }).first {
                    if reconnectAttempts < 5 {
                        reconnectAttempts += 1
                        selected = candidate.id
                        refreshing = false
                        startMirroring()
                        return
                    } else {
                        reconnectTarget = ""
                        reconnectAttempts = 0
                        refreshing = false
                        status = "Reconnection limit reached"
                        return
                    }
                } else {
                    refreshing = false
                    status = "Waiting for disconnected device..."
                    return
                }
            }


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
        guard !mirroring && !selected.isEmpty else { return }

        manualStop = false
        reconnectTarget = ""
        let sessionDevice = selected
        let sessionHardware = devices.first(where: {
            $0.id == sessionDevice
        })?.hardwareSerial ?? ""

        activeWirelessSession = devices.first(where: {
            $0.id == sessionDevice
        })?.wireless ?? false

        activeHardwareSerial = sessionHardware
        usbSwitchTarget = ""

        let sessionStarted = Date()

        let process = Process()

        process.executableURL =
            engine.appendingPathComponent("scrcpy")

        var arguments = [
            "-s", selected,
            "--window-borderless",
            "--max-fps=\(savedFPS)",
            "--video-bit-rate=\(savedBitrate)M",
            "--window-title=\(windowTitle)",
            "--shortcut-mod=lctrl"
        ]

        if !titleBar {
            arguments.append("--window-borderless")
        }

        if alwaysOnTop {
            arguments.append("--always-on-top")
        }

        if savedScreenOff {
            arguments += ["--turn-screen-off", "--stay-awake"]
        }

        if !savedAudio {
            arguments.append("--no-audio")
        }

        process.arguments = arguments

        var env = ProcessInfo.processInfo.environment

        env["ADB"] =
            engine.appendingPathComponent("adb").path

        env["SCRCPY_SERVER_PATH"] =
            engine.appendingPathComponent("scrcpy-server").path

        env["SCRCPY_ICON_DIR"] = engine.path


        env["ANDROID_CONNECT_RADIUS"] = String(cornerRadius)


        env["ANDROID_CONNECT_REMEMBER_LAYOUT"] =
            rememberLayout ? "1" : "0"

        process.environment = env



        process.terminationHandler = { finished in
            let code = finished.terminationStatus
            DispatchQueue.main.async {
                mirroring = false
                mirrorProcess = nil

                let pendingUSB = usbSwitchTarget
                usbSwitchTarget = ""

                if !pendingUSB.isEmpty,
                   !manualStop,
                   preferUSB {
                    selected = pendingUSB
                    reconnectAttempts = 0
                    startMirroring()
                    return
                }

                if Date().timeIntervalSince(sessionStarted) > 15 {
                    reconnectAttempts = 0
                }

                if !manualStop && autoReconnect && code == 2 {
                    reconnectTarget = sessionHardware.isEmpty
                        ? sessionDevice
                        : "hardware:" + sessionHardware
                    status = "Waiting to reconnect..."
                    return
                }

                reconnectTarget = ""
                reconnectAttempts = 0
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
        .defaultSize(width: 1000, height: 700)
    }
}


final class DashboardNavigation: ObservableObject {
    @Published var page = "Overview"
}


private final class WirelessPairingState: ObservableObject {
    @Published var endpoint = ""
    @Published var pairingCode = ""
    @Published var message = ""
    @Published var busy = false
}

private struct WirelessPairingPanel: View {
    @StateObject private var pairingState = WirelessPairingState()

    let adb: URL
    let onPaired: () -> Void






    private var validEndpoint: Bool {
        let parts = pairingState.endpoint.split(separator: ":")
        guard parts.count == 2,
              let port = Int(parts[1]),
              (1...65535).contains(port)
        else { return false }

        let octets = parts[0].split(separator: ".")
        return octets.count == 4 &&
            octets.allSatisfy { UInt8($0) != nil }
    }

    private var validCode: Bool {
        pairingState.pairingCode.utf8.count == 6 &&
        pairingState.pairingCode.utf8.allSatisfy {
            (48...57).contains($0)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            QRPairingPanel(adb: adb, onPaired: onPaired)

            GroupBox("Wireless pairing") {
            VStack(alignment: .leading, spacing: 12) {
                Label("Pair a new Android device",
                      systemImage: "iphone")

                Text("On your phone, open Developer options, Wireless debugging, then Pair device with pairing code.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                TextField("Pairing IP address and port",
                          text: $pairingState.endpoint)

                SecureField("Six-digit pairing code",
                            text: $pairingState.pairingCode)

                HStack {
                    Button("Pair device") {
                        pair()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(
                        pairingState.busy || !validEndpoint || !validCode
                    )

                    if pairingState.busy {
                        ProgressView()
                            .controlSize(.small)
                    }
                }

                if !pairingState.message.isEmpty {
                    Text(pairingState.message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(10)
        }
        }
    }

    private func pair() {
        let address = pairingState.endpoint
        let code = pairingState.pairingCode
        let executable = adb

        pairingState.pairingCode = ""
        pairingState.busy = true
        pairingState.message = "Pairing with Android device..."

        Task {
            let success = await Task.detached {
                let process = Process()
                let input = Pipe()
                let output = Pipe()

                process.executableURL = executable
                process.arguments = ["pair", address]
                process.standardInput = input
                process.standardOutput = output
                process.standardError = output

                do {
                    try process.run()

                    try input.fileHandleForWriting.write(
                        contentsOf: Data((code + "\n").utf8)
                    )
                    try input.fileHandleForWriting.close()

                    let deadline = Date()
                        .addingTimeInterval(20)

                    while process.isRunning &&
                          Date() < deadline {
                        try? await Task.sleep(nanoseconds: 100_000_000)
                    }

                    if process.isRunning {
                        process.terminate()
                        return false
                    }

                    let data = output.fileHandleForReading
                        .readDataToEndOfFile()

                    let result = String(
                        decoding: data, as: UTF8.self
                    )

                    return process.terminationStatus == 0 &&
                        result.contains("Successfully paired")
                } catch {
                    if process.isRunning {
                        process.terminate()
                    }
                    return false
                }
            }.value

            pairingState.busy = false

            if success {
                pairingState.message = "Successfully paired. Searching for your phone..."
                onPaired()
            } else {
                pairingState.message = "Pairing failed. Check the address and generate a fresh pairing code."
            }
        }
    }
}


private final class QRPairingState: ObservableObject {
    @Published var serviceName = ""
    @Published var message = "Waiting for your phone..."
    @Published var paired = false
    @Published var busy = false
    @Published var password = ""

    init() {
        regenerate()
    }

    func regenerate() {
        message = "Waiting for your phone..."
        paired = false
        busy = false
        serviceName = "studio-" +
            UUID().uuidString.replacingOccurrences(
                of: "-", with: ""
            ).prefix(12)

        let alphabet = Array(
            "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        )

        password = String(
            (0..<24).compactMap { _ in
                alphabet.randomElement()
            }
        )
    }

    var payload: String {
        "WIFI:T:ADB;S:\(serviceName);P:\(password);;"
    }
}

private struct QRPairingPanel: View {
    let adb: URL
    let onPaired: () -> Void
    @StateObject private var qrState = QRPairingState()

    private var qrImage: NSImage? {
        guard let filter = CIFilter(
            name: "CIQRCodeGenerator"
        ) else { return nil }

        filter.setValue(
            Data(qrState.payload.utf8),
            forKey: "inputMessage"
        )

        filter.setValue(
            "M",
            forKey: "inputCorrectionLevel"
        )

        guard let output = filter.outputImage else {
            return nil
        }

        let scaled = output.transformed(
            by: CGAffineTransform(
                scaleX: 8, y: 8
            )
        )

        guard let cgImage = CIContext().createCGImage(
            scaled,
            from: scaled.extent
        ) else { return nil }

        return NSImage(
            cgImage: cgImage,
            size: NSSize(
                width: cgImage.width,
                height: cgImage.height
            )
        )
    }

    var body: some View {
        GroupBox("QR code pairing") {
            VStack(spacing: 14) {
                Label(
                    "Pair with QR code",
                    systemImage: "qrcode"
                )
                .font(.headline)

                if !qrState.paired, let image = qrImage {
                    Image(nsImage: image)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 200, height: 200)
                        .padding(20)
                        .background(Color.white)
                        .clipShape(
                            RoundedRectangle(
                                cornerRadius: 12
                            )
                        )
                }

                Text("Scan with your Android phone")
                    .font(.headline)

                Text(
                    "Developer options → Wireless debugging → Pair device with QR code"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

                Button {
                    if !qrState.busy {
                        qrState.regenerate()
                    }
                } label: {
                    Label(
                        "Generate new QR code",
                        systemImage: "arrow.clockwise"
                    )
                }

                Text(qrState.message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(12)
        }
        .task(id: qrState.serviceName) {
            await discoverAndPair()
        }
    }

    @MainActor
    private func discoverAndPair() async {
        let service = qrState.serviceName
        let password = qrState.password
        let executable = adb
        let deadline = Date().addingTimeInterval(120)

        while !Task.isCancelled && Date() < deadline {
            let endpoint = await Task.detached {
                await Self.findEndpoint(
                    adb: executable,
                    service: service
                )
            }.value

            guard !Task.isCancelled,
                  qrState.serviceName == service else {
                return
            }

            if let endpoint = endpoint {
                qrState.busy = true
                qrState.message = "Phone detected. Pairing securely..."

                let success = await Task.detached {
                    await Self.runADB(
                        executable,
                        arguments: ["pair", endpoint],
                        input: password + "\n",
                        timeout: 20
                    )?.contains("Successfully paired") == true
                }.value

                guard qrState.serviceName == service else {
                    return
                }

                qrState.busy = false

                if success {
                    qrState.paired = true
                    qrState.password = ""
                    qrState.message = "Successfully paired."
                    onPaired()
                } else {
                    qrState.message =
                        "Pairing failed. Generate a new QR code."
                }

                return
            }

            try? await Task.sleep(
                nanoseconds: 1_000_000_000
            )
        }

        if !Task.isCancelled &&
            qrState.serviceName == service {
            qrState.password = ""
            qrState.message =
                "QR code expired. Generate a new QR code."
        }
    }

    private static func findEndpoint(
        adb: URL,
        service: String
    ) async -> String? {
        guard let result = await runADB(
            adb,
            arguments: ["mdns", "services"],
            input: nil,
            timeout: 5
        ) else {
            return nil
        }

        for line in result.split(whereSeparator: \.isNewline) {
            let fields = line.split(
                whereSeparator: \.isWhitespace
            )

            guard fields.count >= 3 else {
                continue
            }

            if fields[0] == service &&
                fields[1] == "_adb-tls-pairing._tcp" {
                return String(fields[2])
            }
        }

        return nil
    }

    private static func runADB(
        _ executable: URL,
        arguments: [String],
        input: String?,
        timeout: TimeInterval
    ) async -> String? {
        let process = Process()
        let output = Pipe()
        let stdin = Pipe()

        process.executableURL = executable
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = output
        process.standardInput = stdin

        do {
            try process.run()

            if let input = input {
                try stdin.fileHandleForWriting.write(
                    contentsOf: Data(input.utf8)
                )
            }

            try stdin.fileHandleForWriting.close()

            let deadline = Date().addingTimeInterval(timeout)

            while process.isRunning && Date() < deadline {
                try? await Task.sleep(
                    nanoseconds: 100_000_000
                )
            }

            if process.isRunning {
                process.terminate()
                return nil
            }

            let data = output.fileHandleForReading
                .readDataToEndOfFile()

            guard process.terminationStatus == 0 else {
                return nil
            }

            return String(decoding: data, as: UTF8.self)

        } catch {
            if process.isRunning {
                process.terminate()
            }
            return nil
        }
    }
}


private enum HotspotBackend {

    struct Failure: LocalizedError {
        let message: String

        var errorDescription: String? {
            message
        }
    }

    static func run(
        _ executable: URL,
        _ arguments: [String],
        timeout: TimeInterval = 8
    ) async throws -> String {

        let process = Process()
        let output = Pipe()

        process.executableURL = executable
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = output

        try process.run()

        defer {
            if process.isRunning {
                process.terminate()
            }
        }

        let deadline = Date().addingTimeInterval(timeout)

        while process.isRunning {
            if Date() >= deadline || Task.isCancelled {
                process.terminate()
                throw Failure(
                    message: "Connection operation timed out or was cancelled."
                )
            }

            try await Task.sleep(
                nanoseconds: 100_000_000
            )
        }

        let data = output.fileHandleForReading
            .readDataToEndOfFile()

        let result = String(
            decoding: data,
            as: UTF8.self
        ).trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard process.terminationStatus == 0 else {
            throw Failure(message: result)
        }

        return result
    }

    static func disable(adb: URL, usbSerial: String) async throws {
        _ = try await run(adb, ["-s", usbSerial, "usb"])

        // adbd restarts and the USB transport briefly disappears after adb usb.
        let clock = ContinuousClock()
        let deadline = clock.now + .seconds(12)

        while clock.now < deadline {
            try Task.checkCancellation()

            if let port = try? await run(
                adb,
                ["-s", usbSerial, "shell", "getprop", "service.adb.tcp.port"],
                timeout: 2
            ), port == "-1" || port == "0" {
                return
            }

            try await Task.sleep(for: .milliseconds(300))
        }

        throw Failure(
            message: "Could not verify that the phone closed its legacy ADB listener. Keep USB connected and try again."
        )
    }

    static func gateway() async throws -> String {

        let output = try await run(
            URL(fileURLWithPath: "/sbin/route"),
            ["-n", "get", "default"]
        )

        for line in output.split(whereSeparator: \.isNewline) {
            let fields = line.split(
                whereSeparator: \.isWhitespace
            )

            if fields.count == 2,
               fields[0] == "gateway:" {

                let address = String(fields[1])
                let octets = address.split(separator: ".")

                if octets.count == 4,
                   octets.allSatisfy({ UInt8($0) != nil }) {
                    return address
                }
            }
        }

        throw Failure(
            message: "No compatible IPv4 network gateway found."
        )
    }

    static func hotspotAddress(adb: URL, usbSerial: String) async throws -> String {
        let addresses = try await run(
            adb,
            ["-s", usbSerial, "shell",
             "ip", "-4", "addr", "show"]
        )

        let phoneAddresses = addresses
            .split(whereSeparator: \.isNewline)
            .compactMap { line -> String? in

                let fields = line.split(
                    whereSeparator: \.isWhitespace
                )

                guard fields.count >= 2,
                      fields[0] == "inet" else {
                    return nil
                }

                return fields[1]
                    .split(separator: "/")
                    .first.map(String.init)
            }

        let address = try await gateway()

        guard phoneAddresses.contains(address) else {
            throw Failure(
                message: "Connect your Mac to the USB phone's hotspot first."
            )
        }

        return address
    }

    static func enable(
        adb: URL,
        usbSerial: String
    ) async throws -> String {

        let identity = try await run(
            adb,
            ["-s", usbSerial, "shell",
             "getprop", "ro.serialno"]
        )

        guard !identity.isEmpty,
              identity.lowercased() != "unknown" else {
            throw Failure(
                message: "Unable to identify the USB phone."
            )
        }

        let address = try await hotspotAddress(adb: adb, usbSerial: usbSerial)
        let endpoint = address + ":5555"

        do {
            _ = try await run(
                adb,
                ["-s", usbSerial, "tcpip", "5555"]
            )

        try await Task.sleep(
            nanoseconds: 3_000_000_000
        )

        let currentGateway = try await gateway()

        guard currentGateway == address else {
            throw Failure(
                message: "Network changed during setup. Reconnect USB and retry."
            )
        }

            _ = try await run(
                adb,
                ["connect", endpoint],
                timeout: 12
            )

            let wirelessIdentity = try await run(
                adb,
                ["-s", endpoint, "shell",
                 "getprop", "ro.serialno"]
            )

            guard wirelessIdentity == identity else {
                throw Failure(
                    message: "Wireless device identity does not match the USB phone."
                )
            }

            return endpoint

        } catch {
            _ = try? await run(
                adb,
                ["disconnect", endpoint]
            )

            let originalError = error

            let recovered = await Task.detached {
                do {
                    _ = try await run(
                        adb,
                        ["-s", usbSerial, "usb"],
                        timeout: 8
                    )
                    return true
                } catch {
                    return false
                }
            }.value

            if recovered {
                throw Failure(
                    message: originalError.localizedDescription +
                    " USB-only mode requested for recovery."
                )
            }

            throw Failure(
                message: originalError.localizedDescription +
                " Automatic recovery failed. Reconnect USB and disable hotspot mirroring, or restart your phone."
            )
        }
    }
}
