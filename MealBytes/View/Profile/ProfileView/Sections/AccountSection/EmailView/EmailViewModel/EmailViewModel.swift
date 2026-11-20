//
//  EmailViewModel.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 10.09.2026.
//

import SwiftUI
import FirebaseAuth
import Observation

@Observable
final class EmailViewModel {
    var alertType: EmailAlertType?
    var newEmail: String = ""
    var password: String = ""
    var isLoading: Bool = false
    
    @ObservationIgnored private let initialEmail: String
    @ObservationIgnored private let firebaseAuth:
    FirebaseAuthProtocol = FirebaseAuth()
    
    init(currentEmail: String = "") {
        self.initialEmail = currentEmail
        self.newEmail = currentEmail
    }
    
    // MARK: - Change Email
    func changeEmail() async {
        guard isFormValid else { return }
        
        let cleanedEmail = newEmail
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        
        guard cleanedEmail.isValidEmail else {
            await MainActor.run {
                alertType = .error(
                    title: "Error",
                    message: AuthError.invalidEmail.errorDescription ?? ""
                )
            }
            return
        }
        
        if let currentEmail = firebaseAuth.getCurrentUserEmail(),
           cleanedEmail == currentEmail {
            await MainActor.run {
                alertType = .error(
                    title: "Error",
                    message: AuthError.sameEmail.errorDescription ?? ""
                )
            }
            return
        }
        
        await MainActor.run {
            alertType = .password
        }
    }
    
    func confirmChangeEmail() async {
        guard isFormValid else { return }
        
        let cleanedEmail = newEmail
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        
        await MainActor.run {
            isLoading = true
        }
        
        defer {
            Task { @MainActor in
                withAnimation {
                    isLoading = false
                }
            }
        }
        
        do {
            try await firebaseAuth.updateEmailAuth(
                newEmail: cleanedEmail,
                password: password
            )
            
            await MainActor.run {
                alertType = .success(
                    title: "Done",
                    message: "A verification link has been sent to email."
                )
                password = ""
            }
        } catch {
            let error = handleEmailError(error as NSError)
            await MainActor.run {
                alertType = .error(
                    title: "Error",
                    message: error.errorDescription ?? "Failed to change email."
                )
            }
        }
    }
    
    private func handleEmailError(_ nsError: NSError) -> AuthError {
        if let underlyingError = nsError
            .userInfo[NSUnderlyingErrorKey] as? NSError,
           let deserializedResponse = underlyingError.userInfo[
            "FIRAuthErrorUserInfoDeserializedResponseKey"
           ] as? [String: Any],
           let message = deserializedResponse["message"] as? String {
            
            switch message {
            case "INVALID_NEW_EMAIL": return .invalidEmail
            case "EMAIL_EXISTS": return .emailAlreadyInUse
            default: break
            }
        }
        
        if let authErrorCode = AuthErrorCode(rawValue: nsError.code) {
            switch authErrorCode {
            case .invalidEmail: return .invalidEmail
            case .emailAlreadyInUse: return .emailAlreadyInUse
            case .networkError: return .networkError
            case .wrongPassword: return .incorrectCredentials
            case .invalidCredential: return .incorrectCredentials
            case .requiresRecentLogin: return .sessionExpired
            default: return .unknownError
            }
        }
        return .unknownError
    }
    
    func resetState() {
        alertType = nil
        password = ""
        newEmail = initialEmail
        isLoading = false
    }
    
    // MARK: - Alert
    var alertTitle: String {
        switch alertType {
        case .password: return "Enter Current Password"
        case .error(let title, _): return title
        case .success(let title, _): return title
        case .none: return ""
        }
    }
    
    var alertMessage: String {
        switch alertType {
        case .password: return "A verification link will be sent to confirm the change."
        case .error(_, let message): return message
        case .success(_, let message): return message
        case .none: return ""
        }
    }
    
    // MARK: - UI Helper
    var emailAlertBinding: Binding<Bool> {
        Binding(
            get: { self.alertType != nil },
            set: { if !$0 { self.alertType = nil } }
        )
    }
    
    var isFormValid: Bool {
        !newEmail.isEmpty
    }
    
    enum EmailAlertType {
        case password
        case error(title: String, message: String)
        case success(title: String, message: String)
    }
}

#Preview {
    PreviewContentView.contentView
}

#Preview {
    PreviewProfileView.profileView
}
