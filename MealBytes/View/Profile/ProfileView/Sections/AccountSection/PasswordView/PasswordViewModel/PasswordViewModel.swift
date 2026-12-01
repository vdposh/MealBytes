//
//  PasswordViewModel.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 09.09.2026.
//

import SwiftUI
import FirebaseAuth
import Observation

@Observable
final class PasswordViewModel {
    var currentPassword: String = ""
    var newPassword: String = ""
    var confirmPassword: String = ""
    var showAlert: Bool = false
    var alertTitle: String = ""
    var alertMessage: String = ""
    var isSuccess: Bool = false
    var isLoading: Bool = false
    
    @ObservationIgnored private let firebaseAuth:
    FirebaseAuthProtocol = FirebaseAuth()
    
    // MARK: - Change Password
    func changePassword() async {
        guard isFormValid else { return }
        
        if let error = validatePassword() {
            await MainActor.run {
                showErrorAlert(error)
            }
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
            try await firebaseAuth.changePasswordAuth(
                currentPassword: currentPassword,
                newPassword: newPassword
            )
            
            await MainActor.run {
                isSuccess = true
                alertTitle = "Done"
                alertMessage = "Password has been successfully updated."
                showAlert = true
            }
            
        } catch {
            let authError = handlePasswordError(error as NSError)
            
            await MainActor.run {
                isSuccess = false
                showErrorAlert(authError)
            }
        }
    }
    
    private func validatePassword() -> AuthError? {
        if newPassword != confirmPassword {
            return .passwordMismatch
        }
        
        if newPassword.count < 6 {
            return .weakPassword
        }
        
        return nil
    }
    
    private func handlePasswordError(_ nsError: NSError) -> AuthError {
        if let authErrorCode = AuthErrorCode(rawValue: nsError.code) {
            switch authErrorCode {
            case .weakPassword: return .weakPassword
            case .networkError: return .networkError
            case .wrongPassword: return .incorrectCurrentPassword
            case .invalidCredential: return .incorrectCurrentPassword
            default: return .unknownError
            }
        }
        return .unknownError
    }
    
    func resetPasswordState() {
        currentPassword = ""
        newPassword = ""
        confirmPassword = ""
    }
    
    // MARK: - UI Helper
    var passwordAlertBinding: Binding<Bool> {
        Binding(
            get: { self.showAlert },
            set: { if !$0 { self.showAlert = false } }
        )
    }
    
    var isFormValid: Bool {
        !currentPassword.isEmpty &&
        !newPassword.isEmpty &&
        !confirmPassword.isEmpty
    }
    
    private func showErrorAlert(_ error: AuthError) {
        alertTitle = error.alertTitle
        alertMessage = error.message
        showAlert = true
    }
}

#Preview {
    PreviewContentView.contentView
}

#Preview {
    PreviewProfileView.profileView
}

#Preview {
    NavigationStack {
        PasswordView()
    }
}
