//
//  RegisterViewModel.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 29/03/2025.
//

import SwiftUI
import Combine
import FirebaseAuth
import Observation

@Observable
final class RegisterViewModel {
    var email: String = ""
    var password: String = ""
    var confirmPassword: String = ""
    var timerText: String = ""
    var showAlert: Bool = false
    var isResendEnabled: Bool = false
    var showResendOptions: Bool = false
    var isRegisterLoading: Bool = false
    
    @ObservationIgnored private var error: AuthError?
    @ObservationIgnored private var remainingSeconds: Int = 60
    
    @ObservationIgnored private let firebaseAuth:
    FirebaseAuthProtocol = FirebaseAuth()
    @ObservationIgnored private var timerSubscription: AnyCancellable?
    
    deinit {
        timerSubscription?.cancel()
    }
    
    // MARK: - Sign Up
    func signUp() async {
        guard isRegisterEnabled() else { return }
        
        guard password == confirmPassword else {
            await handleSignUpResult(error: .passwordMismatch)
            return
        }
        
        let cleanedEmail = email
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        
        guard cleanedEmail.isValidEmail else {
            await handleSignUpResult(error: .invalidEmail)
            return
        }
        
        await MainActor.run {
            isRegisterLoading = true
        }
        
        defer {
            Task { @MainActor in
                withAnimation {
                    isRegisterLoading = false
                }
            }
        }
        
        do {
            try await firebaseAuth.signUpAuth(
                email: cleanedEmail,
                password: password
            )
            
            await handleSignUpResult()
            await MainActor.run {
                showResendOptions = true
            }
            await startResendTimer()
        } catch {
            let authError = handleRegisterError(error as NSError)
            await handleSignUpResult(error: authError)
        }
    }
    
    // MARK: - Resend Email Verification
    func resendEmailVerification() async {
        guard isResendEnabled else { return }
        
        await MainActor.run {
            isRegisterLoading = true
        }
        
        do {
            try await firebaseAuth.resendVerificationAuth()
            
            await startResendTimer()
        } catch {
            let authError = handleRegisterError(error as NSError)
            
            await MainActor.run {
                self.error = authError
                showAlert = true
            }
        }
        
        await MainActor.run {
            withAnimation {
                isRegisterLoading = false
            }
        }
    }
    
    // MARK: - Timer for Resend
    private func startResendTimer() async {
        await MainActor.run {
            isResendEnabled = false
            remainingSeconds = 60
            updateTimerText()
        }
        
        timerSubscription?.cancel()
        timerSubscription = Timer.publish(
            every: 1.0,
            on: .main,
            in: .common
        )
        .autoconnect()
        .sink { [weak self] _ in
            guard let self else { return }
            
            self.remainingSeconds -= 1
            
            self.updateTimerText()
            
            if self.remainingSeconds <= 0 {
                self.timerSubscription?.cancel()
                
                withAnimation {
                    self.isResendEnabled = true
                }
            }
        }
    }
    
    private func updateTimerText() {
        let minutes = remainingSeconds / 60
        let seconds = remainingSeconds % 60
        
        timerText = String(format: "%02d:%02d", minutes, seconds)
    }
    
    // MARK: - Alert
    func getAlert() -> Alert {
        if let error {
            return Alert(
                title: Text("Error"),
                message: Text(error.errorDescription ?? ""),
                dismissButton: .default(Text("OK"))
            )
        } else {
            return Alert(
                title: Text("Done"),
                message: Text("A confirmation email has been sent"),
                dismissButton: .default(Text("OK"))
            )
        }
    }
    
    private func handleSignUpResult(error: AuthError? = nil) async {
        await MainActor.run {
            self.error = error
            showAlert = true
        }
    }
    
    // MARK: - Button State
    func isRegisterEnabled() -> Bool {
        !email.isEmpty &&
        !password.isEmpty &&
        !confirmPassword.isEmpty
    }
    
    // MARK: - Error
    private func handleRegisterError(_ nsError: NSError) -> AuthError {
        if let authErrorCode = AuthErrorCode(rawValue: nsError.code) {
            switch authErrorCode {
            case .invalidEmail: return .invalidEmail
            case .emailAlreadyInUse: return .emailAlreadyInUse
            case .weakPassword: return .weakPassword
            case .networkError: return .networkError
            default: return .unknownError
            }
        }
        
        return .unknownError
    }
    
    // MARK: - UI Helper
    var registerState: RegisterState {
        if isRegisterLoading {
            return .loading
        } else if showResendOptions {
            return .resend
        } else {
            return .register
        }
    }
    
    enum RegisterState {
        case loading
        case resend
        case register
    }
}

#Preview {
    NavigationStack {
        RegisterView()
    }
}
