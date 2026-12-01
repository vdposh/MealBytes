//
//  ResetViewModel.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 29/03/2025.
//

import SwiftUI
import FirebaseAuth
import Observation

@Observable
final class ResetViewModel {
    var email: String = ""
    var showAlert: Bool = false
    var isLoading: Bool = false
    
    private var alertError: AuthError?
    
    @ObservationIgnored private let firebaseAuth:
    FirebaseAuthProtocol = FirebaseAuth()
    
    // MARK: - Reset Password
    func resetPassword() async {
        guard isResetEnabled() else { return }
        
        let cleanedEmail = email
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        
        guard cleanedEmail.isValidEmail else {
            await handleResetResult(error: .invalidEmail)
            return
        }
        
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
            try await firebaseAuth.resetPasswordAuth(email: cleanedEmail)
            await handleResetResult()
        } catch {
            await handleResetResult(error: handleResetError(error as NSError))
        }
    }
    
    // MARK: - Alert
    private func handleResetResult(error: AuthError? = nil) async {
        await MainActor.run {
            alertError = error
            showAlert = true
        }
    }
    
    // MARK: - Button State
    func isResetEnabled() -> Bool {
        !email.isEmpty
    }
    
    // MARK: - Error
    private func handleResetError(_ nsError: NSError) -> AuthError {
        if let authErrorCode = AuthErrorCode(rawValue: nsError.code) {
            switch authErrorCode {
            case .invalidEmail: return .invalidEmail
            case .networkError: return .networkError
            default: return .unknownError
            }
        }
        return .unknownError
    }
    
    // MARK: - UI Helper
    var alertTitle: String {
        alertError?.alertTitle ?? "Done"
    }
    
    var alertMessage: String {
        alertError?.message ?? "Password reset link sent to email."
    }
}

#Preview {
    NavigationStack {
        ResetView()
    }
}
