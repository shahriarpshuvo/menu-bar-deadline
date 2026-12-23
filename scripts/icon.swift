import AppKit
import SwiftUI

struct Scene: View {
    var body: some View {
        ZStack {
            Color(red: 0.90, green: 0.93, blue: 0.97)
            Circle().fill(Color(red: 0.18, green: 0.42, blue: 0.96)).frame(width: 440).offset(x: 170, y: -170)
            Circle().fill(Color(red: 1.0, green: 0.45, blue: 0.36)).frame(width: 300).offset(x: -210, y: 210)
        }
        .frame(width: 824, height: 824)
    }
}

struct Icon: View {
    var body: some View {
        let tile = RoundedRectangle(cornerRadius: 185, style: .continuous)
        let glass = RoundedRectangle(cornerRadius: 135, style: .continuous)
        ZStack {
            Scene().clipShape(tile).shadow(color: .black.opacity(0.28), radius: 14, y: 10)
            glass.fill(.black.opacity(0.22)).frame(width: 600, height: 600).blur(radius: 28).offset(y: 16)
            Scene().blur(radius: 46).overlay(.white.opacity(0.34))
                .mask(glass.frame(width: 600, height: 600))
            glass.strokeBorder(.white.opacity(0.85), lineWidth: 7).frame(width: 600, height: 600)
            Image(systemName: "hourglass")
                .font(.system(size: 370, weight: .semibold))
                .foregroundStyle(Color(red: 0.08, green: 0.13, blue: 0.29))
            tile.strokeBorder(.white.opacity(0.6), lineWidth: 5).frame(width: 824, height: 824)
        }
        .frame(width: 1024, height: 1024)
    }
}

MainActor.assumeIsolated {
    let renderer = ImageRenderer(content: Icon())
    let bitmap = NSBitmapImageRep(cgImage: renderer.cgImage!)
    try! bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
}
