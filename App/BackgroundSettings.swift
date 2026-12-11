import SwiftUI
import PhotosUI

/// 키보드 배경 사진 고르기 (원본은 그대로, 줄인 사본만 저장)
struct BackgroundSection: View {
    @State private var picks: [PhotosPickerItem] = []
    @State private var files: [URL] = []
    @State private var thumbs: [URL: UIImage] = [:]
    @State private var busy = false
    @State private var enabled = Backgrounds.enabled
    @State private var keyAlpha = Backgrounds.keyAlpha
    @State private var dim = Backgrounds.dim
    private let available = Backgrounds.folder != nil

    var body: some View {
        Section {
            if !available {
                Text("앱 그룹을 쓸 수 없어 배경 사진을 저장할 수 없습니다. (서명 문제)")
                    .foregroundStyle(.red)
            } else {
                Toggle("배경 사진 쓰기", isOn: $enabled)
                    .onChange(of: enabled) { Backgrounds.enabled = $0 }

                PhotosPicker(selection: $picks, maxSelectionCount: 20, matching: .images) {
                    Label(busy ? "저장 중…" : "사진 추가", systemImage: "photo.on.rectangle.angled")
                }
                .disabled(busy)
                .onChange(of: picks) { items in
                    guard !items.isEmpty else { return }
                    busy = true
                    Task {
                        for item in items {
                            if let data = try? await item.loadTransferable(type: Data.self) {
                                _ = await Task.detached { Backgrounds.save(data) }.value
                            }
                        }
                        picks = []
                        busy = false
                        refresh()
                    }
                }

                if !files.isEmpty {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 8)], spacing: 8) {
                        ForEach(files, id: \.self) { url in
                            ZStack(alignment: .topTrailing) {
                                if let img = thumbs[url] {
                                    Image(uiImage: img).resizable().scaledToFill()
                                        .frame(height: 70).clipped().cornerRadius(8)
                                } else {
                                    Color.gray.opacity(0.2).frame(height: 70).cornerRadius(8)
                                }
                                Button {
                                    Backgrounds.delete(url)
                                    refresh()
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.title3).foregroundStyle(.white, .black.opacity(0.6))
                                }
                                .buttonStyle(.plain)
                                .padding(3)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                VStack(alignment: .leading) {
                    Text("키 불투명도 \(Int(keyAlpha * 100))%")
                    Slider(value: $keyAlpha, in: 0.3...1)
                        .onChange(of: keyAlpha) { Backgrounds.keyAlpha = $0 }
                }
                VStack(alignment: .leading) {
                    Text("사진 어둡게 \(Int(dim * 100))%")
                    Slider(value: $dim, in: 0...0.6)
                        .onChange(of: dim) { Backgrounds.dim = $0 }
                }
            }
        } header: {
            Text("배경 사진")
        } footer: {
            Text("키보드가 열릴 때마다 사진 중 하나가 무작위로 나옵니다. 사진은 키보드 크기로 줄인 사본만 이 아이폰 안에 저장됩니다. 키보드에서 사진이 보이려면 '전체 접근 허용'이 켜져 있어야 합니다.")
        }
        .onAppear(perform: refresh)
    }

    private func refresh() {
        files = Backgrounds.list()
        for url in files where thumbs[url] == nil {
            Task.detached {
                let t = Backgrounds.thumbnail(url)
                await MainActor.run { thumbs[url] = t }
            }
        }
    }
}
