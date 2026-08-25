import AppKit

/// 팩에서 읽어 둔 그림.
///
/// **원본을 그대로 들고 있지 않는다.** 엠블럼도 얼굴도 512×512인데 화면에서는 18pt나
/// 76pt로 그린다. 원본을 담으면 한 장이 1MB(512×512×4)고, 표를 스크롤하며 구단이 쌓이면
/// 수백 MB가 된다 — 보이지도 않는 해상도로.
///
/// **파일 읽기를 화면 그리는 도중에 하지 않으려고 있는 것이다.** 얼굴 팩은 외장에 두는
/// 사람이 많아서(이 기계도 그렇다) 한 장 여는 데 디스크가 깨어나는 시간이 붙는다.
/// 담아 두지 않으면 그 값을 렌더 패스마다 다시 치른다.
///
/// 축출은 `NSCache` 에게 맡긴다 — 손수 만든 LRU 와 달리 개수 상한만이 아니라 **시스템의
/// 메모리 압박에도 반응**하고, 잠금도 자기가 한다.
@MainActor
final class ImageCache {
    /// 구단 엠블럼. 가장 크게 그리는 곳이 18pt라 레티나에서도 48px면 남는다.
    static let emblems = ImageCache(pixels: 48, limit: 300, mode: .fit)
    /// 선수 얼굴. 76pt로 그리므로 레티나 몫까지 152px.
    static let portraits = ImageCache(pixels: 152, limit: 120, mode: .fill)

    /// 줄일 때 어느 변을 목표에 맞출 것인가. **화면이 그리는 방식과 같아야 한다** —
    /// `fit`은 긴 변이 프레임에 들어가고, `fill`은 짧은 변이 프레임을 채운다.
    /// 어긋나면 담아 둔 그림이 그릴 때보다 작아져 흐려진다.
    enum Mode { case fit, fill }

    private let pixels: CGFloat
    private let mode: Mode
    private let store = NSCache<NSString, NSImage>()

    private init(pixels: CGFloat, limit: Int, mode: Mode) {
        self.pixels = pixels
        self.mode = mode
        store.countLimit = limit
    }

    func image(_ url: URL?) -> NSImage? {
        guard let url else { return nil }
        let key = url.path as NSString
        if let hit = store.object(forKey: key) { return hit }
        guard let src = NSImage(contentsOf: url) else { return nil }
        let small = scaled(src)
        store.setObject(small, forKey: key)
        return small
    }

    /// **비율을 지켜서** 줄인다. 정사각으로 밀어 넣으면 세로가 긴 얼굴 팩에서 사람 얼굴이
    /// 눌리고, 정사각이 아닌 엠블럼도 찌그러진다. 원본이 이미 작으면 늘리지 않는다 —
    /// 없는 화소를 만들어 봐야 파일만 커진다.
    private func scaled(_ src: NSImage) -> NSImage {
        let w = src.size.width, h = src.size.height
        guard w > 0, h > 0 else { return src }
        let reference = mode == .fit ? max(w, h) : min(w, h)
        let factor = pixels / reference
        guard factor < 1 else { return src }
        let size = NSSize(width: max(1, (w * factor).rounded()),
                          height: max(1, (h * factor).rounded()))
        let out = NSImage(size: size)
        out.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        src.draw(in: NSRect(origin: .zero, size: size))
        out.unlockFocus()
        return out
    }
}
