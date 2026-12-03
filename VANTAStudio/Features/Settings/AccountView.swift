import AuthenticationServices
import SwiftUI

struct AccountView: View {
    @ObservedObject private var auth = AuthSessionStore.shared
    @State private var email = ""
    @State private var password = ""
    @State private var newPassword = ""
    @State private var confirmNewPassword = ""
    @State private var isCreatingAccount = false
    @State private var isWorking = false
    @State private var message: String?
    @State private var appleNonce: String?

    var body: some View {
        Group {
            if auth.isSignedIn && auth.isPasswordRecoveryPending {
                passwordRecoveryContent
            } else if auth.isSignedIn {
                signedInContent
            } else {
                signInContent
            }
        }
        .padding(VANTATheme.pageInset)
        .frame(maxWidth: 620)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await auth.refreshSessionState()
        }
        .alert("Account", isPresented: Binding(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button("OK", role: .cancel) { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private var signedInContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            VANTACard {
                HStack(spacing: 14) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(VANTATheme.cyan)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Signed in")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(VANTATheme.textPrimary)
                        Text(auth.email ?? "VANTA account")
                            .font(.system(size: 12))
                            .foregroundStyle(VANTATheme.textSecondary)
                            .textSelection(.enabled)
                    }
                    Spacer()
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(VANTATheme.teal)
                }
            }

            Text("Your account is used to authorize AI model downloads and account-based features. Local media and compression remain on this device.")
                .font(.system(size: 13))
                .foregroundStyle(VANTATheme.textSecondary)

            Button(role: .destructive) {
                Task {
                    isWorking = true
                    defer { isWorking = false }
                    do {
                        try await auth.signOut()
                    } catch {
                        message = error.localizedDescription
                    }
                }
            } label: {
                HStack {
                    Spacer()
                    if isWorking {
                        ProgressView()
                    } else {
                        Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                    Spacer()
                }
                .frame(minHeight: 48)
            }
            .buttonStyle(.bordered)
            .disabled(isWorking)
            Spacer()
        }
    }

    private var signInContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("VANTA ACCOUNT")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.4)
                        .foregroundStyle(VANTATheme.cyan)
                    Text(isCreatingAccount ? "Create your account" : "Sign in to VANTA")
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                        .foregroundStyle(VANTATheme.textPrimary)
                    Text("Sign in to download AI models and unlock account-based AI features. Local compression does not require an account.")
                        .font(.system(size: 13))
                        .foregroundStyle(VANTATheme.textSecondary)
                }

                if !auth.isConfigured {
                    VANTACard {
                        Label("Authentication not configured", systemImage: "exclamationmark.triangle")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(VANTATheme.amber)
                        Text(auth.configurationMessage ?? "Add the Supabase URL and publishable key to this build.")
                            .font(.system(size: 12))
                            .foregroundStyle(VANTATheme.textSecondary)
                    }
                }

                VStack(spacing: 11) {
                    TextField("Email address", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(15)
                        .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 13))
                    SecureField("Password", text: $password)
                        .textContentType(isCreatingAccount ? .newPassword : .password)
                        .padding(15)
                        .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 13))

                    Button {
                        submitEmail()
                    } label: {
                        HStack {
                            Spacer()
                            if isWorking {
                                ProgressView()
                            } else {
                                Text(isCreatingAccount ? "Create Account" : "Sign In")
                                    .font(.system(size: 14, weight: .bold))
                            }
                            Spacer()
                        }
                        .frame(minHeight: 48)
                        .foregroundStyle(VANTATheme.background)
                        .background(VANTATheme.cyan, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .disabled(!auth.isConfigured || isWorking || !isValidEmail || password.count < 8)
                    .buttonStyle(.plain)

                    if !isCreatingAccount {
                        Button("Forgot password?") {
                            requestPasswordReset()
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(VANTATheme.textSecondary)
                        .disabled(!isValidEmail || isWorking)
                    }

                    Button(isCreatingAccount ? "Already have an account? Sign in" : "New to VANTA? Create an account") {
                        isCreatingAccount.toggle()
                        message = nil
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(VANTATheme.cyan)
                }

                HStack(spacing: 12) {
                    Rectangle().fill(VANTATheme.border).frame(height: 1)
                    Text("OR CONTINUE WITH")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(VANTATheme.textTertiary)
                        .fixedSize()
                    Rectangle().fill(VANTATheme.border).frame(height: 1)
                }

                Button {
                    Task {
                        isWorking = true
                        defer { isWorking = false }
                        do {
                            try await auth.signInWithGoogle()
                        } catch {
                            message = error.localizedDescription
                        }
                    }
                } label: {
                    Label("Continue with Google", systemImage: "globe")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(VANTATheme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .disabled(!auth.isConfigured || isWorking)

                SignInWithAppleButton(.signIn, onRequest: { request in
                    let nonce = AuthSessionStore.makeNonce()
                    appleNonce = nonce
                    request.nonce = AuthSessionStore.hashedNonce(nonce)
                    request.requestedScopes = [.email, .fullName]
                }, onCompletion: handleAppleResult)
                .signInWithAppleButtonStyle(.white)
                .frame(height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .disabled(!auth.isConfigured || isWorking)

                Text("By continuing, you agree to VANTA's applicable terms and privacy policy.")
                    .font(.system(size: 10))
                    .foregroundStyle(VANTATheme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var passwordRecoveryContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Choose a new password")
                .font(.system(size: 25, weight: .bold, design: .rounded))
                .foregroundStyle(VANTATheme.textPrimary)
            Text("Your account recovery session is active. Set a new password to finish the reset.")
                .font(.system(size: 13))
                .foregroundStyle(VANTATheme.textSecondary)
            SecureField("New password", text: $newPassword)
                .textContentType(.newPassword)
                .padding(15)
                .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 13))
            SecureField("Confirm new password", text: $confirmNewPassword)
                .textContentType(.newPassword)
                .padding(15)
                .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 13))
            Button {
                Task {
                    isWorking = true
                    defer { isWorking = false }
                    do {
                        try await auth.updatePassword(newPassword)
                        newPassword = ""
                        confirmNewPassword = ""
                        message = "Your password has been updated."
                    } catch {
                        message = error.localizedDescription
                    }
                }
            } label: {
                HStack {
                    Spacer()
                    if isWorking { ProgressView() } else { Text("Update Password").font(.system(size: 14, weight: .bold)) }
                    Spacer()
                }
                .frame(minHeight: 48)
                .foregroundStyle(VANTATheme.background)
                .background(VANTATheme.cyan, in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .disabled(isWorking || newPassword.count < 8 || newPassword != confirmNewPassword)
            Spacer()
        }
    }

    private var isValidEmail: Bool {
        let parts = email.split(separator: "@")
        return parts.count == 2 && parts[1].contains(".")
    }

    private func requestPasswordReset() {
        Task {
            isWorking = true
            defer { isWorking = false }
            do {
                try await auth.resetPassword(email: email.trimmingCharacters(in: .whitespacesAndNewlines))
                message = "If an account exists for that email, a password reset link has been sent."
            } catch {
                message = error.localizedDescription
            }
        }
    }

    private func submitEmail() {
        Task {
            isWorking = true
            defer { isWorking = false }
            do {
                if isCreatingAccount {
                    try await auth.signUp(email: email.trimmingCharacters(in: .whitespacesAndNewlines), password: password)
                    if auth.isSignedIn {
                        message = "Your account has been created."
                    } else {
                        message = "Check your email to confirm your account, then sign in."
                        isCreatingAccount = false
                    }
                } else {
                    try await auth.signIn(email: email.trimmingCharacters(in: .whitespacesAndNewlines), password: password)
                }
            } catch {
                message = error.localizedDescription
            }
        }
    }

    private func handleAppleResult(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .failure(let error):
            message = error.localizedDescription
        case .success(let authorization):
            guard
                let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                let tokenData = credential.identityToken,
                let idToken = String(data: tokenData, encoding: .utf8),
                let nonce = appleNonce
            else {
                message = "Apple did not return a valid identity token. Please try again."
                return
            }

            Task {
                isWorking = true
                defer { isWorking = false }
                do {
                    try await auth.signInWithApple(idToken: idToken, nonce: nonce)
                } catch {
                    message = error.localizedDescription
                }
            }
        }
    }
}
