import SwiftUI
import PhotosUI

/// 키보드 배경 사진 고르기 (원본은 그대로, 줄인 사본만 저장)
struct BackgroundSection: View {
    @State private var picks: [PhotosPickerItem] = []
    @State private var thumbs: [UIImage] = []
    @State private var busy = false
    @State private var enabled = Backgrounds.enabled
    @State private var keyAlpha = Backgrounds.keyAlpha
    @State private var dim = Backgrounds.dim

    var body: some View {
        Section {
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
                            _ = Backgrounds.save(data)
                        }
                    }
                    picks = []
                    busy = false
                    refresh()
                }
            }

            if !thumbs.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 8)], spacing: 8) {
                    ForEach(thumbs.indices, id: \.self) { i in
                        ZStack(alignment: .topTrailing) {
                            Image(uiImage: thumbs[i]).resizable().scaledToFill()
                                .frame(height: 70).clipped().cornerRadius(8)
                            Button {
                                Backgrounds.delete(at: i)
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
        } header: {
            Text("배경 사진")
        } footer: {
            Text("키보드가 열릴 때마다 사진 중 하나가 무작위로 나옵니다. 사진은 키보드 크기로 줄인 사본만 이 아이폰 안에 저장됩니다(\(Backgrounds.storageName)). 키보드에서 사진이 보이려면 '전체 접근 허용'이 켜져 있어야 합니다.")
        }
        .onAppear(perform: refresh)
    }

    private func refresh() {
        thumbs = Backgrounds.all().compactMap { Backgrounds.thumbnail($0) }
    }
}
