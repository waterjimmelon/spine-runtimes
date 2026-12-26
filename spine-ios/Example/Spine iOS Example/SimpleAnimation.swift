import SpineiOS
import SwiftUI
import UniformTypeIdentifiers

struct SimpleAnimation: View {
    @State private var showPicker = false
    @State private var atlasURL: URL?
    @State private var skeletonURL: URL?
    @State private var animations: [String] = []
    @State private var selectedAnim: String = ""
    @State private var statusText: String = "請點擊右上角「開啟資料夾」\n選擇包含 .atlas、.png 與 .json/.skel 的資料夾"
    @State private var viewID = UUID()
    @State private var activeController: SpineController?

    var body: some View {
        VStack(spacing: 0) {
            // 頂部操作列
            HStack {
                Text(atlasURL == nil ? "尚未載入動畫" : "已載入：\(animations.count) 個動作")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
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

            // 動畫顯示區
            ZStack {
                Color(.systemBackground).ignoresSafeArea()
                if let atlas = atlasURL, let skeleton = skeletonURL {
                    SpineFilePlayerView(
                        atlasURL: atlas,
                        skeletonURL: skeleton,
                        onLoaded: { controller, names in
                            self.activeController = controller
                            self.animations = names
                            if let first = names.first {
                                self.selectedAnim = first
                                _ = controller.animationState.setAnimation(0, first, true)
                            }
                        }
                    )
                    .id(viewID)
                } else {
                    Text(statusText)
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)
                        .padding()
                }
            }

            // 底部動畫切換列
            if !animations.isEmpty {
                Divider()
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(animations, id: \.self) { anim in
                            Button(action: {
                                selectedAnim = anim
                                if let ctrl = activeController {
                                    _ = ctrl.animationState.setAnimation(0, anim, true)
                                }
                            }) {
                                Text(anim)
                                    .font(.subheadline.bold())
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(selectedAnim == anim ? Color.accentColor : Color.gray)
                                    .foregroundColor(.white)
                                    .cornerRadius(8)
                            }
                        }
                    }
                    .padding()
                }
            }
        }
        .navigationTitle("Spine 預覽器")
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
                .appendingPathComponent("SpinePreview", isDirectory: true)
            try? FileManager.default.removeItem(at: tempDir)
            try FileManager.default.copyItem(at: url, to: tempDir)

            let files = try FileManager.default.contentsOfDirectory(
                at: tempDir,
                includingPropertiesForKeys: nil
            )
            guard let foundAtlas = files.first(where: { $0.pathExtension.lowercased() == "atlas" }),
                  let foundSkel = files.first(where: { ["json", "skel"].contains($0.pathExtension.lowercased()) }) else {
                statusText = "資料夾內找不到 .atlas 或 .json/.skel 檔案"
                atlasURL = nil
                skeletonURL = nil
                return
            }

            self.animations = []
            self.selectedAnim = ""
            self.activeController = nil
            self.atlasURL = foundAtlas
            self.skeletonURL = foundSkel
            self.viewID = UUID()
        } catch {
            statusText = "載入失敗：\(error.localizedDescription)"
            atlasURL = nil
            skeletonURL = nil
        }
    }
}

struct SpineFilePlayerView: View {
    let atlasURL: URL
    let skeletonURL: URL
    let onLoaded: (SpineController, [String]) -> Void

    @StateObject private var controller: SpineController

    init(
        atlasURL: URL,
        skeletonURL: URL,
        onLoaded: @escaping (SpineController, [String]) -> Void
    ) {
        self.atlasURL = atlasURL
        self.skeletonURL = skeletonURL
        self.onLoaded = onLoaded
        _controller = StateObject(
            wrappedValue: SpineController(
                onInitialized: { ctrl in
                    let animList = ctrl.skeletonData.animations
                    var names: [String] = []
                    for i in 0..<Int(animList.count) {
                        if let name = animList[i]?.name {
                            names.append(String(name))
                        }
                    }
                    DispatchQueue.main.async {
                        onLoaded(ctrl, names)
                    }
                }
            )
        )
    }

    var body: some View {
        SpineView(
            from: .http(atlasURL: atlasURL, skeletonURL: skeletonURL),
            controller: controller,
            mode: .fit,
            alignment: .center
        )
        .onDisappear {
            controller.dispose()
        }
    }
}

#Preview {
    SimpleAnimation()
}
