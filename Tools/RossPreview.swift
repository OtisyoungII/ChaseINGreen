import AppKit
import SwiftUI

@main
struct RossPreview {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        for label in ["personal", "business"] {
            let root = URL(fileURLWithPath: CommandLine.arguments[1])
            let raw = try Data(contentsOf: root.appendingPathComponent(label+"-review.json"))
            let data = try JSONDecoder().decode(RossReview.self, from: raw)
            _ = try RossReview.checked(raw, account: data.account_id, connection: data.connection_id)
            precondition((try? RossReview.checked(raw, account: UUID(), connection: data.connection_id)) == nil)
            let renderer = ImageRenderer(content:
                RossCards(data: data, label: "Kraken · " + label.capitalized + " · Retained review", now: Date())
                    .padding(20).frame(width: 414).background(Color(nsColor: .windowBackgroundColor))
                    .environment(\.colorScheme, .light))
            renderer.scale = 2
            guard let image = renderer.cgImage,
                  let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
            else { throw RossReview.Invalid.rejected }
            try png.write(to: root.appendingPathComponent(label+"-preview.png"))
            print(label, data.rows.count, "STOP and binding checks passed")
        }
    }
}
