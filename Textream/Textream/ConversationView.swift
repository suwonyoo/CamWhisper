import SwiftUI
import UniformTypeIdentifiers

struct ConversationRoot: View {
  @State private var c = Conversation.shared
  @State private var settings = false
  @State private var settingsPage = 0
  @State private var about = false
  @State private var script = TextreamService.shared.launchedExternally
  @State private var source = NotchSettings.shared
  @State private var confirm = false
  @State private var tab = 0
  @State private var activeDrop = false
  @State private var choosingMeaning = false

  private var language: String {
    let locale = Locale(identifier: source.speechLocale)
    let english = Locale(identifier: "en")
    let code = locale.language.languageCode?.identifier ?? source.speechLocale
    let name = english.localizedString(forLanguageCode: code) ?? source.speechLocale
    return locale.region.map { "\(name) (\($0.identifier))" } ?? name
  }

  private var speechNotice: String {
    source.speechEngine == .apple
      ? "Apple Speech may process audio remotely."
      : "Speech recognition runs on this Mac."
  }

  private var contextNotice: String {
    switch c.provider {
    case .manual:
      return c.vocabulary.isEmpty ? "Captions only. Add terms to see cues." : "Cues use your prepared terms."
    case .device: return "Apple Intelligence generates cues on this Mac."
    case .local: return "Ollama may send text to a cloud model."
    default: return "Text and notes go to " + c.provider.rawValue + "."
    }
  }

  private var confirmationMessage: String {
    let destination = c.provider == .local
      ? "Ollama receives text on this Mac and may forward it to a cloud model."
      : "Your provider may charge for requests."
    let review = c.options.summarize
      ? "Automatic review also sends the last 32,000 transcript characters when you finish."
      : "Review sends your transcript only if requested."
    return """
      While you speak, CamWhisper sends recent transcript text, notes, vocabulary and matching document excerpts to \(c.provider.rawValue), even before a cue appears.

      \(destination) \(review)

      \(speechNotice)
      """
  }

  var body: some View {
    VStack(spacing: 0) {
      if script {
        Button("Back to conversation", systemImage: "arrow.left") {
          if !TextreamService.shared.overlayController.isShowing { script = false }
        }
        .buttonStyle(.plain).padding(.vertical, 12)
        ContentView()
      } else {
        dashboard
      }
    }
    .onReceive(NotificationCenter.default.publisher(for: .startPrompter)) { _ in
      if !script && c.phase == .setup && !settings && !about {
        c.start()
      }
    }
    .onReceive(NotificationCenter.default.publisher(for: .openSettings)) { _ in
      if !script && c.phase == .setup { settings = true }
    }
    .onReceive(NotificationCenter.default.publisher(for: .openAbout)) { _ in
      if !script { about = true }
    }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification))
    { _ in c.hold(false) }
    .sheet(isPresented: $settings) { ConversationSettings(c: c, section: $settingsPage) }
    .sheet(isPresented: $about) { AboutView() }
    .alert("Send context to " + c.provider.rawValue + "?", isPresented: $c.privacyNotice,
           presenting: c.provider) { provider in
      Button("Cancel", role: .cancel) {}
      Button("Start session") { c.start(consentingTo: provider) }
    } message: { _ in
      Text(confirmationMessage)
    }
    .alert("Discard this session?", isPresented: $confirm) {
      Button("Cancel", role: .cancel) {}
      Button("Discard", role: .destructive) {
        c.discard()
        tab = 0
      }
    } message: {
      Text("Export a copy first if you want to keep the transcript.")
    }
  }

  private func show(_ section: Int) {
    settingsPage = section
    settings = true
  }
  private var dashboard: some View {
    VStack(spacing: 0) {
      HStack(spacing: 8) {
        WhisperMark().frame(width: 26, height: 26)
        Text("CamWhisper").font(Desk.type(17, strong: true))
        Spacer()
        if c.phase == .setup {
          Button {
            script = true
          } label: {
            HStack {
              Desk.icon("text--long-paragraph")
              Text("Prompter")
            }
          }
          Desk.rule.frame(width: 1, height: 16)
          Button {
            CameraCues.shared.showPreview()
          } label: {
            Desk.icon("view", size: 20)
          }
          .accessibilityLabel("Preview camera cues").help("Preview camera cues  ⇧⌘K")
          Button {
            show(0)
          } label: {
            Desk.icon("settings", size: 20)
          }
          .accessibilityLabel("Settings").help("Settings  ⌘,")
        } else {
          Text(String(format: "%02d:%02d", c.elapsed / 60, c.elapsed % 60)).monospacedDigit()
            .foregroundStyle(Desk.muted)
        }
      }.padding(.leading, 24).padding(.trailing, 16).frame(height: 56).buttonStyle(DeskAction())
      Desk.line
      switch c.phase {
      case .setup: setup
      case .live: live
      case .review: review
      }
      if !c.issue.isEmpty {
        HStack {
          Text(c.issue).lineLimit(2)
          Spacer()
          Button("Dismiss") { c.issue = "" }
        }
        .font(Desk.type(12)).padding(12).foregroundStyle(.orange)
      }
    }.frame(width: 760, height: 504).font(Desk.type()).foregroundStyle(Desk.ink)
      .background(Desk.paper).preferredColorScheme(.dark).tint(Desk.accent)
  }

  private func row(_ icon: String, _ title: String, _ value: String) -> some View
  {
    HStack(spacing: 12) {
      Group {
        if icon == "meaning" {
          Image(systemName: "character.book.closed").font(.system(size: 16))
            .frame(width: 19, height: 19)
        } else { Desk.icon(icon, size: 19) }
      }.foregroundStyle(Desk.muted)
      VStack(alignment: .leading, spacing: 1) {
        Text(title).font(Desk.type(12)).foregroundStyle(Desk.muted)
        Text(value).font(Desk.type(14, strong: true)).foregroundStyle(Desk.ink).lineLimit(1).minimumScaleFactor(0.8)
      }
      Spacer(minLength: 4)
      Desk.icon("chevron--down").rotationEffect(.degrees(icon == "meaning" ? 0 : -90))
        .foregroundStyle(Desk.quiet)
    }.frame(height: 56).contentShape(Rectangle())
  }

  private func control(_ icon: String, _ title: String, _ value: String, section: Int) -> some View {
    Button { show(section) } label: {
      row(icon, title, value)
    }.buttonStyle(DeskAction())
  }

  private var meaningMenu: some View {
    Button {
      choosingMeaning = true
    } label: {
      row("meaning", "Meaning language", c.options.meaningLanguage)
    }
    .buttonStyle(DeskAction())
    .help("Choose the language for meanings below suggestions")
    .popover(isPresented: $choosingMeaning, arrowEdge: .trailing) {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(ConversationOptions.meaningLanguages, id: \.self) { language in
          let selected = language == c.options.meaningLanguage
          Button {
            c.options.meaningLanguage = language
            choosingMeaning = false
          } label: {
            HStack(spacing: 8) {
              Image(systemName: "checkmark").font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Desk.accent).opacity(selected ? 1 : 0)
              Text(language).foregroundStyle(selected ? Desk.accent : Desk.ink)
              Spacer()
            }.contentShape(Rectangle())
          }.buttonStyle(DeskAction()).accessibilityAddTraits(selected ? .isSelected : [])
          if language == "Off" { Desk.line.padding(.vertical, 4) }
        }
      }.padding(8).frame(width: 186).background(Desk.layer)
    }
  }

  private var setup: some View {
    VStack(spacing: 0) {
      HStack(spacing: 0) {
        VStack(alignment: .leading, spacing: 0) {
          HStack {
            Text("Session notes").font(Desk.type(19, strong: true))
            Spacer()
            Button {
              attach()
            } label: {
              HStack {
                Desk.icon("attachment")
                Text(c.importing ? "Reading…" : "Attach")
              }
            }
            .buttonStyle(DeskAction()).disabled(c.importing).help(
              "PDF, DOCX, Markdown or plain text")
          }.padding(.leading, 24).padding(.trailing, 16).padding(.top, 16)
          ZStack(alignment: .topLeading) {
            if c.topic.isEmpty {
              Text("What are you talking about? Add notes or drop a file.").foregroundStyle(Desk.quiet).padding(
                .leading, 5
              ).allowsHitTesting(false)
            }
            TextEditor(text: $c.topic).scrollContentBackground(.hidden).accessibilityLabel(
              "Session notes")
          }.font(Desk.type(16)).lineSpacing(5).padding(.horizontal, 19).padding(.vertical, 16)
          if !c.documents.isEmpty {
            ScrollView(.horizontal) {
              HStack(spacing: 16) {
                ForEach(c.documents.keys.sorted(), id: \.self) { name in
                  Button {
                    c.documents.removeValue(forKey: name)
                  } label: {
                    HStack {
                      Desk.icon("document")
                      Text(name).lineLimit(1)
                      Desk.icon("close")
                    }
                  }.help("Remove " + name).buttonStyle(DeskAction())
                }
              }
            }.frame(height: 40).padding(.horizontal, 16)
          }
          Desk.line.padding(.horizontal, 24)
          VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
              Text("Vocabulary").font(Desk.type(14, strong: true))
              if c.provider != .manual {
                Text("Optional").font(Desk.type(12)).foregroundStyle(Desk.quiet)
              }
            }
            TextField(
              "", text: $c.vocabulary,
              prompt: Text(c.provider == .manual ? c.options.vocabularyPlaceholder : "Add names or terms, separated by commas").foregroundColor(Desk.quiet)
            )
            .textFieldStyle(.plain).accessibilityLabel("Vocabulary")
          }.padding(24)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
          .overlay { if activeDrop { Rectangle().strokeBorder(Desk.accent) } }
          .dropDestination(for: URL.self) { urls, _ in
            Task { await c.attach(urls) }
            return true
          } isTargeted: {
            activeDrop = $0
          }
        Desk.rule.frame(width: 1)
        VStack(alignment: .leading, spacing: 0) {
          control(
            "idea", "Suggestions", c.provider == .manual ? "Prepared terms" : c.provider.rawValue,
            section: 0)
          Desk.line.padding(.leading, 39).padding(.trailing, 8)
          control("language", "Spoken language", language, section: 2)
          Desk.line.padding(.leading, 39).padding(.trailing, 8)
          meaningMenu
          Desk.line.padding(.leading, 39).padding(.trailing, 8)
          control(
            "microphone", "Microphone",
            c.options.hold ? "Hold to talk" : (c.options.echo ? "Echo reduction" : "Continuous"),
            section: 2)
          Desk.line.padding(.leading, 39).padding(.trailing, 8)
          control(
            "time", "Pause before cues", String(format: "%.1f seconds", c.options.pause), section: 1
          )
          Desk.line.padding(.leading, 39).padding(.trailing, 8)
          control(
            "view", "Camera overlay",
            "\(c.options.count) cue\(c.options.count == 1 ? "" : "s")"
              + (c.options.captions ? " + captions" : ""), section: 1)
        }.padding(.horizontal, 16).frame(width: 264).frame(maxHeight: .infinity).background(
          Desk.layer)
      }
      Desk.line
      HStack(spacing: 9) {
        Image(systemName: "info.circle").foregroundStyle(Desk.muted).font(.system(size: 12))
        VStack(alignment: .leading, spacing: 2) {
          Text(speechNotice)
          Text(contextNotice)
        }
        .font(Desk.type(12)).foregroundStyle(Desk.muted)
        Spacer()
        Button {
          c.start()
        } label: {
          HStack(spacing: 24) {
            Text("Start session")
            Text("⌘↩").font(.system(size: 12, weight: .medium)).opacity(0.72)
          }
        }.buttonStyle(DeskAction(primary: true)).disabled(c.importing)
      }.padding(.horizontal, 24).frame(height: 72)
    }
  }
  private func attach() {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = ["txt", "pdf", "md", "docx"].compactMap {
      UTType(filenameExtension: $0)
    }
    panel.allowsMultipleSelection = true
    if panel.runModal() == .OK { Task { await c.attach(panel.urls) } }
  }
  private var live: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 12) {
        Desk.icon("waveform", size: 20).foregroundStyle(Desk.accent)
        Text(
          c.paused
            ? "Paused"
            : c.speech.isListening
              ? "Listening" : c.speech.isStarting ? "Starting microphone…" : "Ready"
        ).font(Desk.type(16, strong: true))
        Spacer()
        if c.options.echo && c.speech.isListening {
          Text(c.speech.echoActive ? "Echo reduction on" : "Echo reduction unavailable")
            .foregroundStyle(Desk.muted)
        }
      }.padding(24)
      Text(
        c.history.text.isEmpty ? "Your words will appear here." : String(c.history.text.suffix(580))
      )
      .font(Desk.type(20)).lineSpacing(8).lineLimit(8).truncationMode(.head)
      .foregroundStyle(c.history.text.isEmpty ? Desk.quiet : Desk.ink)
      .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 24)
      Spacer(minLength: 8)
      if !c.providerStatus.isEmpty {
        Text(c.providerStatus).foregroundStyle(.orange).lineLimit(2).padding(.horizontal, 24)
      }
      if c.options.hold {
        Text(c.holding ? "Release to mute" : "Hold here or press and hold Space to speak")
          .frame(maxWidth: .infinity).frame(height: 40).background(
            c.holding ? Desk.hover : Desk.layer
          )
          .gesture(
            DragGesture(minimumDistance: 0).onChanged { _ in c.hold(true) }.onEnded { _ in
              c.hold(false)
            }
          )
          .disabled(c.paused)
      }
      Desk.line
      HStack(spacing: 16) {
        Button {
          c.suggestNow()
        } label: {
          HStack {
            Desk.icon("idea")
            Text("Suggest now")
          }
        }.help("Suggest now  ⇧⌘J")
        Button {
          c.togglePause()
        } label: {
          HStack {
            Desk.icon(c.paused ? "play" : "pause")
            Text(c.paused ? "Resume" : "Pause")
          }
        }
        Spacer()
        Button {
          c.finish()
        } label: {
          HStack {
            Desk.icon("stop")
            Text("End session")
          }
        }.buttonStyle(DeskAction(primary: true))
      }.buttonStyle(DeskAction()).padding(.horizontal, 24).frame(height: 72)
    }
  }

  private var review: some View {
    VStack(alignment: .leading, spacing: 0) {
      DeskTabs(titles: ["Summary", "Transcript", "Insights"], selection: $tab).padding(
        .horizontal, 24)
      Desk.line
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          if tab == 0 {
            if c.analyzing {
              ProgressView("Preparing your review…")
            } else if !c.summary.isEmpty {
              Text(c.summary)
            } else {
              Text(String(c.history.text.prefix(320))).foregroundStyle(Desk.muted)
              if c.provider != .manual && !c.history.text.isEmpty {
                Button("Send transcript to \(c.provider.rawValue) for review") { c.analyze() }
                Text(c.provider == .device
                  ? "Uses the last 3,000 characters on this Mac."
                  : "Uses the last 32,000 characters.").font(Desk.type(12))
              } else {
                Text("Connect a model before your next session to generate a summary.")
              }
            }
          } else if tab == 1 {
            Text(c.history.text.isEmpty ? "No speech recognized." : c.history.text)
          } else {
            ForEach(
              Array(
                zip(
                  ["Pauses", "Suggestions", "Matches in transcript"],
                  [c.pauses, c.shown.count, c.estimatedUsed.count])), id: \.0
            ) { pair in
              HStack {
                Text(pair.0)
                Spacer()
                Text(String(pair.1)).monospacedDigit()
              }
              Desk.line
            }
            Text(c.shown.joined(separator: ", ")).foregroundStyle(Desk.accent)
            Text("Matches include terms spoken before the suggestion appeared.").font(Desk.type(12))
              .foregroundStyle(Desk.muted)
          }
        }.font(Desk.type(16)).lineSpacing(6).frame(maxWidth: .infinity, alignment: .leading)
          .textSelection(.enabled).padding(24)
      }
      Desk.line
      HStack {
        Button {
          c.export()
        } label: {
          HStack {
            Desk.icon("export")
            Text("Export")
          }
        }.buttonStyle(DeskAction())
        Spacer()
        Button {
          confirm = true
        } label: {
          HStack {
            Text("New session")
            Desk.icon("add")
          }
        }.buttonStyle(DeskAction(primary: true))
      }.padding(.horizontal, 24).frame(height: 72)
    }
  }
}

private struct ConversationSettings: View {
  @Bindable var c: Conversation
  @Bindable var source = NotchSettings.shared
  @Environment(\.dismiss) private var dismiss
  @Binding var section: Int
  @State private var key = ""
  @State private var models: [String] = []
  @State private var message = ""
  @State private var busy = false
  @State private var work: Task<Void, Never>?

  private func connect(signIn: Bool) {
    busy = true
    message = signIn ? "Finish sign-in in your browser." : "Checking connection…"
    work = Task {
      defer { busy = false }
      do {
        if signIn { try await PartnerLogin.shared.login() }
        if !key.isEmpty && (c.provider == .claude || c.provider == .openAI) {
          try SessionVault.save(
            key.trimmingCharacters(in: .whitespacesAndNewlines), c.options.provider)
          key = ""
        }
        let list = try await c.client().available()
        try Task.checkCancellation()
        models = list
        if !models.contains(c.model) { c.options.models[c.options.provider] = list.first }
        message = "Connected · \(models.count) models"
      } catch { message = error.localizedDescription }
    }
  }
  private func effort(_ title: String, _ value: Binding<String>) -> some View {
    Picker(title, selection: value) {
      ForEach(["auto", "low", "medium", "high"], id: \.self) { Text($0.capitalized).tag($0) }
    }
  }
  private var ai: some View {
    Group {
      Section("Connection") {
        Picker("Provider", selection: $c.options.provider) {
          ForEach(Brain.allCases, id: \.rawValue) { Text($0.rawValue).tag($0.rawValue) }
        }.disabled(busy).onChange(of: c.options.provider) { _, _ in
          models = []
          message = ""
          key = ""
          c.options.effort = "auto"
          c.options.summaryEffort = "auto"
        }
        if c.provider == .manual {
          Text("Enter term | meaning pairs in Vocabulary. No model or automatic translation is used.").foregroundStyle(.secondary)
        } else if c.provider == .device {
          Text(Brain.deviceReady ? "Ready on this Mac. No account needed." :
            "Requires Apple Intelligence enabled on a compatible Mac with macOS 26 or later.")
            .foregroundStyle(.secondary)
        } else {
          if c.provider == .openAI || c.provider == .claude {
            SecureField("API key", text: $key, prompt: Text("Stored in Keychain"))
          }
          HStack {
            if busy {
              ProgressView().controlSize(.small)
              Button("Cancel") { work?.cancel() }
            } else {
              if c.provider == .chat { Button("Sign in with ChatGPT") { connect(signIn: true) } }
              Button(c.provider == .local ? "Find Ollama models" : "Load models") {
                connect(signIn: false)
              }
              Spacer()
              if c.provider.remote {
                Button("Forget credentials") {
                  do {
                    try SessionVault.save("", c.options.provider)
                    c.options.models[c.options.provider] = nil
                    key = ""
                    models = []
                    message = "Removed from this Mac."
                  } catch { message = error.localizedDescription }
                }
              }
            }
          }
          if !message.isEmpty { Text(message).font(.caption).textSelection(.enabled) }
        }
      }
      if c.provider != .manual {
        Section("Generation") {
          let selection = Binding(
            get: { c.model }, set: { c.options.models[c.options.provider] = $0 })
          if c.provider == .device {
            Text("On-device review uses the last 3,000 characters.").font(.caption)
          } else if models.isEmpty {
            TextField("Model ID", text: selection)
          } else {
            Picker("Model", selection: selection) {
              ForEach(models, id: \.self) { Text($0).tag($0) }
            }
          }
          if c.provider.remote {
            effort("Cue effort", $c.options.effort)
            effort("Review effort", $c.options.summaryEffort)
            Text("Use Auto for models without effort controls.").font(.caption).foregroundStyle(
              .secondary)
          }
          Toggle("Summarize automatically when I finish", isOn: $c.options.summarize)
        }
      }
    }
  }
  private var suggestions: some View {
    Group {
      Section("Suggestions") {
        Text("Words & short phrases").font(.headline)
        Toggle("Include a brief thought prompt", isOn: $c.options.thought)
        Picker("Suggestion language", selection: $c.options.language) {
          ForEach(["Match speech"] + ConversationOptions.languages, id: \.self) { Text($0).tag($0) }
        }
        Picker("Meaning language", selection: $c.options.meaningLanguage) {
          ForEach(ConversationOptions.meaningLanguages, id: \.self) { Text($0).tag($0) }
        }
        Stepper(
          "Pause before showing · \(String(format:"%.1f",c.options.pause)) s",
          value: $c.options.pause, in: 0.5...5, step: 0.5)
        Stepper("Show for \(Int(c.options.duration)) s", value: $c.options.duration, in: 1...10)
        Stepper("Up to \(c.options.count) cues", value: $c.options.count, in: 1...4)
      }
      Section("Camera") {
        Toggle("Live captions", isOn: $c.options.captions)
        Slider(value: $c.options.size, in: 12...19, step: 1) {
          Text("Cue size · \(Int(c.options.size)) pt")
        }
        Toggle("Request screen sharing exclusion", isOn: $source.hideFromScreenShare)
        Button("Preview layout") { CameraCues.shared.showPreview() }
      }
    }
  }
  private var audio: some View {
    Group {
      Section("Recognition") {
        Picker("Speech engine", selection: $source.speechEngine) {
          ForEach(SpeechEngine.allCases) { Text($0.label).tag($0) }
        }
        if source.speechEngine == .local {
          LocalModelSettingsSection(settings: source)
        } else {
          Text("Apple may process microphone audio remotely.").font(.caption)
        }
        Picker("Spoken language", selection: $source.speechLocale) {
          ForEach(
            SpeechLocaleSupport.supportedLocales.sorted(by: { $0.identifier < $1.identifier }),
            id: \.identifier
          ) {
            Text(Locale(identifier: "en").localizedString(forIdentifier: $0.identifier) ?? $0.identifier).tag(
              $0.identifier)
          }
        }
      }
      Section("Your voice") {
        Toggle("Reduce speaker echo", isOn: $c.options.echo)
        Picker("Microphone", selection: $source.selectedMicUID) {
          Text("System default").tag("")
          ForEach(AudioInputDevice.allInputDevices()) { Text($0.name).tag($0.uid) }
        }.disabled(c.options.echo)
        Toggle("Hold Space to talk", isOn: $c.options.hold)
        Text(
          "Echo reduction uses the system input. It can reduce call playback but cannot identify a speaker. For shared rooms, use a headset and hold Space in CamWhisper. Release to mute."
        ).font(.caption).foregroundStyle(.secondary)
      }
    }
  }
  var body: some View {
    VStack(spacing: 12) {
      HStack {
        Text("Settings").font(Desk.type(20, strong: true))
        Spacer()
        Button("Done") { dismiss() }.buttonStyle(DeskAction(primary: true)).keyboardShortcut(.defaultAction)
      }
      DeskTabs(titles: ["AI models", "Suggestions", "Speech"], selection: $section)
      Desk.line
      Form {
        switch section {
        case 0: ai
        case 1: suggestions
        default: audio
        }
      }.formStyle(.grouped).scrollContentBackground(.hidden)
    }.padding(24).frame(width: 600, height: 580).font(Desk.type()).background(Desk.paper)
      .preferredColorScheme(.dark).tint(Desk.accent).onDisappear { work?.cancel() }
  }
}
