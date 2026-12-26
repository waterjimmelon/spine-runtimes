import SwiftUI
import UniformTypeIdentifiers
import WebKit

struct SimpleAnimation: View {
    @State private var showPicker = false
    @State private var selectedVersion = "4.1"
    @State private var statusText = "請選擇版本，並點擊「開啟資料夾」\n選取包含 .atlas、.png 及 .json/.skel 的資料夾"
    @State private var payload: SpineWebPayload?
    @State private var loadID = UUID()

    private let versions = ["3.8", "4.0", "4.1", "4.2", "4.3"]

    var body: some View {
        VStack(spacing: 0) {
            // 頂部控制列：版本切換 + 開啟資料夾
            HStack(spacing: 10) {
                Picker("版本", selection: $selectedVersion) {
                    ForEach(versions, id: \.self) { v in
                        Text("v\(v)").tag(v)
                    }
                }
                .pickerStyle(.menu)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(.secondarySystemBackground))
                .cornerRadius(8)

                Spacer()

                Button(action: {
                    showPicker = true
                }) {
                    Text("開啟資料夾")
                        .font(.subheadline.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.accentColor)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)

            Divider()

            // WebView 播放區
            ZStack {
                Color(.systemBackground).ignoresSafeArea()
                if let currentPayload = payload {
                    SpineWebView(payload: currentPayload, version: selectedVersion)
                        .id("\(loadID)-\(selectedVersion)")
                } else {
                    Text(statusText)
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)
                        .padding()
                }
            }
        }
        .navigationTitle("Spine 全版本預覽")
        .inlineNavigationTitle()
        .fileImporter(
            isPresented: $showPicker,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let folderURL = urls.first else { return }
                loadSpineFolder(url: folderURL)
            case .failure(let error):
                statusText = "讀取失敗：\(error.localizedDescription)"
            }
        }
    }

    private func loadSpineFolder(url: URL) {
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }

        do {
            let tempDir = FileManager.default.temporaryDirectory
                .appendingPathComponent("SpineWebPreview", isDirectory: true)
            try? FileManager.default.removeItem(at: tempDir)
            try FileManager.default.copyItem(at: url, to: tempDir)

            let files = try FileManager.default.contentsOfDirectory(
                at: tempDir,
                includingPropertiesForKeys: nil
            )

            guard let atlasURL = files.first(where: { $0.pathExtension.lowercased() == "atlas" }),
                  let skelURL = files.first(where: { ["json", "skel"].contains($0.pathExtension.lowercased()) }) else {
                statusText = "資料夾內找不到 .atlas 或 .json/.skel 檔案"
                payload = nil
                return
            }

            let isBinary = skelURL.pathExtension.lowercased() == "skel"
            var rawDataURIs: [String: String] = [:]

            for fileURL in files {
                let name = fileURL.lastPathComponent
                let ext = fileURL.pathExtension.lowercased()
                guard ["atlas", "json", "skel", "png", "jpg", "jpeg", "webp"].contains(ext) else { continue }
                let data = try Data(contentsOf: fileURL)
                let mime: String
                switch ext {
                case "png": mime = "image/png"
                case "jpg", "jpeg": mime = "image/jpeg"
                case "webp": mime = "image/webp"
                case "json": mime = "application/json"
                case "atlas": mime = "text/plain"
                default: mime = "application/octet-stream"
                }
                rawDataURIs[name] = "data:\(mime);base64,\(data.base64EncodedString())"
            }

            self.payload = SpineWebPayload(
                atlasName: atlasURL.lastPathComponent,
                skelName: skelURL.lastPathComponent,
                isBinary: isBinary,
                rawDataURIs: rawDataURIs
            )
            self.loadID = UUID()
        } catch {
            statusText = "載入失敗：\(error.localizedDescription)"
            payload = nil
        }
    }
}

struct SpineWebPayload {
    let atlasName: String
    let skelName: String
    let isBinary: Bool
    let rawDataURIs: [String: String]
}

struct SpineWebView: UIViewRepresentable {
    let payload: SpineWebPayload
    let version: String

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        let jsonData = (try? JSONSerialization.data(withJSONObject: payload.rawDataURIs)) ?? Data()
        let rawURIsJSON = String(data: jsonData, encoding: .utf8) ?? "{}"
        let skelKey = payload.isBinary ? "binaryUrl" : "jsonUrl"

        let html = """
        <!DOCTYPE html>
        <html>
        <head>
            <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
            <style>
                html, body, #player-container {
                    margin: 0; padding: 0; width: 100%; height: 100%;
                    overflow: hidden; background: #1e1e1e;
                }
            </style>
            <link rel="stylesheet" href="https://unpkg.com/@esotericsoftware/spine-player@\(version)/dist/spine-player.css">
            <script src="https://unpkg.com/@esotericsoftware/spine-player@\(version)/dist/iife/spine-player.js"></script>
        </head>
        <body>
            <div id="player-container"></div>
            <script>
                try {
                    const rawURIs = \(rawURIsJSON);
                    new spine.SpinePlayer("player-container", {
                        \(skelKey): "\(payload.skelName)",
                        atlasUrl: "\(payload.atlasName)",
                        rawDataURIs: rawURIs,
                        showControls: true,
                        alpha: true,
                        backgroundColor: "#1e1e1e",
                        premultipliedAlpha: true,
                        error: function(player, msg) {
                            document.body.innerHTML = "<div style='color:#ff6b6b;padding:20px;font-family:sans-serif;'>載入錯誤 (v\(version))：<br>" + msg + "</div>";
                        }
                    });
                } catch (e) {
                    document.body.innerHTML = "<div style='color:#ff6b6b;padding:20px;font-family:sans-serif;'>啟動失敗：<br>" + e.message + "</div>";
                }
            </script>
        </body>
        </html>
        """

        webView.loadHTMLString(html, baseURL: URL(string: "https://localhost/"))
    }
}

#Preview {
    SimpleAnimation()
}
