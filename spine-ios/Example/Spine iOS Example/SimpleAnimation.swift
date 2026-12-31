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
                                    Button(action: {
                                    layers[index].isVisible.toggle()
                                        if !layers[index].isVisible && activeLayerID == layer.id {
                                            activeLayerID = layers.first(where: { $0.isVisible })?.id
                                        }
                                    }) {
                                        Image(systemName: layer.isVisible ? "eye.fill" : "eye.slash")
                                            .font(.caption2.bold())
                                            .foregroundColor(layer.isVisible ? .white : .white.opacity(0.45))
                                    }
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
                                .background(
                                        !layer.isVisible
                                            ? Color.gray.opacity(0.45)
                                            : (activeLayerID == layer.id ? Color.accentColor : Color.gray)
                                )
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
                            ForEach(Array(layers.enumerated()), id: \.element.id) { index, layer in
                                let isActive = (activeLayerID == layer.id) && layer.isVisible
                                SpineLayerWebView(
                                    layer: layer,
                                    showControls: isActive,
                                    scale: scale,
                                    offset: offset
                                )
                                .opacity(layer.isVisible ? 1 : 0)
                                .mask(
                                    VStack(spacing: 0) {
                                        Color.black
                                        // 非選中圖層一律將底部挖空 45pt，避免任何模式下遮擋下層工具列（不影響 View 尺寸）
                                        if !isActive {
                                            Color.clear.frame(height: 38)
                                        }
                                    }
                                )

                                .zIndex(Double(index)) // 只跟隨 ← / → 的陣列順序，點膠囊不會跳到最上層
                                .allowsHitTesting(!isZoomMode && isActive)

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
            allowedContentTypes: [.item],
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                guard !urls.isEmpty else { return }
                addSpineLayer(from: urls)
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

private func addSpineLayer(from urls: [URL]) {
        // 針對每個選取的檔案開啟安全存取權限
        let accessedURLs = urls.filter { $0.startAccessingSecurityScopedResource() }
        defer {
            for url in accessedURLs {
                url.stopAccessingSecurityScopedResource()
            }
        }

        // 建立「檔名 -> URL」快速查詢表
        var urlByName: [String: URL] = [:]
        for fileURL in urls {
            urlByName[fileURL.lastPathComponent] = fileURL
        }

        // 找出所有 .atlas 檔案並依檔名排序（確保圖層順序固定）
        let atlasURLs = urls
            .filter { $0.pathExtension.lowercased() == "atlas" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }

        guard !atlasURLs.isEmpty else {
            statusText = "選取的檔案中找不到任何 .atlas 檔案\n請確認資料夾裡的檔案已全選"
            return
        }

        // 快取已經轉成 Base64 的檔案，避免多個角色共用同張貼圖時重複讀取
        var base64Cache: [URL: String] = [:]
        func dataURI(for fileURL: URL) throws -> String {
            if let cached = base64Cache[fileURL] { return cached }
            let data = try Data(contentsOf: fileURL)
            let ext = fileURL.pathExtension.lowercased()
            let mime: String
            switch ext {
            case "png": mime = "image/png"
            case "jpg", "jpeg": mime = "image/jpeg"
            case "webp": mime = "image/webp"
            case "json": mime = "application/json"
            case "atlas": mime = "text/plain"
            default: mime = "application/octet-stream"
            }
            let uri = "data:\(mime);base64,\(data.base64EncodedString())"
            base64Cache[fileURL] = uri
            return uri
        }

        var addedCount = 0
        var skippedNames: [String] = []

        do {
            for atlasURL in atlasURLs {
                let baseName = atlasURL.deletingPathExtension().lastPathComponent

                // 1. 尋找同名的 .skel 或 .json
                let skelURL = urls.first { url in
                    let ext = url.pathExtension.lowercased()
                    return (ext == "skel" || ext == "json") &&
                           url.deletingPathExtension().lastPathComponent == baseName
                }

                guard let validSkelURL = skelURL else {
                    skippedNames.append(baseName)
                    continue
                }

                // 2. 讀取 .atlas 內容，精準抓取裡面參照到的圖片檔名
                let atlasText = (try? String(contentsOf: atlasURL, encoding: .utf8)) ?? ""
                let imageExts: Set<String> = ["png", "jpg", "jpeg", "webp"]
                var rawDataURIs: [String: String] = [:]

                rawDataURIs[atlasURL.lastPathComponent] = try dataURI(for: atlasURL)
                rawDataURIs[validSkelURL.lastPathComponent] = try dataURI(for: validSkelURL)

                var matchedImageCount = 0
                for line in atlasText.components(separatedBy: .newlines) {
                    let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { continue }
                    let ext = (trimmed as NSString).pathExtension.lowercased()
                    if imageExts.contains(ext), let imgURL = urlByName[trimmed] {
                        rawDataURIs[trimmed] = try dataURI(for: imgURL)
                        matchedImageCount += 1
                    }
                }

                // 若 .atlas 內找不到對應檔名（防呆），退回用主檔名前綴配對圖片
                if matchedImageCount == 0 {
                    for fileURL in urls {
                        let ext = fileURL.pathExtension.lowercased()
                        let name = fileURL.deletingPathExtension().lastPathComponent
                        if imageExts.contains(ext) && name.hasPrefix(baseName) {
                            rawDataURIs[fileURL.lastPathComponent] = try dataURI(for: fileURL)
                        }
                    }
                }

                let newLayer = SpineLayer(
                    id: UUID(),
                    displayName: baseName,
                    version: selectedVersion,
                    atlasName: atlasURL.lastPathComponent,
                    skelName: validSkelURL.lastPathComponent,
                    isBinary: validSkelURL.pathExtension.lowercased() == "skel",
                    rawDataURIs: rawDataURIs
                )
                layers.append(newLayer)
                activeLayerID = newLayer.id
                addedCount += 1
            }

            if addedCount == 0 {
                statusText = "找到 \(atlasURLs.count) 個 .atlas，但找不到同名的 .skel 或 .json"
            } else if !skippedNames.isEmpty {
                statusText = "已匯入 \(addedCount) 個圖層；略過找不到同名骨架的檔案：\(skippedNames.joined(separator: ", "))"
            }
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
    var isVisible: Bool = true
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
            let visibilityVal = showControls ? "'visible'" : "'hidden'"
            let opacityVal = showControls ? "'1'" : "'0'"
            let pointerVal = showControls ? "'auto'" : "'none'"
            let zVal = showControls ? "'9999'" : "'-1'"
            let js = """
            document.querySelectorAll('.spine-player-controls').forEach(el => {
                el.style.setProperty('display', \(displayVal), 'important');
                el.style.setProperty('visibility', \(visibilityVal), 'important');
                el.style.setProperty('opacity', \(opacityVal), 'important');
                el.style.setProperty('pointer-events', \(pointerVal), 'important');
                el.style.setProperty('z-index', \(zVal), 'important');
            });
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

        let initialDisplay = showControls ? "flex" : "none"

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
                    background: transparent !important;
                    background-image: none !important;
                    display: \(initialDisplay);
                    visibility: \(showControls ? "visible" : "hidden");
                    opacity: \(showControls ? "1" : "0");
                }
                .spine-player-buttons {
                    background: #000000 !important;
                }
                .spine-player-timeline,
                .spine-player-slider {
                    background: transparent !important;
                    background-image: none !important;
                }
                .spine-player-slider-value {
                    background: #2196F3 !important;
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
                        showControls: true,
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
