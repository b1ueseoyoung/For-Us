import Photos
import SwiftUI

/// 크게 볼 사진 한 장
struct Shot: Identifiable {
    let id: UUID, data: Data, title: String
    @MainActor init?(_ m: Message, who: String) {
        guard m.hasPhoto, let data = m.photo else { return nil }
        id = m.id; self.data = data; title = "\(who), \(Say.stamp(m.at)) \(Say.clock(m.at))"
    }
}

enum Album {
    /// 받은 그대로 사진 앱에 더하고, 화면에 띄울 말을 돌려준다. 처음 한 번은 아이폰이 허락을 묻는다
    static func save(_ data: Data) async -> String {
        let may = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard may == .authorized || may == .limited else { return "아이폰 설정에서 사진 추가를 허용하면 저장할 수 있어요" }
        do {
            try await PHPhotoLibrary.shared().performChanges { PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil) }
            return "사진 앱에 저장했어요"
        } catch { return "사진을 저장하지 못했어요" }
    }
}

/// 사진을 화면 가득 본다. 벌리거나 두 번 누르면 커지고, 아래로 당기면 닫힌다
struct PhotoPage: View {
    @Environment(\.dismiss) private var dismiss
    var shot: Shot
    @State private var image: UIImage?
    @State private var bare = false
    @State private var saving = false
    @State private var word: String?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let image { Zoom(image: image, title: shot.title, tap: { withAnimation(.out(0.2)) { bare.toggle() } }, pull: { dismiss() }).ignoresSafeArea() } else { ProgressView().tint(.white) }
            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    button("닫기", "xmark") { dismiss() }
                    Text(shot.title).type(15, .semibold).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity).accessibilityHidden(true)
                    Color.clear.frame(width: 48, height: 48)
                }
                .padding(.horizontal, 8).padding(.bottom, 20).background(shade(.top).ignoresSafeArea())
                Spacer()
                if let word { Text(word).type(14.5, .semibold).multilineTextAlignment(.center).padding(.horizontal, 18).padding(.vertical, 13).background(Color(white: 0.17), in: RoundedRectangle(cornerRadius: 18)).padding(.bottom, 12).transition(.opacity) }
                HStack {
                    button("저장", "square.and.arrow.down", save).disabled(saving)
                    Spacer()
                    button("공유", "square.and.arrow.up") { if let image { Share.open(image) } }.disabled(image == nil)
                }
                .padding(.horizontal, 16).padding(.top, 20).background(shade(.bottom).ignoresSafeArea())
            }
            .opacity(bare ? 0 : 1).allowsHitTesting(!bare)
        }
        .foregroundStyle(.white).preferredColorScheme(.dark).statusBarHidden(bare)
        .accessibilityAction(.escape) { dismiss() }
        .task { let data = shot.data; image = await Task.detached { UIImage(data: data)?.preparingForDisplay() }.value }
    }
    private func shade(_ edge: UnitPoint) -> LinearGradient { LinearGradient(colors: [.black.opacity(0.62), .clear], startPoint: edge, endPoint: edge == .top ? .bottom : .top) }
    private func button(_ title: String, _ icon: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) { Image(systemName: icon).font(.system(size: 19, weight: .semibold)).frame(width: 48, height: 48).contentShape(Rectangle()) }.buttonStyle(Press()).accessibilityLabel(title)
    }
    private func save() {
        saving = true
        Task {
            let said = await Album.save(shot.data); saving = false
            withAnimation(.out(0.2)) { word = said }
            AccessibilityNotification.Announcement(said).post()
            try? await Task.sleep(for: .seconds(2.6)); withAnimation(.out(0.2)) { word = nil }
        }
    }
}

private struct Zoom: UIViewRepresentable {
    var image: UIImage, title: String, tap: () -> Void, pull: () -> Void
    func makeUIView(context: Context) -> Board { Board(image, title) }
    func updateUIView(_ v: Board, context: Context) { v.tap = tap; v.pull = pull }

    final class Board: UIScrollView, UIScrollViewDelegate {
        var tap = {}, pull = {}
        private let picture: UIImageView
        private var laid = CGSize.zero

        init(_ image: UIImage, _ title: String) {
            picture = UIImageView(image: image)
            super.init(frame: .zero)
            delegate = self; maximumZoomScale = 4; alwaysBounceVertical = true; showsVerticalScrollIndicator = false; showsHorizontalScrollIndicator = false; contentInsetAdjustmentBehavior = .never
            picture.isAccessibilityElement = true; picture.accessibilityLabel = "사진, \(title)"; picture.accessibilityIgnoresInvertColors = true
            addSubview(picture)
            let once = UITapGestureRecognizer(target: self, action: #selector(one)), twice = UITapGestureRecognizer(target: self, action: #selector(two))
            twice.numberOfTapsRequired = 2; once.require(toFail: twice); addGestureRecognizer(once); addGestureRecognizer(twice)
        }
        required init?(coder: NSCoder) { nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            guard bounds.size != laid, bounds.width > 0, let s = picture.image?.size, s.width > 0 else { return }
            laid = bounds.size; zoomScale = 1
            let k = min(bounds.width / s.width, bounds.height / s.height)
            picture.frame = CGRect(x: 0, y: 0, width: s.width * k, height: s.height * k); contentSize = picture.frame.size; settle()
        }
        /// 화면보다 작은 쪽은 가운데에 둔다
        private func settle() { picture.center = CGPoint(x: max(contentSize.width, bounds.width) / 2, y: max(contentSize.height, bounds.height) / 2) }
        @objc private func one() { tap() }
        @objc private func two(_ g: UITapGestureRecognizer) {
            if zoomScale > 1 { return setZoomScale(1, animated: true) }
            let p = g.location(in: picture), w = bounds.width / 2.5, h = bounds.height / 2.5
            zoom(to: CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), animated: true)
        }
        func viewForZooming(in scrollView: UIScrollView) -> UIView? { picture }
        func scrollViewDidZoom(_ scrollView: UIScrollView) { settle(); picture.accessibilityValue = zoomScale > 1.01 ? "확대함" : nil }
        func scrollViewWillEndDragging(_ scrollView: UIScrollView, withVelocity v: CGPoint, targetContentOffset: UnsafeMutablePointer<CGPoint>) {
            if zoomScale <= 1.01 && (contentOffset.y < -70 || (contentOffset.y < -16 && v.y < -1)) { pull() }
        }
    }
}
