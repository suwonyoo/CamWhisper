import SwiftUI

enum Desk {
  static let paper = Color(red: 0.083, green: 0.086, blue: 0.105)
  static let layer = Color(red: 0.112, green: 0.115, blue: 0.142)
  static let hover = Color.white.opacity(0.075)
  static let ink = Color(white: 0.95)
  static let muted = Color(white: 0.72)
  static let quiet = Color(white: 0.60)
  static let rule = Color.white.opacity(0.105)
  static let accent = Color(red: 0.788, green: 0.717, blue: 1)
  static func type(_ size: CGFloat = 14, strong: Bool = false) -> Font {
    .custom(strong ? "IBMPlexSansKR-SmBld" : "IBMPlexSansKR", fixedSize: size)
  }
  static var line: some View { rule.frame(height: 1) }

  @MainActor private static var images: [String: NSImage] = [:]

  @MainActor static func icon(_ name: String, size: CGFloat = 16) -> some View {
    if images[name] == nil, let url = Bundle.main.url(forResource: "cw-" + name, withExtension: "svg") {
      images[name] = NSImage(contentsOf: url)
    }
    return Image(nsImage: images[name] ?? NSImage())
      .renderingMode(.template).resizable().scaledToFit().frame(width: size, height: size)
      .accessibilityHidden(true)
  }
}

struct DeskAction: ButtonStyle {
  var primary = false
  @Environment(\.isEnabled) var enabled
  @State private var hovered = false
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(Desk.type(14, strong: primary))
      .padding(.horizontal, primary ? 16 : 8)
      .frame(minHeight: primary ? 40 : 32)
      .foregroundStyle(primary ? Desk.paper : (hovered ? Desk.ink : Desk.muted))
      .background(
        primary ? (hovered ? Color.white : Desk.accent) : (hovered ? Desk.hover : .clear),
        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
      )
      .opacity(enabled ? (configuration.isPressed ? 0.65 : 1) : 0.5)
      .contentShape(Rectangle())
      .onHover { hovered = $0 }
  }
}

struct DeskTabs: View {
  var titles: [String]
  @Binding var selection: Int
  var body: some View {
    HStack(spacing: 24) {
      ForEach(titles.indices, id: \.self) { i in
        Button {
          selection = i
        } label: {
          Text(titles[i]).font(Desk.type(14, strong: selection == i))
            .foregroundStyle(selection == i ? Desk.ink : Desk.muted)
            .frame(height: 40).contentShape(Rectangle())
            .overlay(alignment: .bottom) {
              if selection == i { Desk.accent.frame(height: 2) }
            }
        }.buttonStyle(.plain).accessibilityAddTraits(selection == i ? .isSelected : [])
      }
      Spacer()
    }
  }
}

/// The open ring and waveform from the CamWhisper mark.
struct WhisperMark: View {
  var body: some View {
    Canvas { context, size in
      context.scaleBy(x: size.width / 128, y: size.height / 128)
      var ring = Path()
      ring.addArc(center: CGPoint(x: 56, y: 64), radius: 45,
        startAngle: .degrees(50), endAngle: .degrees(310), clockwise: false)
      context.stroke(ring, with: .color(Desk.accent), style: StrokeStyle(lineWidth: 17, lineCap: .round))
      for (i, half) in [6, 18, 10, 1].enumerated() {
        var bar = Path()
        bar.move(to: CGPoint(x: 56 + 20 * i, y: 64 - half))
        bar.addLine(to: CGPoint(x: 56 + 20 * i, y: 64 + half))
        context.stroke(bar, with: .color(Desk.accent), style: StrokeStyle(lineWidth: 13, lineCap: .round))
      }
    }.accessibilityHidden(true)
  }
}
