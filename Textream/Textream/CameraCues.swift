import AppKit
import SwiftUI

private enum CueLayout {
  static let textWidth: CGFloat = 676
  static let spokenHeight: CGFloat = 78
  static let fullHeight: CGFloat = 64
  static let shortHeight: CGFloat = 36
  static let background = Color(red: 0.051, green: 0.052, blue: 0.067)
  static let secondary = Color(red: 0.79, green: 0.79, blue: 0.84)

  static func height(_ bilingual: Bool, screen: NSScreen) -> CGFloat {
    max(bilingual ? fullHeight : shortHeight, screen.safeAreaInsets.top)
  }
}

private struct CueStrip: View {
  let terms: [String]
  let meanings: [String: String]
  let gap: CGFloat
  let size: CGFloat
  @State private var shown = false
  @Environment(\.accessibilityReduceMotion) var reduceMotion

  private var glossSize: CGFloat { min(16, max(13, size - 2)) }
  private var column: CGFloat {
    func measure(_ value: String, _ points: CGFloat, _ strong: Bool) -> CGFloat {
      let font = NSFont(name: strong ? "IBMPlexSansKR-SmBld" : "IBMPlexSansKR", size: points)
        ?? NSFont.systemFont(ofSize: points, weight: strong ? .semibold : .regular)
      return (value as NSString).size(withAttributes: [.font: font]).width
    }
    let widest = terms.enumerated().map { index, term in
      max(measure(term, size, index == 0), measure(meanings[term] ?? "", glossSize, false))
    }.max() ?? 0
    return max((CueLayout.textWidth - gap) / 4, min(280, ceil(widest) + 20))
  }

  private func cell(_ i: Int, width: CGFloat) -> some View {
    VStack(spacing: 1) {
      Text(terms[i])
        .font(Desk.type(size, strong: i == 0))
        .foregroundStyle(i == 0 ? Desk.accent : Desk.ink)
      if !meanings.isEmpty {
        Text(meanings[terms[i]] ?? " ")
          .font(Desk.type(glossSize, strong: i == 0))
          .foregroundStyle(i == 0 ? Desk.ink : CueLayout.secondary)
      }
    }
    .lineLimit(1).minimumScaleFactor(0.7)
    .padding(.horizontal, 8)
    .frame(width: width)
    .opacity(shown || reduceMotion ? 1 : 0)
    .offset(y: shown || reduceMotion ? 0 : 3)
    .animation(reduceMotion ? nil : .easeOut(duration: 0.17).delay(Double(i) * 0.055), value: shown)
  }

  @ViewBuilder private func side(_ indices: [Int], width: CGFloat) -> some View {
    let active = indices.filter { terms.indices.contains($0) }
    HStack(spacing: 0) {
      ForEach(active, id: \.self) { i in
        cell(i, width: width)
          .frame(maxHeight: .infinity)
          .background(i == 0 ? Desk.accent.opacity(0.095) : Color.clear)
          .overlay(alignment: .bottom) {
            if i == 0 { Capsule().fill(Desk.accent).frame(width: 24, height: 2).padding(.bottom, 1) }
          }
          .overlay(alignment: .leading) {
            if i != active.first { Color.white.opacity(0.13).frame(width: 1, height: meanings.isEmpty ? 18 : 34) }
          }
      }
    }
    .background(CueLayout.background)
    .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 11, bottomTrailingRadius: 11))
  }

  var body: some View {
    GeometryReader { proxy in
      let width = min(column, max(1, (proxy.size.width - gap - 16) / 4))
      HStack(spacing: 0) {
        side([3, 1], width: width).frame(maxWidth: .infinity, alignment: .trailing)
        Color.clear.frame(width: gap)
        side([0, 2], width: width).frame(maxWidth: .infinity, alignment: .leading)
      }
    }.onAppear { shown = true }
  }
}

@MainActor
final class CameraCues {
  static let shared = CameraCues()
  private var panel: NSPanel?
  private var captions: NSPanel?
  private var lastCaption: LiveCaption?
  private var presented = false
  private var preview: Task<Void, Never>?
  private var terms = ["resilience", "adaptability", "resolve", "grit"]
  private var enabled = false

  func configure() {
    let alert = NSAlert()
    alert.messageText = "Camera cues"
    alert.informativeText =
      "Show live speech below the prompter. Enter comma-separated terms in priority order. Up to four appear when you pause during speech tracking. Terms stay in memory until you quit."
    let input = NSTextField(string: terms.joined(separator: ", "))
    input.frame.size = NSSize(width: 400, height: 24)
    alert.accessoryView = input
    alert.addButton(withTitle: "Enable & Preview")
    alert.addButton(withTitle: "Turn Off")
    alert.addButton(withTitle: "Cancel")
    let response = alert.runModal()
    guard response != .alertThirdButtonReturn else { return }
    reset()
    enabled = response == .alertFirstButtonReturn
    if enabled {
      terms = input.stringValue.components(separatedBy: ",")
      showPreview()
    }
  }

  func showPreview() {
    reset()
    let request = CueRequest(
      revision: 0, topic: "", recentSpeech: "The ability to bounce back…", terms: terms)
    let options = Conversation.shared.options
    let picks = Array(CuePolicy().suggestions(
      for: request, ranking: Array(terms.indices), currentRevision: 0, silence: 1
    ).prefix(options.count))
    let meanings = options.previewMeanings.filter { picks.contains($0.key) }
    display(picks, screen: NSScreen.main, size: options.size, meanings: meanings)
    if options.captions {
      showCaption("What matters is how we handle setbacks. The ability to bounce back…",
        below: nil, bilingual: !meanings.isEmpty)
    }
    preview = Task {
      do { try await Task.sleep(for: .seconds(3)) } catch { return }
      hideCaption()
      hide()
      preview = nil
    }
  }

  func update(_ speech: SpeechRecognizer, prompter: NSPanel?) {
    guard enabled, preview == nil else { return }
    guard speech.isListening, !speech.shouldDismiss, !speech.playback.isPaused else {
      reset()
      return
    }
    showCaption(speech.lastSpokenText, below: prompter)
    let screen = prompter?.screen
    let now = ProcessInfo.processInfo.systemUptime
    if speech.isSpeaking {
      presented = false
      hide()
      return
    }
    guard let lastVoice = speech.lastVoiceTime else { return }
    let elapsed = now - lastVoice
    let policy = CuePolicy()
    if elapsed >= policy.expiry {
      hide()
      return
    }
    guard !presented, elapsed >= policy.pauseThreshold else { return }
    let request = CueRequest(
      revision: 0, topic: "", recentSpeech: String(speech.lastSpokenText.suffix(200)), terms: terms)
    let picks = policy.suggestions(
      for: request, ranking: Array(terms.indices), currentRevision: 0, silence: elapsed)
    if !picks.isEmpty {
      display(picks, screen: screen)
      presented = true
    }
  }

  func reset() {
    hideCaption()
    preview?.cancel()
    preview = nil
    presented = false
    hide()
  }

  func conversationFrame(text: String, words: [String], meanings: [String: String], captionsOn: Bool, size: CGFloat) {
    guard preview == nil else { return }
    let glosses = meanings.filter { words.contains($0.key) }
    if captionsOn { showCaption(text, below: nil, bilingual: !glosses.isEmpty) } else { hideCaption() }
    if words.isEmpty {
      hide()
    } else if panel == nil {
      display(words, screen: NSScreen.main, size: size, meanings: glosses)
    }
  }

  private func hideCaption() {
    captions?.orderOut(nil)
    captions = nil
    lastCaption = nil
  }

  private func showCaption(_ text: String, below prompter: NSPanel?, bilingual: Bool = false) {
    let caption = LiveCaption(text)
    guard !caption.current.isEmpty, let screen = prompter?.screen ?? NSScreen.main else {
      hideCaption()
      return
    }
    let frame = screen.frame
    let width = min(CueLayout.textWidth, frame.width - 24)
    let top = frame.maxY - CueLayout.height(bilingual, screen: screen) - 5
    var rect = NSRect(x: frame.midX - width / 2, y: top - CueLayout.spokenHeight, width: width, height: CueLayout.spokenHeight)
    if let script = prompter?.frame, script.intersects(rect), script.height < frame.height * 0.9 {
      rect.origin.y = max(frame.minY + 6, script.minY - rect.height - 6)
    }
    let window = captions ?? makePanel(rect)
    if lastCaption != caption {
      let host = NSHostingView(rootView: LiveCaptionView(caption: caption))
      host.sizingOptions = []
      window.contentView = host
      lastCaption = caption
    }
    if window.frame != rect { window.setFrame(rect, display: true) }
    if captions == nil { window.orderFrontRegardless() }
    captions = window
  }

  private func hide() {
    panel?.orderOut(nil)
    panel = nil
  }

  private func display(_ picks: [String], screen: NSScreen?, size: CGFloat = 15, meanings: [String: String] = [:]) {
    guard !picks.isEmpty, let screen = screen ?? NSScreen.main else { return }
    let frame = screen.frame
    let left = screen.auxiliaryTopLeftArea?.maxX ?? frame.midX - 42
    let right = screen.auxiliaryTopRightArea?.minX ?? frame.midX + 42
    let gap = max(84, right - left) + 16
    let height = CueLayout.height(!meanings.isEmpty, screen: screen)
    let rect = NSRect(x: frame.minX, y: frame.maxY - height, width: frame.width, height: height)
    let window = makePanel(rect)
    let host = NSHostingView(rootView: CueStrip(terms: picks, meanings: meanings, gap: gap, size: size))
    host.sizingOptions = []
    window.contentView = host
    window.setFrame(rect, display: true)
    window.orderFrontRegardless()
    panel = window
  }

  private func makePanel(_ rect: NSRect) -> NSPanel {
    let window = NSPanel(
      contentRect: rect, styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered, defer: false)
    window.isOpaque = false
    window.backgroundColor = .clear
    window.hasShadow = false
    window.ignoresMouseEvents = true
    window.hidesOnDeactivate = false
    window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    window.level = .screenSaver
    window.sharingType = NotchSettings.shared.hideFromScreenShare ? .none : .readOnly
    return window
  }
}

private struct LiveCaptionView: View {
  let caption: LiveCaption
  var body: some View {
    HStack(spacing: 14) {
      Desk.icon("waveform", size: 24)
        .foregroundStyle(Desk.accent)
        .font(.title2)
      VStack(alignment: .leading, spacing: 1) {
        if !caption.previous.isEmpty {
          Text(caption.previous).foregroundStyle(Desk.muted).font(Desk.type(14))
        }
        Text(caption.current).foregroundStyle(Desk.ink).font(Desk.type(21, strong: true))
      }
      .lineLimit(1).truncationMode(.head)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.horizontal, 20)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(CueLayout.background, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(.white.opacity(0.1)))
  }
}
