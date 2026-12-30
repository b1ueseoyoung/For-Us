import ForUSCore
import MapKit

/// 이름으로 장소의 위치를 찾는다. 이름마다 후보 몇 곳을 돌려주고, 찾지 못하면 비워 둔다
protocol Atlas: Sendable {
    func find(_ names: [String]) async -> [[Course.Point]]
}

/// 아이폰에 있는 Apple 지도. 열쇠나 위치 권한이 필요 없다
struct AppleAtlas: Atlas {
    func find(_ names: [String]) async -> [[Course.Point]] {
        await withTaskGroup(of: (Int, [Course.Point]).self) { g in
            for (i, n) in names.enumerated() where !n.isEmpty { g.addTask { (i, await Self.one(n)) } }
            var out = Array(repeating: [Course.Point](), count: names.count)
            for await (i, points) in g { out[i] = points }
            return out
        }
    }
    @MainActor private static func one(_ name: String) async -> [Course.Point] {
        let q = MKLocalSearch.Request(); q.naturalLanguageQuery = name; q.resultTypes = [.pointOfInterest, .address]
        q.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 36.4, longitude: 127.8), span: MKCoordinateSpan(latitudeDelta: 5, longitudeDelta: 5)) // 우리나라를 먼저 본다
        let search = MKLocalSearch(request: q), late = Task { try? await Task.sleep(for: .seconds(6)); search.cancel() } // 느리면 위치 없이 정한다
        defer { late.cancel() }
        guard let found = try? await search.start() else { return [] }
        return found.mapItems.prefix(5).map { Course.Point($0.placemark.coordinate.latitude, $0.placemark.coordinate.longitude) }
    }
}
