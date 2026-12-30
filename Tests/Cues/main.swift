import Foundation

let request = CueRequest(revision: 7, topic: "Adaptability",
                         recentSpeech: "The ability to bounce back…",
                         terms: ["resilience", "Ability", "  "])
func cue(_ index: Int?, _ silence: TimeInterval, revision: UInt64 = 7) -> String? {
    CuePolicy().visibleTerm(for: request, index: index,
                            currentRevision: revision, silence: silence)
}
precondition(cue(0, 1) == "resilience")
precondition(cue(0, 0.9) == nil)
precondition(cue(0, 4) == nil)
precondition(cue(0, 1, revision: 8) == nil)
for index in [1, 2, -1, 3, nil] { precondition(cue(index, 1) == nil) }
print("Cue policy checks passed")

let group = CueRequest(revision: 8, topic: "Adaptability", recentSpeech: request.recentSpeech,
                       terms: ["resolve", "resilience", "ability", "RESILIENCE", "adaptability", "grit", "extra"])
let policy = CuePolicy()
let ranking = [1, 2, 3, 4, 0, 5, 6]
precondition(policy.suggestions(for: group, ranking: ranking, currentRevision: 8, silence: 1)
             == ["resilience", "adaptability", "resolve", "grit"])
precondition(policy.suggestions(for: group, ranking: ranking, currentRevision: 9, silence: 1).isEmpty)
precondition(policy.suggestions(for: group, ranking: ranking, currentRevision: 8, silence: 0).isEmpty)
precondition(policy.suggestions(for: group, ranking: ranking, currentRevision: 8, silence: 4).isEmpty)
print("Ranked four-cue checks passed")

let caption = LiveCaption("What matters is how we handle setbacks. The ability to bounce back…")
precondition(caption.previous == "What matters is how we handle setbacks.")
precondition(caption.current == "The ability to bounce back…")
precondition(LiveCaption("   ").current.isEmpty)
precondition(LiveCaption("다시   일어서는 힘").current == "다시 일어서는 힘")
precondition(LiveCaption("I said hello").current == "I said hello")
print("Live caption checks passed")

var options = ConversationOptions()
precondition(options.count == 4 && options.pause == 2 && !options.thought)
let choices = ["resilience","Resilience","bounce back","grit","tell a story about change"]
precondition(options.clean(choices,speech:"bounce back") == ["resilience","grit"])
options.thought = true
precondition(options.clean(choices,speech:"bounce back",blocked:["grit"]) == ["resilience","tell a story about change"])
options.count = 1
precondition(options.clean(choices,speech:"") == ["resilience"])
let references = "Travel budgets are limited. Robotics research leads the field."
precondition(CueReferenceIndex(references).excerpts(for: "robotics").contains("research"))
precondition(CueReferenceIndex(references).excerpts(for: "new concert").isEmpty)
var history = SpeechHistory()
["one","one two","", "세 번째"].forEach { history.accept($0) }
precondition(history.text == "one two\n세 번째")
print("Conversation options, history and context checks passed")

let bilingual = CueBatch([" resilience | 회복탄력성 ", "grit|끈기", "CamWhisper", " | 뜻", "resolve | invalid", "grit | 투지"])
precondition(bilingual.terms == ["resilience", "grit", "CamWhisper", "resolve", "grit"])
precondition(bilingual.meanings == ["resilience": "회복탄력성", "grit": "끈기"])
precondition(ConversationOptions().clean(bilingual.terms, speech: "grit") == ["resilience", "CamWhisper", "resolve"])
let encoded = try JSONEncoder().encode(ConversationOptions())
var decoded = try JSONDecoder().decode(ConversationOptions.self, from: encoded)
precondition(decoded.showMeanings)
decoded.showMeanings = false
let restored = try JSONDecoder().decode(ConversationOptions.self, from: JSONEncoder().encode(decoded))
precondition(!restored.showMeanings)
print("Bilingual cue and preference checks passed")

precondition(ConversationOptions.defaultMeaningLanguage(for: ["ko-KR"]) == "Korean")
precondition(ConversationOptions.defaultMeaningLanguage(for: ["ja-JP"]) == "Japanese")
precondition(ConversationOptions.defaultMeaningLanguage(for: ["zh-Hant-TW"]) == "Chinese")
precondition(ConversationOptions.defaultMeaningLanguage(for: ["sv-SE"]) == "English")
precondition(ConversationOptions.defaultMeaningLanguage(for: []) == "English")
precondition(ConversationOptions().language == "English")

// Emulate the preference blob a previous build wrote before the language picker.
for enabled in [true, false] {
  var legacy = try JSONSerialization.jsonObject(with: encoded) as! [String: Any]
  legacy["koreanGlosses"] = enabled
  legacy["language"] = "Match speech"
  legacy["pause"] = 3.5
  let saved = try JSONSerialization.data(withJSONObject: legacy)
  var migrated = try JSONDecoder().decode(ConversationOptions.self, from: saved)
  precondition(migrated.meaningLanguage == (enabled ? "Korean" : "Off"))
  precondition(migrated.pause == 3.5 && migrated.language == "Match speech")
  migrated.meaningLanguage = "French"
  let resaved = try JSONDecoder().decode(ConversationOptions.self, from: JSONEncoder().encode(migrated))
  precondition(resaved.meaningLanguage == "French" && resaved.pause == 3.5)
}
var multilingual = ConversationOptions()
for language in ConversationOptions.languages {
  multilingual.meaningLanguage = language
  let samples = multilingual.previewMeanings
  precondition(multilingual.showMeanings && samples.count == 6)
  precondition(multilingual.meaningInstructions.contains(language))
  let labels = samples.map { "\($0.key) | \($0.value)" }
  let batch = CueBatch(labels, meaningLanguage: language)
  precondition(batch.meanings == samples)
  precondition(multilingual.vocabularyPlaceholder.contains(samples["grit"]!))
}
multilingual.meaningLanguage = "Off"
precondition(multilingual.previewMeanings.isEmpty && !multilingual.showMeanings)
precondition(!multilingual.vocabularyPlaceholder.contains("|"))
let disabled = CueBatch(["resilience | 회복력"], meaningLanguage: "Off")
precondition(disabled.terms == ["resilience"] && disabled.meanings.isEmpty)
let spanish = CueBatch(["grit | tenacidad", "resolve | 결의", "time | time", "up | --"], meaningLanguage: "Spanish")
precondition(spanish.meanings == ["grit": "tenacidad"])
let japanese = CueBatch(["elasticity | 弾力性", "recovery | もどる"], meaningLanguage: "Japanese")
precondition(japanese.meanings == ["elasticity": "弾力性", "recovery": "もどる"])
print("Meaning language, prepared terms and preference migration checks passed")
for language in ConversationOptions.meaningLanguages {
  multilingual.meaningLanguage = language
  guard let example = multilingual.bilingualExample else {
    precondition(language == "Off")
    continue
  }
  let list = try JSONDecoder().decode([String].self, from: Data(example.utf8))
  precondition(CueBatch(list, meaningLanguage: language).meanings.count == 4)
}
print("All localized model format examples passed")

// Keyword overlap selects attachment excerpts, never the final cue itself.
let docs = CueReferenceIndex("""
  The other team's private launch schedule.
  A launch checklist.
  A failed launch.
  A failed launch.
  Fourth launch note.
  An unrelated cartography report.
  """)
precondition(docs.excerpts(for: "the and for that you know").isEmpty)
precondition(docs.excerpts(for: "art").isEmpty)
precondition(docs.excerpts(for: "FAILED launch launch") ==
  "A failed launch\nThe other team's private launch schedule\nA launch checklist")
let limited = CueReferenceIndex("budget " + String(repeating: "z", count: 700) + " afterlimit")
precondition(limited.excerpts(for: "budget").count == 600)
precondition(limited.excerpts(for: "afterlimit").isEmpty)
precondition(limited.excerpts(for: "budget " + String(repeating: "cloud ", count: 28)).isEmpty)
precondition(CueReferenceIndex("élasticité").excerpts(for: "ÉLASTICITÉ") == "élasticité")
let sampleRank = ["resilience", "recovery", "bounce back", "adaptability"]
let phrase = "The ability to bounce back…"
precondition(ConversationOptions().clean(sampleRank, speech: phrase) == ["resilience", "recovery", "adaptability"])
precondition(ConversationOptions().clean(sampleRank, speech: phrase, blocked: ["recovery"]) == ["resilience", "adaptability"])
print("Attachment and example cue selection checks passed")
