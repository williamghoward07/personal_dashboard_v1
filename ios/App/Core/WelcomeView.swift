import AuthenticationServices
import SwiftUI
import StudyKit

struct WelcomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Image(systemName: "book.pages").font(.system(size: 44)).foregroundStyle(Theme.accent).accessibilityHidden(true)
                Text("Study Copilot").font(.largeTitle.bold())
                Text("Your timetable, prep, todos and everything else from the dashboard, ready offline.").font(.title3).foregroundStyle(Theme.secondary)
                SignInButton()
                Button("Look around with made-up data") { Task { await model.startDemo() } }
                    .buttonStyle(.bordered).controlSize(.large)
                Text("Use the Google account you use on the website. Calendar, Microsoft To Do and Starling stay connected there; this app uses those connections.")
                    .font(.footnote).foregroundStyle(Theme.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(24).padding(.top, 60)
        }
        .foregroundStyle(Theme.text).background(Theme.background)
    }
}

/// Google sign-in in the system's own browser sheet.
struct SignInButton: View {
    @Environment(AppModel.self) private var model
    @Environment(\.webAuthenticationSession) private var web
    @State private var busy = false
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                busy = true; problem = nil
                let web = web
                Task {
                    defer { busy = false }
                    do { try await model.signIn { url, scheme in try await web.authenticate(using: url, callbackURLScheme: scheme, preferredBrowserSession: .shared) } }
                    catch StudyError.signInCancelled {} catch { problem = error.localizedDescription }
                }
            } label: {
                HStack { if busy { ProgressView().tint(.white) }; Text(busy ? "Waiting for Google…" : "Sign in with Google") }.foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 28)
            }
            .buttonStyle(.borderedProminent).tint(Theme.fill).controlSize(.large).disabled(busy)
            if let problem { Label(problem, systemImage: "exclamationmark.triangle").font(.subheadline).foregroundStyle(Theme.danger) }
        }
    }
}
