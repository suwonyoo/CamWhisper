import Foundation

// A new recognizer has never installed an input tap. Stopping it must not
// initialize the microphone or block Classic-mode startup on an audio device.
let recognizer = SpeechRecognizer()
recognizer.forceStop()
recognizer.forceStop()
precondition(!recognizer.isListening && !recognizer.isStarting)
print("Audio cleanup without recording passed")

// This executable has its own defaults domain. Simulate an upgrade from a
// version that persisted network sharing. Don't start a listener or a session.
MainActor.assumeIsolated {
    UserDefaults.standard.register(defaults: [
        "browserServerEnabled": true, "directorModeEnabled": true,
        "browserServerPort": 7301, "directorServerPort": 7302
    ])
    let settings = NotchSettings()
    precondition(!settings.browserServerEnabled && !settings.directorModeEnabled)
    precondition(settings.browserServerPort == 7301 && settings.directorServerPort == 7302)
    for provider in Brain.allCases {
        let shouldConfirm = provider != .manual && provider != .device
        precondition(provider.sendsContextToServer == shouldConfirm)
        precondition(provider.reviewLimit == (provider == .device ? 3000 : 32000))
    }
    precondition(!Brain.local.remote && Brain.local.sendsContextToServer)
    let config = PrivateTransport.session.configuration
    precondition(!config.httpShouldSetCookies && config.httpCookieStorage == nil)
    precondition(config.urlCache == nil && config.urlCredentialStorage == nil)
    print("Sharing defaults, provider consent policy and session isolation passed")
}
