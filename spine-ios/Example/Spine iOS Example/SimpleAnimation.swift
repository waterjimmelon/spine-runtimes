import SwiftUI
import Spine
import UniformTypeIdentifiers

struct SimpleAnimationView: View {
    @StateObject private var controller = SpineController(onInitialized: { _ in })
    @State private var showPicker = false
    @State private var animations: [String] = []
    @State private var selectedAnim: String = ""
    @State private var statusText: String = "請點擊右上角選擇 Spine 資料夾\n(內需含 .atlas、.png 及 .json 或 .skel)"
    @State private var currentFolder: URL?

    var body: some View {
        VStack(spacing: 0) {
            // 動畫顯示區
            ZStack {
                Color(.systemBackground).ignoresSafeArea()
                if currentFolder != nil {
                    SpineView(from: .custom, controller: controller, boundsProvider: FitBounds(alignment: .center))
                        .id(currentFolder) // 切換資料夾時重新建立視圖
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
                            Button(anim) {
                                selectedAnim = anim
                                controller.animationState.setAnimationByName(trackIndex: 0, animationName: anim, loop: true)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(selectedAnim == anim ? .accentColor : .gray)
                        }
                    }
                    .padding()
                }
            }
        }
        .navigationTitle("Spine 預覽器")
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
            // 複製到 App 暫存區以確保持續讀取權限與貼圖路徑正確
            let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("SpinePreview", isDirectory: true)
            try? FileManager.default.removeItem(at: tempDir)
            try FileManager.default.copyItem(at: url, to: tempDir)

            let files = try FileManager.default.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: nil)
            guard let atlasURL = files.first(where: { $0.pathExtension.lowercased() == "atlas" }),
                  let skelURL = files.first(where: { ["json", "skel"].contains($0.pathExtension.lowercased()) }) else {
                statusText = "資料夾內找不到 .atlas 或 .json/.skel 檔案"
                currentFolder = nil
                return
            }

            let atlas = try Atlas(from: atlasURL)
            let drawable = SkeletonDrawable(atlas: atlas, skeletonData: try SkeletonData(from: skelURL, atlas: atlas))

            self.animations = drawable.skeletonData.animations.map { $0.name }
            self.selectedAnim = self.animations.first ?? ""
            self.currentFolder = tempDir

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                if let first = self.animations.first {
                    controller.animationState.setAnimationByName(trackIndex: 0, animationName: first, loop: true)
                }
            }
        } catch {
            statusText = "載入失敗：\(error.localizedDescription)"
            currentFolder = nil
        }
    }
}
