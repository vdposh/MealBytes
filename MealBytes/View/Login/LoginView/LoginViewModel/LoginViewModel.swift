//
//  LoginViewModel.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 29/03/2025.
//

import SwiftUI
import FirebaseAuth
import Observation

@Observable
final class LoginViewModel {
    var email: String = ""
    var password: String = ""
    var showAlert: Bool = false
    var showErrorAlert: Bool = false
    var isLoggedIn: Bool = false
    var isLoading: Bool = true
    var isSignIn: Bool = false
    
    @ObservationIgnored private var error: AuthError?
    
    @ObservationIgnored private let firestore:
    FirebaseFirestoreProtocol = FirebaseFirestore()
    @ObservationIgnored private let firebaseAuth:
    FirebaseAuthProtocol = FirebaseAuth()
    @ObservationIgnored private let mainViewModel: MainViewModelProtocol
    
    init(mainViewModel: MainViewModelProtocol) {
        self.mainViewModel = mainViewModel
    }
    
    // MARK: - Load Data
    func loadData() async {
        async let mainData: () = mainViewModel.loadMainData()
        async let loginData: () = loadLoginData()
        
        _ = await (mainData, loginData)
        
        await MainActor.run {
            isLoading = false
        }
    }
    
    // MARK: - Load Login Data
    func loadLoginData() async {
        async let tokenTask: String? = firebaseAuth.refreshTokenAuth()
        async let authTask: Bool = firebaseAuth.checkCurrentUserAuth()
        
        do {
            let (_, isAuthenticated) = try await (tokenTask, authTask)
            let (email, isLoggedIn) = try await firestore
                .loadLoginDataFirestore()
            
            await MainActor.run {
                self.isLoggedIn = isAuthenticated && isLoggedIn
                self.email = email
            }
        } catch {
            do {
                let (email, isLoggedIn) = try await firestore
                    .loadLoginDataFirestore()
                
                await MainActor.run {
                    self.email = email
                    self.isLoggedIn = isLoggedIn
                    self.error = .offlineMode
                    showErrorAlert = true
                }
            } catch {
                if firebaseAuth.currentUserExists() {
                    await MainActor.run {
                        self.error = .sessionExpired
                        showErrorAlert = true
                    }
                }
            }
        }
    }
    
    // MARK: - Sign In
    func signIn() async {
        guard isLoginEnabled() else { return }
        
        await MainActor.run {
            isSignIn = true
        }
        
        defer {
            Task { @MainActor in
                withAnimation {
                    isSignIn = false
                }
            }
        }
        
        let cleanedEmail = email
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        
        guard cleanedEmail.isValidEmail else {
            await MainActor.run {
                error = .invalidEmail
                updateAlertState()
            }
            return
        }
        
        do {
            let user = try await firebaseAuth.signInAuth(
                email: cleanedEmail,
                password: password
            )
            
            if !user.isEmailVerified {
                await MainActor.run {
                    error = .userNotVerified
                    updateAlertState()
                }
                return
            }
            
            do {
                try await firestore.saveLoginDataFirestore(
                    email: cleanedEmail,
                    isLoggedIn: true
                )
            } catch {
                await MainActor.run {
                    self.error = .networkError
                    updateAlertState()
                }
                return
            }
            
            await mainViewModel.loadMainData()
            
            await MainActor.run {
                error = nil
                isLoggedIn = true
                showErrorAlert = false
                updateAlertState()
            }
        } catch {
            await MainActor.run {
                self.error = handleLoginError(error as NSError)
                updateAlertState()
            }
        }
    }
    
    var loginState: LoginState {
        switch true {
        case isLoading: return .loadingLogo
        case isLoggedIn: return .loggedIn
        default: return .notLoggedIn
        }
    }
    
    // MARK: - Reset State
    func resetLoginState() {
        email = ""
        password = ""
        
        error = nil
        
        showAlert = false
        showErrorAlert = false
        isLoggedIn = false
        isSignIn = false
        
        mainViewModel.resetMainState()
    }
    
    // MARK: - Alert
    private func updateAlertState() {
        showAlert = error != nil
    }
    
    func getLoginErrorAlert() -> Alert {
        if let error {
            switch error {
            case .userNotVerified:
                return Alert(
                    title: Text("Verification Error"),
                    message: Text(error.errorDescription ?? ""),
                    dismissButton: .default(Text("OK"))
                )
                
            case .networkError:
                return Alert(
                    title: Text("Network Error"),
                    message: Text(error.errorDescription ?? ""),
                    dismissButton: .default(Text("OK"))
                )
                
            default:
                return Alert(
                    title: Text("Error"),
                    message: Text(error.errorDescription ?? ""),
                    dismissButton: .default(Text("OK"))
                )
            }
        } else {
            return commonErrorAlert()
        }
    }
    
    func commonErrorAlert() -> Alert {
        return Alert(
            title: Text("Error"),
            message: Text(
                "Something went wrong while processing the request. Try again."
            ),
            dismissButton: .default(Text("OK"))
        )
    }
    
    func getSessionAlert(onDismiss: @escaping () -> Void) -> Alert {
        return Alert(
            title: Text("Session Expired"),
            message: Text(error?.errorDescription ?? ""),
            dismissButton: .default(Text("OK"), action: onDismiss)
        )
    }
    
    func getOfflineAlert() -> Alert {
        return Alert(
            title: Text("Warning!"),
            message: Text(error?.errorDescription ?? ""),
            dismissButton: .default(Text("OK"))
        )
    }
    
    var alertType: AlertTypeLoginView {
        switch error {
        case .sessionExpired: return .sessionExpired
        case .offlineMode: return .offlineMode
        default: return .generic
        }
    }
    
    // MARK: - Button State
    func isLoginEnabled() -> Bool {
        !email.isEmpty && !password.isEmpty
    }
    
    // MARK: - Error
    private func handleLoginError(_ error: NSError) -> AuthError {
        if let authErrorCode = AuthErrorCode(rawValue: error.code) {
            switch authErrorCode {
            case .invalidEmail: return .invalidEmail
            case .networkError: return .networkError
            case .userDisabled: return .userNotVerified
            default: return .incorrectCredentials
            }
        }
        
        return .unknownError
    }
}

enum LoginState {
    case loadingLogo
    case loggedIn
    case notLoggedIn
}

enum AlertTypeLoginView {
    case sessionExpired
    case offlineMode
    case generic
}

#Preview {
    PreviewContentView.contentView
}

#Preview {
    PreviewLoginView.loginView
}
