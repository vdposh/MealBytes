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
    var sessionError: AuthError?
    var isLoggedIn: Bool = false
    var isLoading: Bool = true
    var isSignIn: Bool = false
    
    private var signInError: AuthError?
    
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
        do {
            _ = try await firebaseAuth.refreshTokenAuth()
            let (email, isLoggedIn) = try await firestore
                .loadLoginDataFirestore()
            
            await MainActor.run {
                updateLoginState(
                    email: email,
                    isLoggedIn: firebaseAuth
                        .checkCurrentUserAuth() && isLoggedIn
                )
            }
        } catch {
            let authError = error as NSError
            if authError.domain == AuthErrors.domain,
               let code = AuthErrorCode(rawValue: authError.code),
               [
                .userDisabled,
                .userNotFound,
                .invalidUserToken,
                .userTokenExpired
               ]
                .contains(code) {
                await MainActor.run {
                    expireSession()
                }
                return
            }
            
            do {
                let (email, isLoggedIn) = try await firestore
                    .loadLoginDataFirestore()
                
                await MainActor.run {
                    updateLoginState(
                        email: email,
                        isLoggedIn: isLoggedIn,
                        isOffline: true
                    )
                }
            } catch {
                await MainActor.run {
                    guard isLoggedIn else { return }
                    if firebaseAuth.currentUserExists() {
                        sessionError = .sessionExpired
                    } else {
                        expireSession()
                    }
                }
            }
        }
    }
    
    private func updateLoginState(
        email: String,
        isLoggedIn: Bool,
        isOffline: Bool = false
    ) {
        guard sessionError != .sessionExpired else { return }
        
        guard firebaseAuth.currentUserExists() else {
            if self.isLoggedIn {
                expireSession()
            }
            return
        }
        
        self.email = email
        self.isLoggedIn = isLoggedIn
        if isOffline && isLoggedIn {
            sessionError = .offlineMode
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
            await showSignInAlert(for: .invalidEmail)
            return
        }
        
        do {
            let user = try await firebaseAuth.signInAuth(
                email: cleanedEmail,
                password: password
            )
            
            if !user.isEmailVerified {
                await showSignInAlert(for: .userNotVerified)
                return
            }
            
            do {
                try await firestore.saveLoginDataFirestore(
                    email: cleanedEmail,
                    isLoggedIn: true
                )
            } catch {
                await showSignInAlert(for: .networkError)
                return
            }
            
            await mainViewModel.loadMainData()
            
            await MainActor.run {
                signInError = nil
                sessionError = nil
                isLoggedIn = true
                showAlert = false
            }
        } catch {
            await showSignInAlert(for: handleLoginError(error as NSError))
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
    func expireSession() {
        email = ""
        password = ""
        isLoggedIn = false
        sessionError = .sessionExpired
    }
    
    func resetLoginState() {
        email = ""
        password = ""
        
        signInError = nil
        sessionError = nil
        
        showAlert = false
        isLoggedIn = false
        isSignIn = false
        
        mainViewModel.resetMainState()
    }
    
    // MARK: - Alert
    private func showSignInAlert(for error: AuthError) async {
        await MainActor.run {
            signInError = error
            showAlert = true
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
    
    // MARK: - UI Helper
    var signInAlertTitle: String {
        (signInError ?? .unknownError).alertTitle
    }
    
    var signInAlertMessage: String {
        (signInError ?? .unknownError).message
    }
}

enum LoginState {
    case loadingLogo
    case loggedIn
    case notLoggedIn
}

#Preview {
    PreviewContentView.contentView
}

#Preview {
    PreviewLoginView.loginView
}
