import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

enum Brain: String, CaseIterable {
  case manual = "Prepared terms"
  case chat = "ChatGPT"
  case openAI = "OpenAI API"
  case claude = "Claude"
  case local = "Ollama"
  case device = "Apple Intelligence"

  static var deviceReady: Bool {
    #if canImport(FoundationModels)
    if #available(macOS 26.0, *) { return SystemLanguageModel.default.isAvailable }
    #endif
    return false
  }
  var remote: Bool { self != .manual && self != .local && self != .device }
  // Ollama is contacted over loopback but a configured model can run elsewhere.
  // Keep its disclosure separate from cloud credentials and provider controls.
  var sendsContextToServer: Bool { remote || self == .local }
  var reviewLimit: Int { self == .device ? 3_000 : 32_000 }

  var base: String {
    switch self {
    case .local: return "http://127.0.0.1:11434/api/"
    case .claude: return "https://api.anthropic.com/v1/"
    default: return "https://api.openai.com/v1/"
    }
  }
}

/// AI and sign-in requests may contain transcripts, file excerpts or credentials.
/// Reject redirects so a response cannot change the destination of a request.
private final class PrivateTransportDelegate: NSObject, URLSessionTaskDelegate {
  nonisolated func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping @Sendable (URLRequest?) -> Void
  ) {
    completionHandler(nil)
  }
}

@MainActor enum PrivateTransport {
  static let session: URLSession = {
    let config = URLSessionConfiguration.ephemeral
    config.requestCachePolicy = .reloadIgnoringLocalCacheData
    config.urlCache = nil
    config.httpShouldSetCookies = false
    config.httpCookieStorage = nil
    config.urlCredentialStorage = nil
    return URLSession(configuration: config, delegate: PrivateTransportDelegate(), delegateQueue: nil)
  }()
}

@MainActor struct ConversationAI {
  let provider: Brain
  let model: String
  let effort: String

  func request(_ path: String, body: [String: Any]? = nil) async throws -> Data {
    guard provider.sendsContextToServer else { throw SessionIssue("No network provider selected.") }
    var r = URLRequest(url: URL(string: provider.base + path)!, timeoutInterval: 45)
    r.setValue("no-store", forHTTPHeaderField: "Cache-Control")
    if provider.remote {
      let token: String?
      if provider == .chat {
        token = try await PartnerLogin.shared.access()
      } else {
        token = SessionVault.read(provider.rawValue)
      }
      guard let token, !token.isEmpty else {
        throw SessionIssue("Connect \(provider.rawValue) in Settings.")
      }
      if provider == .claude {
        r.setValue(token, forHTTPHeaderField: "x-api-key")
        r.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
      } else {
        r.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
      }
    }
    if let body {
      r.httpMethod = "POST"
      r.setValue("application/json", forHTTPHeaderField: "Content-Type")
      r.httpBody = try JSONSerialization.data(withJSONObject: body)
    }
    try Task.checkCancellation()
    let (data, response) = try await PrivateTransport.session.data(for: r)
    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
    guard (200..<300).contains(status) else {
      throw SessionIssue(
        "\(provider.rawValue) returned \(status). Check access, model, effort and quota.")
    }
    return data
  }

  func available() async throws -> [String] {
    let data = try await request(provider == .local ? "tags" : "models")
    let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    let all = obj?[provider == .local ? "models" : "data"] as? [[String: Any]] ?? []
    let models = all.compactMap { $0[provider == .local ? "name" : "id"] as? String }.filter { id in
      if provider == .local || provider == .claude { return true }
      return (id.hasPrefix("gpt-") || id.hasPrefix("o"))
        && !["audio", "image", "realtime", "transcribe", "tts", "search", "embedding"].contains(
          where: id.contains)
    }.sorted(by: >)
    guard !models.isEmpty else { throw SessionIssue("No compatible models found.") }
    return models
  }

  func generate(_ instructions: String, input: String, summary: Bool = false) async throws -> String
  {
    let messages = [["role": "user", "content": input]]
    var payload: [String: Any] = ["model": model]
    let path: String
    switch provider {
    case .manual: throw SessionIssue("Select an AI provider first.")
    case .device:
      #if canImport(FoundationModels)
      if #available(macOS 26.0, *), Brain.deviceReady {
        let session = LanguageModelSession(instructions: instructions)
        let prompt = summary ? String(input.suffix(provider.reviewLimit)) : input
        #if compiler(>=6.4)
        let options = GenerationOptions(samplingMode: .greedy)
        #else
        let options = GenerationOptions(sampling: .greedy)
        #endif
        return try await session.respond(to: prompt, options: options).content
      }
      #endif
      throw SessionIssue("Enable Apple Intelligence on a compatible Mac running macOS 26 or later.")
    case .local:
      path = "chat"
      payload["messages"] = [["role": "system", "content": instructions]] + messages
      payload["stream"] = false
    case .claude:
      path = "messages"
      payload["messages"] = messages
      payload["system"] = instructions
      payload["max_tokens"] = summary ? 3000 : 500
      if effort != "auto" { payload["output_config"] = ["effort": effort] }
    case .chat, .openAI:
      path = "responses"
      payload["store"] = false
      payload["stream"] = true
      payload["instructions"] = instructions
      payload["input"] = input
      if effort != "auto" { payload["reasoning"] = ["effort": effort] }
    }
    let data = try await request(path, body: payload)
    var text = ""
    if path == "responses" {
      var completed = false
      for line in String(decoding: data, as: UTF8.self).components(separatedBy: .newlines)
      where line.hasPrefix("data:") {
        guard
          let event = try? JSONSerialization.jsonObject(with: Data(line.dropFirst(5).utf8))
            as? [String: Any]
        else { continue }
        if event["type"] as? String == "response.output_text.delta" {
          text += event["delta"] as? String ?? ""
        }
        if event["type"] as? String == "response.completed" { completed = true }
      }
      if !completed { throw SessionIssue("The response did not finish. Try a different model.") }
    } else {
      let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
      if let message = obj?["message"] as? [String: Any] {
        text = message["content"] as? String ?? ""
      }
      if let content = obj?["content"] as? [[String: Any]] {
        text = content.compactMap { $0["text"] as? String }.joined()
      }
    }
    guard !text.isEmpty else { throw SessionIssue("No text returned.") }
    return text
  }
}
