import SpineiOS
import SwiftUI
import UniformTypeIdentifiers

struct SimpleAnimation: View {
    @StateObject private var controller = SpineController(
        onInitialized: { _ in }
    )
    @State private var showPicker = false
    @State private var atlasURL: URL?
    @State private var skeletonURL: URL?
    @State private var animations: [String] = []
    @State private var selectedAnim: String = ""
    @State private var statusText: String = "請點擊右上角「開啟資料夾」\n選擇包含 .atlas、.png 與 .json/.skel 的資料夾"
    @State private var viewID = UUID()

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Color(.systemBackground).ignoresSafeArea()
                if let atlas = atlasURL, let skeleton = skeletonURL {
                    SpineView(
                        from: .http(atlasURL: atlas, skeletonURL: skeleton),
                        controller: controller,
                        mode: .fit,
                        alignment: .center
                    )
                    .id(viewID)
                } else {
                    Text(statusText)
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)
                        .padding()
                }
            }

            if !animations.isEmpty {
                Divider()
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(animations, id: \.self) { anim in
                            Button(anim) {
                                selectedAnim = anim
                                controller.animationState.setAnimation(0, anim, true)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(selectedAnim == anim ? .accentColor : .gray)
                        }
                    }
                    .padding()
                }
            }
        }
        .onDisappear {
            controller.dispose()
        }
        .navigationTitle("Spine 預覽器")
        .inlineNavigationTitle()
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("開啟資料夾") {
                    showPicker = true
                }
            }
        }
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

            // 更新檔案路徑並強制重建 SpineView
            self.atlasURL = foundAtlas
            self.skeletonURL = foundSkel
            self.viewID = UUID()

            // 等待 SpineView 初始化後，自動抓取所有動畫名稱並播放第一個
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                let data = controller.skeletonData
                let animNames = data.animations.map { $0.name }
                self.animations = animNames
                if let first = animNames.first {
                    self.selectedAnim = first
                    controller.animationState.setAnimation(0, first, true)
                }
            }
        } catch {
            statusText = "載入失敗：\(error.localizedDescription)"
            atlasURL = nil
            skeletonURL = nil
        }
    }
}

#Preview {
    SimpleAnimation()
}
