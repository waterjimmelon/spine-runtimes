import SwiftUI
import UniformTypeIdentifiers
import WebKit

struct SimpleAnimation: View {
    @State private var showPicker = false
    @State private var selectedVersion = "4.1"
    @State private var statusText = "請選擇版本，並點擊「+ 新增圖層」\n可重複加入多個 Spine 資料夾進行疊圖"
    @State private var layers: [SpineLayer] = []
    @State private var activeLayerID: UUID?

    // 縮放與拖曳狀態
    @State private var isZoomMode = false
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    private let versions = ["3.8", "4.0", "4.1", "4.2", "4.3"]

    var body: some View {
        VStack(spacing: 0) {
            // 上方控制列固定在最上層
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Picker("版本", selection: $selectedVersion) {
                        ForEach(versions, id: \.self) { v in
                            Text("v\(v)").tag(v)
                        }
                    }
                    .pickerStyle(.menu)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(8)

                    Spacer()

                    Button(action: {
                        showPicker = true
                    }) {
                        Text("+ 新增圖層")
                            .font(.subheadline.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.accentColor)
                            .foregroundColor(.white)
                            .cornerRadius(8)
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)
                .padding(.bottom, 4)

                // 縮放與手勢切換列
                HStack(spacing: 8) {
                    Button(action: {
                        isZoomMode.toggle()
                    }) {
                        Text(isZoomMode ? "🔓 縮放拖曳中" : "👆 點擊按鈕中")
                            .font(.caption.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(isZoomMode ? Color.orange : Color(.secondarySystemBackground))
                            .foregroundColor(isZoomMode ? .white : .primary)
                            .cornerRadius(8)
                    }

                    Button(action: {
                        scale = max(scale - 0.5, 0.3)
                        lastScale = scale
                    }) {
                        Text("−")
                            .font(.subheadline.bold())
                            .frame(width: 30, height: 28)
                            .background(Color(.secondarySystemBackground))
                            .foregroundColor(.primary)
                            .cornerRadius(6)
                    }

                    Text("\(Int(scale * 100))%")
                        .font(.caption.monospacedDigit())
                        .frame(minWidth: 40)

                    Button(action: {
                        scale = min(scale + 0.5, 6.0)
                        lastScale = scale
                    }) {
                        Text("+")
                            .font(.subheadline.bold())
                            .frame(width: 30, height: 28)
                            .background(Color(.secondarySystemBackground))
                            .foregroundColor(.primary)
                            .cornerRadius(6)
                    }

                    Spacer()

                    Button(action: {
                        scale = 1.0
                        lastScale = 1.0
                        offset = .zero
                        lastOffset = .zero
                    }) {
                        Text("重置")
                            .font(.caption.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(Color(.secondarySystemBackground))
                            .foregroundColor(.primary)
                            .cornerRadius(6)
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 8)

                // 已加入的圖層列表（含上下順序調整）
                if !layers.isEmpty {
                    Divider()
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(layers.enumerated()), id: \.element.id) { index, layer in
                                HStack(spacing: 6) {
                                    // 往左移（移到下層）
                                    if index > 0 {
                                        Button(action: {
                                            moveLayer(from: index, to: index - 1)
                                        }) {
                                            Image(systemName: "arrow.left")
                                                .font(.caption2.bold())
                                                .foregroundColor(.white.opacity(0.9))
                                        }
                                    }

                                    Text("\(layer.displayName) (v\(layer.version))")
                                        .font(.caption.bold())
                                        .lineLimit(1)

                                    // 往右移（移到上層）
                                    if index < layers.count - 1 {
                                        Button(action: {
                                            moveLayer(from: index, to: index + 1)
                                        }) {
                                            Image(systemName: "arrow.right")
                                                .font(.caption2.bold())
                                                .foregroundColor(.white.opacity(0.9))
                                        }
                                    }

                                    // 刪除圖層
                                    Button(action: {
                                        layers.removeAll { $0.id == layer.id }
                                        if activeLayerID == layer.id {
                                            activeLayerID = layers.last?.id
                                        }
                                    }) {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.caption)
                                            .foregroundColor(.white.opacity(0.85))
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(activeLayerID == layer.id ? Color.accentColor : Color.gray)
                                .foregroundColor(.white)
                                .cornerRadius(14)
                                .onTapGesture {
                                    activeLayerID = layer.id
                                }
                            }

                            Button("清空") {
                                layers.removeAll()
                                activeLayerID = nil
                            }
                            .font(.caption.bold())
                            .foregroundColor(.red)
                            .padding(.horizontal, 6)
                        }
                        .padding(.horizontal)
                        .padding(.vertical, 6)
                    }
                }

                Divider()
            }
            .background(Color(.systemBackground))
            .zIndex(1)

            // 多圖層疊加畫布（只有動畫本體會縮放，控制列固定在底部）
            GeometryReader { _ in
                ZStack {
                    Color(red: 0.12, green: 0.12, blue: 0.12)
                        .ignoresSafeArea()

                    if layers.isEmpty {
                        Text(statusText)
                            .multilineTextAlignment(.center)
                            .foregroundColor(.white.opacity(0.7))
                            .padding()
                    } else {
                        ZStack {
                            ForEach(layers) { layer in
                                SpineLayerWebView(
                                    layer: layer,
                                    showControls: activeLayerID == layer.id,
                                    scale: scale,
                                    offset: offset
                                )
                                .allowsHitTesting(!isZoomMode && activeLayerID == layer.id)
                            }
                        }

                        // 縮放模式下鋪上一層透明手勢感應區
                        if isZoomMode {
                            Color.clear
                                .contentShape(Rectangle())
                                .gesture(
                                    SimultaneousGesture(
                                        MagnificationGesture()
                                            .onChanged { value in
                                                let nextScale = lastScale * value
                                                scale = min(max(nextScale, 0.3), 6.0)
                                            }
                                            .onEnded { _ in
                                                lastScale = scale
                                            },
                                        DragGesture()
                                            .onChanged { value in
                                                offset = CGSize(
                                                    width: lastOffset.width + value.translation.width,
                                                    height: lastOffset.height + value.translation.height
                                                )
                                            }
                                            .onEnded { _ in
                                                lastOffset = offset
                                            }
                                    )
                                )
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                .contentShape(Rectangle())
            }
            .zIndex(0)
        }
        .navigationTitle("Spine 全版本疊圖")
        .inlineNavigationTitle()
        .fileImporter(
            isPresented: $showPicker,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let folderURL = urls.first else { return }
                addSpineLayer(from: folderURL)
            case .failure(let error):
                statusText = "讀取失敗：\(error.localizedDescription)"
            }
        }
    }

    private func moveLayer(from sourceIndex: Int, to destinationIndex: Int) {
        guard layers.indices.contains(sourceIndex),
              layers.indices.contains(destinationIndex) else { return }
        layers.swapAt(sourceIndex, destinationIndex)
    }

    private func addSpineLayer(from url: URL) {
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }

        do {
            let layerID = UUID()
            let tempDir = FileManager.default.temporaryDirectory
                .appendingPathComponent("SpineWebLayer_\(layerID.uuidString)", isDirectory: true)
            try? FileManager.default.removeItem(at: tempDir)
            try FileManager.default.copyItem(at: url, to: tempDir)

            let files = try FileManager.default.contentsOfDirectory(
                at: tempDir,
                includingPropertiesForKeys: nil
            )

            guard let atlasURL = files.first(where: { $0.pathExtension.lowercased() == "atlas" }),
                  let skelURL = files.first(where: { ["json", "skel"].contains($0.pathExtension.lowercased()) }) else {
                statusText = "資料夾內找不到 .atlas 或 .json/.skel 檔案"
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

            let newLayer = SpineLayer(
                id: layerID,
                displayName: url.lastPathComponent,
                version: selectedVersion,
                atlasName: atlasURL.lastPathComponent,
                skelName: skelURL.lastPathComponent,
                isBinary: isBinary,
                rawDataURIs: rawDataURIs
            )
            layers.append(newLayer)
            activeLayerID = layerID
        } catch {
            statusText = "載入失敗：\(error.localizedDescription)"
        }
    }
}

struct SpineLayer: Identifiable {
    let id: UUID
    let displayName: String
    let version: String
    let atlasName: String
    let skelName: String
    let isBinary: Bool
    let rawDataURIs: [String: String]
}

struct SpineLayerWebView: UIViewRepresentable {
    let layer: SpineLayer
    let showControls: Bool
    let scale: CGFloat
    let offset: CGSize

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        let controlsFlag = showControls ? "true" : "false"
        if context.coordinator.lastLoadedID == layer.id {
            // 只更新控制列顯示與畫布的縮放/位移，不影響底部控制列位置與大小
            let displayVal = showControls ? "'flex'" : "'none'"
            let js = """
            document.querySelectorAll('.spine-player-controls').forEach(el => el.style.display = \(displayVal));
            document.querySelectorAll('.spine-player-canvas').forEach(el => {
                el.style.transformOrigin = 'center center';
                el.style.transform = 'translate(\(offset.width)px, \(offset.height)px) scale(\(scale))';
            });
            """
            webView.evaluateJavaScript(js, completionHandler: nil)
            return
        }
        context.coordinator.lastLoadedID = layer.id

        let jsonData = (try? JSONSerialization.data(withJSONObject: layer.rawDataURIs)) ?? Data()
        let rawURIsJSON = String(data: jsonData, encoding: .utf8) ?? "{}"
        let skelKey = layer.isBinary ? "binaryUrl" : "jsonUrl"

        let html = """
        <!DOCTYPE html>
        <html>
        <head>
            <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
            <style>
                html, body, #player-container {
                    margin: 0; padding: 0; width: 100%; height: 100%;
                    overflow: hidden; background: transparent !important;
                }
                .spine-player-canvas {
                    position: relative !important;
                    z-index: 1 !important;
                    background: transparent !important;
                    pointer-events: none !important;
                    transform-origin: center center;
                    transform: translate(\(offset.width)px, \(offset.height)px) scale(\(scale));
                }
                .spine-player-controls {
                    position: absolute !important;
                    bottom: 0 !important;
                    left: 0 !important;
                    right: 0 !important;
                    z-index: 9999 !important;
                    pointer-events: auto !important;
                    background: rgba(0, 0, 0, 0.75) !important;
                }
            </style>
            <link rel="stylesheet" href="https://unpkg.com/@esotericsoftware/spine-player@\(layer.version)/dist/spine-player.css">
            <script src="https://unpkg.com/@esotericsoftware/spine-player@\(layer.version)/dist/iife/spine-player.js"></script>
        </head>
        <body>
            <div id="player-container"></div>
            <script>
                try {
                    const rawURIs = \(rawURIsJSON);
                    new spine.SpinePlayer("player-container", {
                        \(skelKey): "\(layer.skelName)",
                        atlasUrl: "\(layer.atlasName)",
                        rawDataURIs: rawURIs,
                        showControls: \(controlsFlag),
                        alpha: true,
                        backgroundColor: "#00000000",
                        premultipliedAlpha: true,
                        error: function(player, msg) {
                            document.body.innerHTML = "<div style='color:#ff6b6b;padding:20px;font-family:sans-serif;'>載入錯誤 (v\(layer.version))：<br>" + msg + "</div>";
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

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    class Coordinator {
        var lastLoadedID: UUID?
    }
}

#Preview {
    SimpleAnimation()
}
