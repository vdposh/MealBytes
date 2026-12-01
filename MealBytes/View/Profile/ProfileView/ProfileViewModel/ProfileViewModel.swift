//
//  ProfileViewModel.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 30/03/2025.
//

import SwiftUI
import FirebaseAuth
import OSLog
import Observation

@Observable
final class ProfileViewModel {
    var email: String?
    var deleteConfirmationText: String = ""
    var alertContent: AlertContentProfile?
    var energyUnit: EnergyUnit = .kcal
    var showAlert: Bool = false
    var displayGoals: Bool = true
    var isDeletingAccount: Bool = false
    
    @ObservationIgnored let loginViewModel: LoginViewModel
    
    @ObservationIgnored private let firestore:
    FirebaseFirestoreProtocol = FirebaseFirestore()
    @ObservationIgnored private let firebaseAuth:
    FirebaseAuthProtocol = FirebaseAuth()
    @ObservationIgnored let mainViewModel: MainViewModelProtocol
    
    init(
        loginViewModel: LoginViewModel,
        mainViewModel: MainViewModelProtocol
    ) {
        self.loginViewModel = loginViewModel
        self.mainViewModel = mainViewModel
    }
    
    // MARK: - Load Profile Data
    func loadProfileData() async {
        guard let user = Auth.auth().currentUser else {
            await MainActor.run {
                email = nil
                if loginViewModel.isLoggedIn {
                    loginViewModel.expireSession()
                }
            }
            
            return
        }
        
        await MainActor.run {
            email = user.email
            displayGoals = mainViewModel.displayGoals
            energyUnit = mainViewModel.energyUnit
        }
    }
    
    // MARK: - Goals
    func setDisplayGoals(_ display: Bool) async {
        await MainActor.run {
            displayGoals = display
        }
        
        await mainViewModel.setDisplayGoals(display)
    }
    
    // MARK: - Energy Unit
    func setEnergyUnit(_ unit: EnergyUnit) async {
        await MainActor.run {
            energyUnit = unit
        }
        
        await mainViewModel.setEnergyUnit(unit)
    }
    
    // MARK: - Sign Out
    func signOut() {
        do {
            try firebaseAuth.signOutAuth()
            
            Task {
                do {
                    try await firestore.deleteLoginDataFirestore()
                } catch {
                    Logger.profile
                        .error(
                            "deleteLoginData (signOut) failed: \(error.localizedDescription)"
                        )
                }
            }
            
            resetProfileState()
        } catch {
            Logger.profile
                .error("signOutAuth failed: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Delete Account
    private func deleteAccount() async {
        await MainActor.run {
            isDeletingAccount = true
        }
        
        do {
            try await firebaseAuth.deleteAccountAuth()
            
            do {
                try await firestore.deleteLoginDataFirestore()
            } catch {
                Logger.profile
                    .error(
                        "deleteLoginData (deleteAccount) failed: \(error.localizedDescription)"
                    )
            }
            
            resetProfileState()
        } catch {
            Logger.profile
                .error(
                    "deleteAccountAuth failed: \(error.localizedDescription)"
                )
        }
        
        await MainActor.run {
            isDeletingAccount = false
        }
    }
    
    // MARK: - Alert
    func prepareAlert(for type: AlertTypeProfileView) {
        deleteConfirmationText = ""
        alertContent = AlertContentProfile(type: type)
        showAlert = true
    }
    
    func handleProfileAlertAction() async {
        guard let alertType = alertContent?.type else { return }
        
        switch alertType {
        case .signOut:
            signOut()
            
        case .deleteAccount:
            await deleteAccount()
        }
    }
    
    // MARK: - Reset State
    private func resetProfileState() {
        alertContent = nil
        
        deleteConfirmationText = ""
        
        showAlert = false
        isDeletingAccount = false
        
        loginViewModel.resetLoginState()
    }
    
    // MARK: - UI Helper
    var alertBinding: Binding<Bool> {
        Binding(
            get: { self.showAlert },
            set: { if !$0 { self.showAlert = false } }
        )
    }
    
    var isLoggedIn: Bool {
        !(email ?? "").isEmpty
    }
    
    var alertTitle: String {
        alertContent?.title ?? "Alert"
    }
    
    var alertMessage: String {
        alertContent?.message ?? ""
    }
    
    var destructiveTitle: String {
        alertContent?.destructiveTitle ?? "Confirm"
    }
    
    var isDeleteConfirmed: Bool {
        deleteConfirmationText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() == "delete"
    }
}

#Preview {
    PreviewContentView.contentView
}
