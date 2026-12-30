import AppKit
import CryptoKit
import Network
import Security

struct SessionIssue: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

enum SessionVault {
  static func query(_ name: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "io.github.suwonyoo.CamWhisper",
      kSecAttrAccount as String: name,
    ]
  }
  static func read(_ name: String) -> String? {
    var q = query(name)
    q[kSecReturnData as String] = true
    var out: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess,
      let data = out as? Data
    else { return nil }
    return String(data: data, encoding: .utf8)
  }
  static func save(_ value: String, _ name: String) throws {
    let q = query(name)
    var status: OSStatus
    if value.isEmpty {
      status = SecItemDelete(q as CFDictionary)
      if status == errSecItemNotFound { return }
    } else {
      let data = [kSecValueData as String: Data(value.utf8)]
      status = SecItemUpdate(q as CFDictionary, data as CFDictionary)
      if status == errSecItemNotFound {
        var insert = q.merging(data) { _, b in b }
        insert[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        status = SecItemAdd(insert as CFDictionary, nil)
      }
    }
    guard status == errSecSuccess else { throw SessionIssue("Keychain access failed (\(status)).") }
  }
}

extension Data {
  fileprivate var url64: String {
    base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(
      of: "/", with: "_"
    ).replacingOccurrences(of: "=", with: "")
  }
  fileprivate init?(url64 s: String) {
    self.init(
      base64Encoded: s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(
        of: "_", with: "/") + String(repeating: "=", count: (4 - s.count % 4) % 4))
  }
}

/// Native public client. Only accepts callbacks on the local IPv4 interface.
@MainActor final class PartnerLogin {
  static let shared = PartnerLogin()
  private var listener: NWListener?
  private var result: Result<(String, String), Error>?
  private let resource = "https://api.openai.com/v1"
  private let failed = SessionIssue(
    "ChatGPT authorization failed. Check plan eligibility or use an API key.")
  private struct Account: Codable {
    let client, sub, id, access, refresh: String
    let expires: Date
  }
  private func saved() -> Account? {
    guard let value = SessionVault.read("ChatGPT") else { return nil }
    return try? JSONDecoder().decode(Account.self, from: Data(value.utf8))
  }
  private func form(_ values: [String: String]) -> String {
    let safe = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
    return values.map {
      $0.key + "=" + ($0.value.addingPercentEncoding(withAllowedCharacters: safe) ?? "")
    }.joined(separator: "&")
  }
  private func exchange(_ fields: [String: String], client: String, nonce: String?, old: Account?)
    async throws -> String
  {
    var req = URLRequest(url: URL(string: "https://auth.openai.com/api/accounts/oauth/token")!)
    req.httpMethod = "POST"
    req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    req.httpBody = Data(
      form(fields.merging(["client_id": client, "resource": resource]) { a, _ in a }).utf8)
    let (data, res) = try await PrivateTransport.session.data(for: req)
    guard (res as? HTTPURLResponse)?.statusCode == 200,
      let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
      let token = obj["access_token"] as? String,
      let refresh = obj["refresh_token"] as? String ?? old?.refresh,
      let id = obj["id_token"] as? String ?? old?.id,
      let ttl = obj["expires_in"] as? Double
    else { throw failed }
    if let scope = obj["scope"] as? String {
      guard scope.split(separator: " ").contains("chatgpt.tokens.use.direct") else { throw failed }
    } else if nonce != nil {
      throw failed
    }
    let subject: String
    if nonce != nil || id != old?.id {
      subject = try await verify(id, client: client, nonce: nonce)
    } else if let old {
      subject = old.sub
    } else {
      throw failed
    }
    guard old == nil || old?.sub == subject else { throw failed }
    try Task.checkCancellation()
    let a = Account(
      client: client, sub: subject, id: id, access: token, refresh: refresh,
      expires: Date().addingTimeInterval(ttl))
    try SessionVault.save(String(decoding: try JSONEncoder().encode(a), as: UTF8.self), "ChatGPT")
    return token
  }
  private func verify(_ token: String, client: String, nonce: String?) async throws -> String {
    let parts = token.components(separatedBy: ".")
    guard parts.count == 3, let head = Data(url64: parts[0]), let body = Data(url64: parts[1]),
      let sig = Data(url64: parts[2]),
      let hdr = try JSONSerialization.jsonObject(with: head) as? [String: Any],
      hdr["alg"] as? String == "RS256", let kid = hdr["kid"] as? String
    else { throw failed }
    let (keys, _) = try await PrivateTransport.session.data(
      from: URL(string: "https://auth.openai.com/.well-known/jwks.json")!)
    guard let jwks = try JSONSerialization.jsonObject(with: keys) as? [String: Any],
      let key = (jwks["keys"] as? [[String: Any]])?.first(where: {
        $0["kid"] as? String == kid && $0["kty"] as? String == "RSA"
      }),
      let n = Data(url64: key["n"] as? String ?? ""), n.count >= 256,
      let e = Data(url64: key["e"] as? String ?? ""), !e.isEmpty
    else { throw failed }
    func tlv(_ tag: UInt8, _ bytes: Data) -> Data {
      let count = bytes.count
      let len: [UInt8] =
        count < 128
        ? [UInt8(count)]
        : [130, UInt8(truncatingIfNeeded: count >> 8), UInt8(truncatingIfNeeded: count)]
      return Data([tag] + len) + bytes
    }
    func integer(_ data: Data) -> Data { tlv(2, (data.first! >= 128 ? Data([0]) : Data()) + data) }
    let attrs =
      [kSecAttrKeyType: kSecAttrKeyTypeRSA, kSecAttrKeyClass: kSecAttrKeyClassPublic]
      as CFDictionary
    guard let pub = SecKeyCreateWithData(tlv(48, integer(n) + integer(e)) as CFData, attrs, nil),
      SecKeyVerifySignature(
        pub, .rsaSignatureMessagePKCS1v15SHA256,
        Data(parts.prefix(2).joined(separator: ".").utf8) as CFData, sig as CFData, nil),
      let claims = try JSONSerialization.jsonObject(with: body) as? [String: Any],
      claims["iss"] as? String == "https://auth.openai.com",
      claims["aud"] as? String == client,
      (claims["exp"] as? Double ?? 0) > Date().timeIntervalSince1970,
      nonce == nil || claims["nonce"] as? String == nonce,
      let sub = claims["sub"] as? String
    else { throw failed }
    return sub
  }
  func access() async throws -> String {
    guard let old = saved() else { throw failed }
    if old.expires.timeIntervalSinceNow > 90 { return old.access }
    return try await exchange(
      ["grant_type": "refresh_token", "refresh_token": old.refresh], client: old.client, nonce: nil,
      old: old)
  }
  func login() async throws {
    guard listener == nil else { throw failed }
    let state = UUID().uuidString
    let nonce = UUID().uuidString
    let verifier = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0).url64 }
    let defaults = UserDefaults.standard
    let host = defaults.string(forKey: "agentHost") ?? UUID().uuidString
    defaults.set(host, forKey: "agentHost")
    let old = saved()
    let config = NWParameters.tcp
    config.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
    let server = try NWListener(using: config)
    listener = server
    result = nil
    defer {
      server.cancel()
      listener = nil
      result = nil
    }
    server.newConnectionHandler = { conn in
      conn.start(queue: .main)
      conn.receive(minimumIncompleteLength: 1, maximumLength: 16384) { data, _, _, _ in
        Task { @MainActor in
          guard self.listener === server, self.result == nil,
            let data, let request = String(data: data, encoding: .utf8),
            request.hasPrefix("GET /auth/callback?"),
            let url = URLComponents(string: String(request.split(separator: " ")[1])),
            let items = url.queryItems
          else {
            conn.cancel()
            return
          }
          func item(_ key: String) -> String? { items.first { $0.name == key }?.value }
          guard item("state") == state else {
            conn.cancel()
            return
          }
          if item("error") == nil, let code = item("code"),
            let id = item("client_id") ?? old?.client,
            id != "dynamic_agent_client", old == nil || old?.client == id
          {
            self.result = .success((code, id))
          } else {
            self.result = .failure(self.failed)
          }
          let reply =
            "HTTP/1.1 200 OK\r\nConnection: close\r\nContent-Type: text/plain\r\n\r\nReturn to CamWhisper to check the connection."
          conn.send(content: Data(reply.utf8), completion: .contentProcessed { _ in conn.cancel() })
        }
      }
    }
    server.start(queue: .main)
    for _ in 0..<100 {
      if server.port != nil { break }
      try await Task.sleep(for: .milliseconds(50))
    }
    guard let port = server.port else { throw failed }
    let redirect = "http://127.0.0.1:\(port)/auth/callback"
    var args = [
      "client_id": old?.client ?? "dynamic_agent_client", "response_type": "code",
      "redirect_uri": redirect,
      "scope": "openid profile email offline_access resource.invoke chatgpt.tokens.use.direct",
      "resource": resource, "state": state, "nonce": nonce, "ext_agent_host_id": host,
      "code_challenge_method": "S256",
      "code_challenge": Data(SHA256.hash(data: Data(verifier.utf8))).url64,
    ]
    if old == nil { args["agent_name_hint"] = "CamWhisper" }
    guard let url = URL(string: "https://auth.openai.com/api/accounts/authorize?" + form(args)),
      NSWorkspace.shared.open(url)
    else { throw failed }
    for _ in 0..<1200 {
      try await Task.sleep(for: .milliseconds(100))
      if let result {
        let (code, client) = try result.get()
        _ = try await exchange(
          [
            "grant_type": "authorization_code", "code": code, "code_verifier": verifier,
            "redirect_uri": redirect,
          ], client: client, nonce: nonce, old: old)
        NSApp.activate(ignoringOtherApps: true)
        return
      }
    }
    throw SessionIssue("Sign-in timed out.")
  }
}
