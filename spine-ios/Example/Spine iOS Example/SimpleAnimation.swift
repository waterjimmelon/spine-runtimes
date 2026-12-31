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
    private let speeds: [Float] = [0.25, 0.5, 1.0, 1.5, 2.0]

    // 取得目前選中圖層的 Binding，方便原生控制列即時操作
    private var activeLayerBinding: Binding<SpineLayer>? {
        guard let activeID = activeLayerID,
              let index = layers.firstIndex(where: { $0.id == activeID }) else { return nil }
        return $layers[index]
    }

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
                        lastScale = scale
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
            .zIndex(2)

            // 多圖層疊加畫布（100% 滿版渲染，無須任何 mask 挖空）
            GeometryReader { _ in
                ZStack(alignment: .bottom) {
                    Color(red: 0.12, green: 0.12, blue: 0.12)
                        .ignoresSafeArea()

                    if layers.isEmpty {
                        Text(statusText)
                            .multilineTextAlignment(.center)
                            .foregroundColor(.white.opacity(0.7))
                            .padding()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ZStack {
                            ForEach(Array(layers.enumerated()), id: \.element.id) { index, layer in
                                SpineLayerWebView(
                                    layer: $layers[index],
                                    scale: scale,
                                    offset: offset
                                )
                                .opacity(layer.isVisible ? 1 : 0)
                                .zIndex(Double(index)) // 只跟隨 ← / → 的陣列順序
                                .allowsHitTesting(false) // 所有觸控交由 SwiftUI 統一處理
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
                                .zIndex(100)
                        }

                        // SwiftUI 原生底部工具列（永遠浮在所有圖層最上層）
                        if let activeBinding = activeLayerBinding, activeBinding.wrappedValue.isVisible {
                            NativeSpineToolbar(layer: activeBinding, speeds: speeds)
                                .zIndex(200)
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
        let accessedURLs = urls.filter { $0.startAccessingSecurityScopedResource() }
        defer {
            for url in accessedURLs {
                url.stopAccessingSecurityScopedResource()
            }
        }

        var urlByName: [String: URL] = [:]
        for fileURL in urls {
            urlByName[fileURL.lastPathComponent] = fileURL
        }

        let atlasURLs = urls
            .filter { $0.pathExtension.lowercased() == "atlas" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }

        guard !atlasURLs.isEmpty else {
            statusText = "選取的檔案中找不到任何 .atlas 檔案\n請確認資料夾裡的檔案已全選"
            return
        }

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

                let skelURL = urls.first { url in
                    let ext = url.pathExtension.lowercased()
                    return (ext == "skel" || ext == "json") &&
                           url.deletingPathExtension().lastPathComponent == baseName
                }

                guard let validSkelURL = skelURL else {
                    skippedNames.append(baseName)
                    continue
                }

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

// MARK: - SwiftUI 原生底部工具列（全黑底 + 藍色進度條，直接貼齊圖層底部）
struct NativeSpineToolbar: View {
    @Binding var layer: SpineLayer
    let speeds: [Float]

    var body: some View {
        VStack(spacing: 0) {
            // 藍色進度條（上方無黑色留白，直接貼齊圖案）
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    // 透明觸控軌道（無灰色長條）
                    Rectangle()
                        .fill(Color.clear)
                        .frame(height: 14)
                        .contentShape(Rectangle())

                    // 藍色進度線
                    Rectangle()
                        .fill(Color(red: 0.13, green: 0.59, blue: 0.95))
                        .frame(width: geo.size.width * CGFloat(min(max(layer.progress, 0), 1)), height: 3)
                        .offset(y: 5)
                }
                .frame(height: 14, alignment: .bottom)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let ratio = Float(min(max(value.location.x / max(geo.size.width, 1), 0), 1))
                            layer.seekProgress = ratio
                            layer.progress = ratio
                        }
                )
            }
            .frame(height: 14)

            // 純黑按鈕列
            HStack(spacing: 16) {
                // 播放 / 暫停
                Button(action: {
                    layer.isPlaying.toggle()
                }) {
                    Image(systemName: layer.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 28, height: 28)
                }

                Spacer()

                // 速度切換（對應齒輪設定）
                Menu {
                    ForEach(speeds, id: \.self) { spd in
                        Button(action: {
                            layer.speed = spd
                        }) {
                            HStack {
                                Text("\(String(format: "%.2g", spd))x")
                                if layer.speed == spd {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "gearshape.fill")
                        Text(spdText)
                            .font(.caption.monospacedDigit())
                    }
                    .foregroundColor(.white)
                }

                // Skin 造型選單（若有）
                if layer.skins.count > 1 {
                    Menu {
                        ForEach(layer.skins, id: \.self) { skin in
                            Button(action: {
                                layer.selectedSkin = skin
                            }) {
                                HStack {
                                    Text(skin)
                                    if layer.selectedSkin == skin {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "person.crop.rectangle")
                            .font(.system(size: 15))
                            .foregroundColor(.white)
                    }
                }

                // 動畫列表選單（對應原本的動畫列表按鈕）
                if !layer.animations.isEmpty {
                    Menu {
                        ForEach(layer.animations, id: \.self) { anim in
                            Button(action: {
                                layer.selectedAnimation = anim
                                layer.isPlaying = true
                            }) {
                                HStack {
                                    Text(anim)
                                    if layer.selectedAnimation == anim {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "list.bullet")
                            Text(layer.selectedAnimation)
                                .font(.caption)
                                .lineLimit(1)
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: 130, alignment: .trailing)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(Color.black)
        }
    }

    private var spdText: String {
        "\(String(format: "%.2g", layer.speed))x"
    }
}

// MARK: - 圖層資料模型
struct SpineLayer: Identifiable {
    let id: UUID
    let displayName: String
    let version: String
    let atlasName: String
    let skelName: String
    let isBinary: Bool
    let rawDataURIs: [String: String]
    var isVisible: Bool = true

    // 原生控制列雙向同步狀態
    var isPlaying: Bool = true
    var speed: Float = 1.0
    var progress: Float = 0.0
    var seekProgress: Float? = nil
    var animations: [String] = []
    var selectedAnimation: String = ""
    var skins: [String] = []
    var selectedSkin: String = ""
}

// MARK: - WKWebView 橋接（透過 WKScriptMessageHandler 與原生控制列雙向溝通）
struct SpineLayerWebView: UIViewRepresentable {
    @Binding var layer: SpineLayer
    let scale: CGFloat
    let offset: CGSize

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.userContentController.add(context.coordinator, name: "spineBridge")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.parent = self

        if context.coordinator.lastLoadedID == layer.id {
            var commands: [String] = []

            // 1. 畫布縮放與位移
            commands.append("""
            document.querySelectorAll('.spine-player-canvas').forEach(el => {
                el.style.transformOrigin = 'center center';
                el.style.transform = 'translate(\(offset.width)px, \(offset.height)px) scale(\(scale))';
            });
            """)

            // 2. 播放 / 暫停狀態同步
            if context.coordinator.lastIsPlaying != layer.isPlaying {
                context.coordinator.lastIsPlaying = layer.isPlaying
                commands.append(layer.isPlaying ? "if(window.spinePlayer) window.spinePlayer.play();" : "if(window.spinePlayer) window.spinePlayer.pause();")
            }

            // 3. 播放速度同步
            if context.coordinator.lastSpeed != layer.speed {
                context.coordinator.lastSpeed = layer.speed
                commands.append("if(window.spinePlayer) window.spinePlayer.speed = \(layer.speed);")
            }

            // 4. 切換動畫
            if !layer.selectedAnimation.isEmpty && context.coordinator.lastAnimation != layer.selectedAnimation {
                context.coordinator.lastAnimation = layer.selectedAnimation
                let escapedAnim = layer.selectedAnimation.replacingOccurrences(of: "\"", with: "\\\"")
                commands.append("if(window.spinePlayer) window.spinePlayer.setAnimation(\"\(escapedAnim)\", true);")
            }

            // 5. 切換 Skin
            if !layer.selectedSkin.isEmpty && context.coordinator.lastSkin != layer.selectedSkin {
                context.coordinator.lastSkin = layer.selectedSkin
                let escapedSkin = layer.selectedSkin.replacingOccurrences(of: "\"", with: "\\\"")
                commands.append("""
                if(window.spinePlayer && window.spinePlayer.skeleton) {
                    window.spinePlayer.skeleton.setSkinByName("\(escapedSkin)");
                    window.spinePlayer.skeleton.setSlotsToSetupPose();
                }
                """)
            }

            // 6. 拖曳時間軸跳轉
            if let seek = layer.seekProgress {
                commands.append("""
                if(window.spinePlayer && window.spinePlayer.animationState) {
                    const track = window.spinePlayer.animationState.getCurrent(0);
                    if(track && track.animation && track.animation.duration > 0) {
                        track.trackTime = track.animation.duration * \(seek);
                    }
                }
                """)
                DispatchQueue.main.async {
                    self.layer.seekProgress = nil
                }
            }

            if !commands.isEmpty {
                webView.evaluateJavaScript(commands.joined(separator: "\n"), completionHandler: nil)
            }
            return
        }

        context.coordinator.lastLoadedID = layer.id
        context.coordinator.lastIsPlaying = layer.isPlaying
        context.coordinator.lastSpeed = layer.speed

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
                    background: transparent !important;
                    pointer-events: none !important;
                    transform-origin: center center;
                    transform: translate(\(offset.width)px, \(offset.height)px) scale(\(scale));
                }
                /* 徹底隱藏網頁端內建工具列 */
                .spine-player-controls {
                    display: none !important;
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
                    window.spinePlayer = new spine.SpinePlayer("player-container", {
                        \(skelKey): "\(layer.skelName)",
                        atlasUrl: "\(layer.atlasName)",
                        rawDataURIs: rawURIs,
                        showControls: false,
                        alpha: true,
                        backgroundColor: "#00000000",
                        premultipliedAlpha: true,
                        success: function(player) {
                            // 兼容 3.8 ~ 4.3 不同版本的屬性路徑（skeleton.data 或 skeletonData）
                            const skel = player.skeleton || null;
                            const data = player.skeletonData || (skel && skel.data) || null;
                            const anims = (data && data.animations) ? data.animations.map(a => a.name) : [];
                            const skins = (data && data.skins) ? data.skins.map(s => s.name) : [];
                            const state = player.animationState || null;
                            const track0 = (state && state.getCurrent) ? state.getCurrent(0) : null;
                            const currentAnim = (track0 && track0.animation)
                                ? track0.animation.name
                                : (anims[0] || "");
                            const currentSkin = (skel && skel.skin) ? skel.skin.name : (skins[0] || "");

                            window.webkit.messageHandlers.spineBridge.postMessage({
                                type: "loaded",
                                animations: anims,
                                skins: skins,
                                currentAnim: currentAnim,
                                currentSkin: currentSkin
                            });

                            setInterval(() => {
                                const st = player.animationState || null;
                                if (!st || !st.getCurrent) return;
                                const track = st.getCurrent(0);
                                if (track && track.animation && track.animation.duration > 0) {
                                    const p = (track.trackTime % track.animation.duration) / track.animation.duration;
                                    window.webkit.messageHandlers.spineBridge.postMessage({
                                        type: "progress",
                                        value: p
                                    });
                                }
                            }, 60);
                        },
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
        Coordinator(self)
    }

    class Coordinator: NSObject, WKScriptMessageHandler {
        var parent: SpineLayerWebView
        var lastLoadedID: UUID?
        var lastIsPlaying: Bool = true
        var lastSpeed: Float = 1.0
        var lastAnimation: String = ""
        var lastSkin: String = ""

        init(_ parent: SpineLayerWebView) {
            self.parent = parent
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let dict = message.body as? [String: Any],
                  let type = dict["type"] as? String else { return }

            DispatchQueue.main.async {
                if type == "loaded" {
                    let anims = dict["animations"] as? [String] ?? []
                    let skins = dict["skins"] as? [String] ?? []
                    let currentAnim = dict["currentAnim"] as? String ?? ""
                    let currentSkin = dict["currentSkin"] as? String ?? ""

                    self.parent.layer.animations = anims
                    self.parent.layer.skins = skins
                    self.parent.layer.selectedAnimation = currentAnim
                    self.parent.layer.selectedSkin = currentSkin
                    self.lastAnimation = currentAnim
                    self.lastSkin = currentSkin
                } else if type == "progress" {
                    if self.parent.layer.seekProgress == nil,
                       let val = dict["value"] as? Double {
                        self.parent.layer.progress = Float(val)
                    }
                }
            }
        }
    }
}

#Preview {
    SimpleAnimation()
}
