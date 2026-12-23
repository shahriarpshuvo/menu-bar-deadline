import AppKit
import SwiftUI

struct Icon: View {
    let canvas: CGFloat

    var body: some View {
        let tile = RoundedRectangle(cornerRadius: 185, style: .continuous)
        ZStack {
            tile.fill(Color(white: 0.035))
                .overlay {
                    Ellipse()
                        .fill(RadialGradient(colors: [.white.opacity(0.5), .white.opacity(0.16), .clear], center: .center, startRadius: 0, endRadius: 400))
                        .frame(width: 800, height: 800)
                        .scaleEffect(x: 1.15, y: 0.85)
                        .offset(y: -430)
                }
                .clipShape(tile)
            Image(systemName: "hourglass")
                .font(.system(size: 430, weight: .semibold))
                .foregroundStyle(LinearGradient(colors: [.white, Color(white: 0.72)], startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.6), radius: 16, y: 14)
        }
        .frame(width: 824, height: 824)
        .frame(width: canvas, height: canvas)
    }
}

MainActor.assumeIsolated {
    for (file, canvas) in zip(CommandLine.arguments.dropFirst(), [1024.0, 824.0]) {
        let bitmap = NSBitmapImageRep(cgImage: ImageRenderer(content: Icon(canvas: canvas)).cgImage!)
        try! bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
    }
}
