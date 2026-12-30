import Foundation

/// Increment revision on new speech, context changes or session reset.
struct CueRequest: Sendable {
  let revision: UInt64
  let topic: String
  let recentSpeech: String
  let terms: [String]
}

/// A model can rank prepared terms while the user speaks. Return an empty ranking to abstain.
protocol CueProvider: Sendable {
  func rankedIndices(for request: CueRequest) async throws -> [Int]
}

struct CuePolicy {
  var pauseThreshold: TimeInterval = 1
  var expiry: TimeInterval = 4

  func visibleTerm(
    for request: CueRequest, index: Int?,
    currentRevision: UInt64, silence: TimeInterval
  ) -> String? {
    guard request.revision == currentRevision,
      silence >= pauseThreshold, silence < expiry,
      let index, request.terms.indices.contains(index),
      !request.recentSpeech.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else { return nil }
    let term = request.terms[index].trimmingCharacters(in: .whitespacesAndNewlines)
    guard !term.isEmpty, !request.recentSpeech.localizedCaseInsensitiveContains(term)
    else { return nil }
    return term
  }
}

extension CuePolicy {
  func suggestions(
    for request: CueRequest, ranking: [Int],
    currentRevision: UInt64, silence: TimeInterval
  ) -> [String] {
    var results: [String] = []
    for index in ranking {
      guard
        let term = visibleTerm(
          for: request, index: index,
          currentRevision: currentRevision, silence: silence),
        !results.contains(where: { $0.caseInsensitiveCompare(term) == .orderedSame })
      else { continue }
      results.append(term)
      if results.count == 4 { break }
    }
    return results
  }
}

/// Rebuild from each recognition hypothesis so corrections replace earlier words.
struct LiveCaption: Equatable {
  let previous: String
  let current: String

  init(_ hypothesis: String) {
    let words = hypothesis.suffix(240).split(whereSeparator: { $0.isWhitespace })
    var split = words.endIndex
    var count = 0
    while split > 0 {
      let size = words[split - 1].count
      if count > 0, let last = words[split - 1].last, ".!?…。！？".contains(last) { break }
      if count > 0 && count + size > 38 { break }
      count += size + 1
      split -= 1
    }
    previous = String(words[..<split].joined(separator: " ").suffix(80))
    current = words[split...].joined(separator: " ")
  }
}

/// The language used to read a cue is independent of both speech recognition
/// and the language the speaker wants to use next.
private struct MeaningLocale {
  let code: String
  let name: String
  let samples: [String: String]

  init(_ code: String, _ name: String, _ resilience: String, _ adaptability: String,
       _ resolve: String, _ grit: String, _ elasticity: String, _ recovery: String) {
    self.code = code
    self.name = name
    samples = ["resilience": resilience, "adaptability": adaptability, "resolve": resolve,
               "grit": grit, "elasticity": elasticity, "recovery": recovery]
  }

  static let supported = [
    MeaningLocale("en", "English", "recover quickly", "handle change", "stick to a goal", "keep trying", "spring back", "get better"),
    MeaningLocale("ko", "Korean", "회복력", "적응력", "결의", "끈기", "탄성", "회복"),
    MeaningLocale("ja", "Japanese", "回復力", "適応力", "決意", "粘り強さ", "弾力性", "回復"),
    MeaningLocale("zh", "Chinese", "韧性", "适应力", "决心", "毅力", "弹性", "恢复"),
    MeaningLocale("es", "Spanish", "resiliencia", "adaptabilidad", "determinación", "tenacidad", "elasticidad", "recuperación"),
    MeaningLocale("fr", "French", "résilience", "adaptabilité", "détermination", "ténacité", "élasticité", "rétablissement"),
    MeaningLocale("de", "German", "Resilienz", "Anpassungsfähigkeit", "Entschlossenheit", "Ausdauer", "Elastizität", "Erholung"),
    MeaningLocale("it", "Italian", "resilienza", "adattabilità", "determinazione", "tenacia", "elasticità", "recupero"),
    MeaningLocale("pt", "Portuguese", "resiliência", "adaptabilidade", "determinação", "persistência", "elasticidade", "recuperação"),
    MeaningLocale("hi", "Hindi", "फिर उठने की शक्ति", "अनुकूलन क्षमता", "संकल्प", "दृढ़ता", "लोच", "सुधार"),
    MeaningLocale("ar", "Arabic", "القدرة على التعافي", "التكيف", "العزم", "المثابرة", "المرونة", "التعافي"),
    MeaningLocale("vi", "Vietnamese", "sức bật", "khả năng thích nghi", "quyết tâm", "kiên trì", "độ đàn hồi", "hồi phục"),
  ]
}

struct ConversationOptions: Codable {
  var pause = 2.0
  var duration = 4.0
  var count = 4
  var size = 16.0
  var captions = true
  var thought = false
  // Read the old optional flag without resetting unrelated preferences.
  private var koreanGlosses: Bool?
  private var selectedMeaningLanguage: String?
  static let languages = MeaningLocale.supported.map(\.name)
  static let meaningLanguages = ["Off"] + languages

  static func defaultMeaningLanguage(for preferred: [String]) -> String {
    guard let first = preferred.first,
      let code = Locale(identifier: first).language.languageCode?.identifier else { return "English" }
    return MeaningLocale.supported.first { $0.code == code }?.name ?? "English"
  }
  private static let preferredMeaning = defaultMeaningLanguage(for: Locale.preferredLanguages)
  var meaningLanguage: String {
    get {
      if let selectedMeaningLanguage, Self.meaningLanguages.contains(selectedMeaningLanguage) {
        return selectedMeaningLanguage
      }
      if let koreanGlosses { return koreanGlosses ? "Korean" : "Off" }
      return Self.preferredMeaning
    }
    set {
      guard Self.meaningLanguages.contains(newValue) else { return }
      selectedMeaningLanguage = newValue
      koreanGlosses = nil
    }
  }
  var showMeanings: Bool {
    get { meaningLanguage != "Off" }
    set { if newValue != showMeanings { meaningLanguage = newValue ? Self.preferredMeaning : "Off" } }
  }
  var previewMeanings: [String: String] {
    MeaningLocale.supported.first { $0.name == meaningLanguage }?.samples ?? [:]
  }
  var vocabularyPlaceholder: String {
    let examples = previewMeanings
    guard let grit = examples["grit"], let resolve = examples["resolve"] else {
      return "Add terms separated by commas"
    }
    return "grit | \(grit), resolve | \(resolve)"
  }
  // Format examples guide the on-device model to keep both languages in one response.
  var bilingualExample: String? {
    let examples: [String: [String]] = [
      "English": ["sharing feelings", "concern for others", "awareness", "insight"],
      "Korean": ["공감", "연민", "감수성", "이해"],
      "Japanese": ["共感", "思いやり", "感受性", "理解"],
      "Chinese": ["共情", "同情", "敏感性", "理解"],
      "Spanish": ["empatía", "compasión", "sensibilidad", "comprensión"],
      "French": ["empathie", "compassion humaine", "sensibilité", "compréhension"],
      "German": ["Einfühlungsvermögen", "Mitgefühl", "Feingefühl", "Verständnis"],
      "Italian": ["empatia", "compassione", "sensibilità", "comprensione"],
      "Portuguese": ["empatia", "compaixão", "sensibilidade", "compreensão"],
      "Hindi": ["समानुभूति", "करुणा", "संवेदनशीलता", "समझ"],
      "Arabic": ["التعاطف", "الشفقة", "الحساسية", "الفهم"],
      "Vietnamese": ["đồng cảm", "lòng trắc ẩn", "nhạy cảm", "thấu hiểu"]
    ]
    guard let glosses = examples[meaningLanguage] else { return nil }
    let words = ["empathy", "compassion", "sensitivity", "understanding"]
    return "[" + zip(words, glosses).map { "\"\($0) | \($1)\"" }.joined(separator: ", ") + "]"
  }

  var meaningInstructions: String {
    guard showMeanings else { return "Output only the cue itself in each string." }
    return """
      Format each string as "term | meaning". Give a short contextual meaning in \(meaningLanguage) (1–3 words, at most 24 characters). For terms already in \(meaningLanguage), use a simple synonym or definition in \(meaningLanguage). Omit the meaning for proper names or when unsure.
      """
  }
  var echo = true
  var hold = false
  var provider = "Prepared terms"
  var models: [String: String] = [:]
  var effort = "auto"
  var summaryEffort = "auto"
  var language = "English"
  var summarize = false

  func clean(_ items: [String], speech: String, blocked: Set<String> = []) -> [String] {
    var found = Set<String>()
    var results: [String] = []
    for item in items {
      let word = item.trimmingCharacters(in: .whitespacesAndNewlines)
      let key = word.lowercased()
      guard !word.isEmpty, word.count <= (thought ? 55 : 32),
        word.split(whereSeparator: { $0.isWhitespace }).count <= (thought ? 10 : 4),
        !word.contains("\n"), !speech.localizedCaseInsensitiveContains(word),
        !blocked.contains(key), found.insert(key).inserted
      else { continue }
      results.append(word)
      if results.count >= count { break }
    }
    return results
  }
}

/// Index the imported text once per session. Only whole keywords can select an
/// excerpt. Ties follow the attachment and passage order, never dictionary order.
struct CueReferenceIndex {
  private var passages: [String] = []
  private var matches: [String: [Int]] = [:]

  // Common conversational filler shouldn't select a passage on its own.
  private static let filler: Set<String> = [
    "about", "also", "and", "are", "been", "but", "can", "could", "did", "does", "for", "from",
    "get", "had", "has", "have", "here", "how", "into", "its", "just", "know", "like", "mean",
    "more", "not", "now", "our", "out", "really", "right", "said", "say", "she", "some", "than",
    "that", "the", "their", "them", "then", "there", "these", "they", "this", "those", "too", "umm",
    "was", "well", "were", "what", "when", "where", "which", "who", "why", "will", "with", "would",
    "yeah", "you", "your",
  ]

  private static func keywords(_ text: String) -> [String] {
    text.lowercased().split { !$0.isLetter && !$0.isNumber }.compactMap {
      $0.count >= 3 && !filler.contains(String($0)) ? String($0) : nil
    }
  }

  init(_ text: String) {
    var seen = Set<String>()
    for part in text.split(whereSeparator: { $0.isNewline || ".!?。！？".contains($0) }) {
      let passage = String(part.prefix(600)).trimmingCharacters(in: .whitespacesAndNewlines)
      guard !passage.isEmpty, seen.insert(passage).inserted else { continue }
      for word in Set(Self.keywords(passage)) {
        matches[word, default: []].append(passages.count)
      }
      passages.append(passage)
    }
  }

  func excerpts(for recent: String) -> String {
    var scores = [Int: Int]()
    for word in Set(Self.keywords(recent).suffix(28)) {
      for index in matches[word] ?? [] { scores[index, default: 0] += 1 }
    }
    return scores.sorted { a, b in
      a.value == b.value ? a.key < b.key : a.value > b.value
    }.prefix(3).map { passages[$0.key] }.joined(separator: "\n")
  }
}

struct SpeechHistory {
  var segments: [String] = []
  var partial = ""
  var text: String { (segments + [partial]).filter { !$0.isEmpty }.joined(separator: "\n") }
  mutating func accept(_ value: String) {
    if value.isEmpty && !partial.isEmpty { segments.append(partial) }
    partial = value
  }
}

/// Keep glosses out of transcript matching, repeat suppression and exports.
struct CueBatch {
  var terms: [String] = []
  var meanings: [String: String] = [:]

  init(_ items: [String] = [], meaningLanguage: String = "Korean") {
    for item in items {
      let parts = item.components(separatedBy: "|")
      let word = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
      guard !word.isEmpty else { continue }
      terms.append(word)
      guard parts.count == 2, meaningLanguage != "Off" else { continue }
      let gloss = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
      guard !gloss.isEmpty, gloss.count <= 40, gloss.caseInsensitiveCompare(word) != .orderedSame,
        !gloss.contains(where: { $0.isNewline }), gloss.contains(where: { $0.isLetter }),
        Self.matchesScript(gloss, language: meaningLanguage)
      else { continue }
      if meanings[word] == nil { meanings[word] = gloss }
    }
  }

  // Script checks catch obvious mismatches without trying to classify a single word.
  private static func matchesScript(_ gloss: String, language: String) -> Bool {
    let script: String
    switch language {
    case "Korean": script = #"[\p{Hangul}]"#
    case "Chinese": script = #"[\p{Han}]"#
    case "Japanese": script = #"[\p{Han}\p{Katakana}\p{Hiragana}]"#
    case "Hindi": script = #"[\p{Devanagari}]"#
    case "Arabic": script = #"[\p{Arabic}]"#
    default: script = #"[\p{Latin}]"#
    }
    return gloss.range(of: script, options: .regularExpression) != nil
  }
}
