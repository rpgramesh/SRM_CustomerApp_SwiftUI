import SwiftUI
import AVFoundation
import UIKit

/// Real table QR scanner (AVFoundation). Parses the Flutter format
/// DELHINIGHTS_TABLE:<number>, URL query table/branch, JSON, or a plain
/// table number. Simulator / no camera / denied permission falls back
/// to manual table entry.
struct QRScannerView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) var dismiss
    @State private var status = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var manualTable = ""
    @State private var errorText = ""
    @State private var handled = false

    private var hasCamera: Bool {
        AVCaptureDevice.default(for: .video) != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 16) {
                    if status == .authorized && hasCamera {
                        CameraPreview { code in handle(code) }
                            .frame(height: 360)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .stroke(DN.gold, lineWidth: 3)
                                    .padding(34)
                            }
                        Text("Point the camera at the QR code on your table.")
                            .font(.subheadline).foregroundStyle(DN.muted)
                            .multilineTextAlignment(.center)
                    } else {
                        Image(systemName: "qrcode.viewfinder")
                            .font(.system(size: 72)).foregroundStyle(DN.green)
                            .padding(.top, 24)
                        Text("Scan table QR").font(.title3.bold())
                        Text(fallbackText)
                            .font(.subheadline).foregroundStyle(DN.muted)
                            .multilineTextAlignment(.center)
                        if status == .notDetermined && hasCamera {
                            GoldButton(title: "Allow camera", system: "camera.fill") {
                                Task {
                                    let granted = await AVCaptureDevice.requestAccess(for: .video)
                                    status = granted ? .authorized : .denied
                                }
                            }
                        }
                        if status == .denied || status == .restricted {
                            Button("Open Settings") {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            }
                            .font(.subheadline.bold()).foregroundStyle(DN.green)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("No camera? Enter table number")
                            .font(.headline).foregroundStyle(DN.green)
                        HStack(spacing: 10) {
                            TextField("Table number, e.g. 5", text: $manualTable)
                                .keyboardType(.numberPad)
                                .padding(13)
                                .background(.white, in: RoundedRectangle(cornerRadius: 13))
                                .overlay(RoundedRectangle(cornerRadius: 13).stroke(DN.border))
                            Button("Use table") { handle(manualTable) }
                                .font(.subheadline.bold()).foregroundStyle(.white)
                                .padding(.horizontal, 16).padding(.vertical, 13)
                                .background(DN.green, in: RoundedRectangle(cornerRadius: 13))
                        }
                        Text("Simulator has no camera, so manual entry is the test path there. On iPhone the camera opens here.")
                            .font(.caption).foregroundStyle(DN.muted)
                    }
                    .padding(15).dnCard()

                    if !errorText.isEmpty {
                        Text(errorText).font(.caption.bold()).foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }
                    if let table = store.selectedTable {
                        Label("Current table: \(table) at \(store.branch.name)", systemImage: "checkmark.circle.fill")
                            .font(.subheadline.bold()).foregroundStyle(DN.green)
                    }
                }
                .padding(16).padding(.bottom, 24)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.visible)
            .scrollBounceBehavior(.always)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DN.cream)
            .navigationTitle("Table QR")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                if status == .notDetermined && hasCamera {
                    let granted = await AVCaptureDevice.requestAccess(for: .video)
                    status = granted ? .authorized : .denied
                }
            }
        }
    }

    private var fallbackText: String {
        if !hasCamera {
            return "No camera on this device or simulator. Enter the table number below."
        }
        if status == .denied || status == .restricted {
            return "Camera permission is off. Allow camera in Settings, or enter the table number below."
        }
        return "Allow camera to scan the QR code on your table, or enter the table number below."
    }

    private func handle(_ raw: String) {
        guard !handled else { return }
        guard let parsed = TableQR.parse(raw) else {
            errorText = "That QR code is not a Delhi Nights table code. Try again or enter the table number."
            return
        }
        handled = true
        store.applyTableQR(table: parsed.table, branchId: parsed.branchId)
        dismiss()
    }
}

enum TableQR {
    struct Parsed { let table: Int; let branchId: String? }

    static func parse(_ raw: String) -> Parsed? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        // Flutter format: DELHINIGHTS_TABLE:<number>
        if text.uppercased().hasPrefix("DELHINIGHTS_TABLE:") {
            let rest = String(text.dropFirst("DELHINIGHTS_TABLE:".count))
            if let table = firstInt(rest) { return Parsed(table: table, branchId: branchId(in: rest)) }
            return nil
        }
        // URL: ...?table=5&branch=cobblebank  (also tableNumber=)
        if let comps = URLComponents(string: text), comps.scheme != nil {
            let items = comps.queryItems ?? []
            let tableValue = items.first(where: { ["table", "tablenumber", "table_number"].contains($0.name.lowercased()) })?.value
            let branchValue = items.first(where: { ["branch", "branchid", "branch_id"].contains($0.name.lowercased()) })?.value
            if let tableValue, let table = firstInt(tableValue) {
                return Parsed(table: table, branchId: branchValue)
            }
            if let table = firstInt(comps.path) {
                return Parsed(table: table, branchId: branchValue)
            }
            return nil
        }
        // JSON: {"table":5,"branchId":"cobblebank"}
        if text.hasPrefix("{"), let data = text.data(using: .utf8),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let rawTable = obj["table"] ?? obj["tableNumber"] ?? obj["table_number"]
            let table: Int?
            if let n = rawTable as? NSNumber { table = n.intValue }
            else if let s = rawTable as? String { table = firstInt(s) }
            else { table = nil }
            if let table, table > 0 {
                let branch = (obj["branchId"] ?? obj["branch"] ?? obj["branch_id"]) as? String
                return Parsed(table: table, branchId: branch)
            }
            return nil
        }
        // Plain table number (manual entry)
        if let table = Int(text), table > 0, table <= 200 {
            return Parsed(table: table, branchId: nil)
        }
        // TABLE 5 / Table: 5 style
        if text.lowercased().contains("table"), let table = firstInt(text) {
            return Parsed(table: table, branchId: branchId(in: text))
        }
        return nil
    }

    private static func firstInt(_ text: String) -> Int? {
        var digits = ""
        for ch in text {
            if ch.isNumber { digits.append(ch) }
            else if !digits.isEmpty { break }
        }
        guard let value = Int(digits), value > 0, value <= 200 else { return nil }
        return value
    }

    private static func branchId(in text: String) -> String? {
        let lower = text.lowercased()
        if lower.contains("cobblebank") { return "cobblebank" }
        if lower.contains("truganina") { return "truganina" }
        if lower.contains("hoppers") { return "hoppers_crossing" }
        return nil
    }
}

private struct CameraPreview: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    func makeUIViewController(context: Context) -> ScannerViewController {
        let vc = ScannerViewController()
        vc.onCode = onCode
        return vc
    }
    func updateUIViewController(_ vc: ScannerViewController, context: Context) {
        vc.onCode = onCode
    }
    static func dismantleUIViewController(_ vc: ScannerViewController, coordinator: ()) {
        vc.stop()
    }
}

private final class ScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?
    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var didScan = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { return }
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.qr]
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        view.layer.addSublayer(layer)
        previewLayer = layer
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if !session.isRunning {
            DispatchQueue.global(qos: .userInitiated).async { [session] in
                session.startRunning()
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stop()
    }

    func stop() {
        if session.isRunning {
            DispatchQueue.global(qos: .userInitiated).async { [session] in
                session.stopRunning()
            }
        }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput,
                        didOutput metadataObjects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard !didScan,
              let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              object.type == .qr,
              let value = object.stringValue else { return }
        didScan = true
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        stop()
        onCode?(value)
    }
}
