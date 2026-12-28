import ForUSCore
import PhotosUI
import SwiftUI

/// 리포트를 보내기 전에 모양과 사진, 넣을 것을 고른다
struct StudioView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var term: Term
    @State private var format = Format.recap
    @State private var today = false
    @State private var show: Set<Part> = [.topics, .moments, .stats]
    @State private var line = ""
    @State private var report: Report?
    @State private var image: UIImage?
    @State private var large = false
    @State private var picked: PhotosPickerItem?
    @State private var notice: String?
    @State private var sending: ReportView.Sending?

    private var range: Term { today ? Term.today(.now) : term }

    var body: some View {
        VStack(spacing: 14) {
            if !large { bar }
            Button { withAnimation(.forus) { large.toggle() } } label: { preview }.buttonStyle(.plain).accessibilityLabel(say).accessibilityHint("누르면 크게 보여요")
            if !large { choices }
        }
        .padding(large ? 0 : 18).foregroundStyle(.white).background(Color(RGB(0x0B0C0F)).ignoresSafeArea()).preferredColorScheme(.dark)
        .task(id: "\(today) \(store.pair.cover?.uuidString ?? "") \(store.prints(in: range).count)") {
            let made = await Report.make(range, store, today: today)
            if made.pics.isEmpty && format == .polaroid { format = .recap }
            report = made
        }
        .task(id: "\(format) \(show.map(\.rawValue).sorted()) \(line) \(report?.stamp ?? "")") {
            if image != nil { try? await Task.sleep(for: .milliseconds(120)) } // 이어서 적는 동안에는 다시 그리지 않는다
            if !Task.isCancelled, let report { image = report.picture(format, partner: store.pair.you.name, show: show, line: line.trimmingCharacters(in: .whitespacesAndNewlines)) }
        }
        .onChange(of: picked) { if let picked { Task { await add(picked) } } }
        .alert(notice ?? "", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {}
        .sheet(item: $sending) { ShareSheet(image: $0.image).presentationDetents([.medium, .large]).ignoresSafeArea() }
    }

    private var bar: some View {
        Text("\(today ? "오늘" : term.season.name) 리포트").type(17, .extrabold, -0.04).frame(maxWidth: .infinity).frame(height: 42).overlay(alignment: .leading) {
            Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 16, weight: .semibold)).frame(width: 42, height: 42).background(.white.opacity(0.14), in: Circle()) }.buttonStyle(Press()).accessibilityLabel("닫기")
        }
    }
    private var preview: some View {
        Color.clear.overlay {
            if let image { Image(uiImage: image).resizable().aspectRatio(9 / 16, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: large ? 0 : 24)) } else { ProgressView().tint(.white) }
        }
        .contentShape(Rectangle())
    }
    private var say: String {
        guard let d = report?.recap else { return "만드는 중" }
        let topics = d.topics.map { "\($0.label) \($0.n)번" }.joined(separator: ", ")
        return format.rawValue + (topics.isEmpty ? "" : ". 많이 한 얘기: \(topics)") + ". 메시지 \(d.count)개"
    }

    @ViewBuilder private var choices: some View {
        HStack(spacing: 0) {
            ForEach(Format.allCases) { l in
                let off = l == .polaroid && report?.stage.photos.isEmpty != false
                Button { format = l } label: { Text(l.rawValue).type(14.5, .semibold).foregroundStyle(format == l ? Color.on : Color.white).padding(.horizontal, 13).frame(height: 36).background(format == l ? Color.white : Color.clear, in: Capsule()) }
                    .buttonStyle(.plain).disabled(off).opacity(off ? 0.35 : 1).accessibilityAddTraits(format == l ? .isSelected : [])
            }
        }
        .padding(3).background(.white.opacity(0.14), in: Capsule()).frame(maxWidth: .infinity, alignment: .leading)
        ScrollView(.horizontal) {
            LazyHStack(spacing: 8) {
                PhotosPicker(selection: $picked, matching: .images) {
                    HStack(spacing: 6) { Image(systemName: "photo.badge.plus").font(.system(size: 16, weight: .semibold)); Text("사진 올리기").type(14, .semibold) }.padding(.horizontal, 14).frame(height: 46).background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 13))
                }
                .buttonStyle(.plain)
                ForEach(Array((report?.pics ?? []).enumerated()), id: \.element.id) { i, p in photo(i, p) }
            }
            .padding(.vertical, 5).padding(.horizontal, 3)
        }
        .scrollIndicators(.hidden).frame(height: 56).padding(.trailing, -18)
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                chip("오늘만", today) { if !today && store.count(in: Term.today(.now)).all == 0 { notice = "오늘 주고받은 메시지가 없어요" } else { today.toggle() } }
                ForEach(Part.allCases) { p in chip(p.rawValue, show.contains(p)) { if show.remove(p) == nil { show.insert(p) } } }
            }
            .padding(.horizontal, 18)
        }
        .scrollIndicators(.hidden).padding(.horizontal, -18)
        TextField("리포트에 넣을 한 줄", text: $line, prompt: Text("한 줄 남기기 (선택)").foregroundStyle(.white.opacity(0.6))).accessibilityLabel("리포트에 넣을 한 줄")
            .type(16).submitLabel(.done).tint(.white).padding(.horizontal, 20).frame(height: 50).background(.white.opacity(0.13), in: Capsule())
            .onChange(of: line) { if line.count > 40 { line = String(line.prefix(40)) } }
        WideButton(title: "이미지로 공유", fill: .white, text: .on) { sending = image.map { .init(image: $0) } }.disabled(image == nil)
    }
    private func chip(_ name: String, _ on: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) { Text(name).type(14, .semibold).foregroundStyle(on ? Color.on : Color.white.opacity(0.78)).padding(.horizontal, 14).frame(height: 36).background(on ? Color.white : Color.white.opacity(0.13), in: Capsule()) }
            .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
    private func photo(_ i: Int, _ p: Report.Pic) -> some View {
        Button { store.edit { $0.cover = p.id } } label: {
            Thumb(id: p.id).frame(width: 46, height: 46).clipShape(RoundedRectangle(cornerRadius: 13))
                .overlay { if i == 0 { RoundedRectangle(cornerRadius: 16).inset(by: -3).strokeBorder(.white, lineWidth: 2) } }
        }
        .buttonStyle(.plain).accessibilityLabel("\(i + 1)번째 사진을 맨 앞에 쓰기").accessibilityAddTraits(i == 0 ? .isSelected : [])
        .overlay(alignment: .topTrailing) {
            if p.own && i == 0 {
                Button { store.drop(print: p.id) } label: { Image(systemName: "xmark").font(.system(size: 9, weight: .heavy)).foregroundStyle(Color.on).frame(width: 22, height: 22).background(.white, in: Circle()) }
                    .buttonStyle(.plain).offset(x: 6, y: -5).accessibilityLabel("올린 사진 빼기")
            }
        }
    }
    private func add(_ item: PhotosPickerItem) async {
        defer { picked = nil }
        guard let data = try? await item.loadTransferable(type: Data.self), let small = await Task.detached(operation: { Shrink.photo(data) }).value else { notice = "이 파일은 사진으로 열 수 없어요"; return }
        store.add(print: small.data, at: min(range.to.addingTimeInterval(-1), .now))
    }
}

private struct Thumb: View {
    @Environment(Store.self) private var store
    var id: UUID
    @State private var image: UIImage?
    var body: some View {
        ZStack { Color.white.opacity(0.14); if let image { Image(uiImage: image).resizable().scaledToFill() } }
            .task { if let data = store.picture(id) { image = await Task.detached { Shrink.image(data, 140).map { UIImage(cgImage: $0) } }.value } }
    }
}
