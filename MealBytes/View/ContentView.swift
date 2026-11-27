//
//  ContentView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 30/03/2025.
//

import SwiftUI
import FirebaseAuth

struct ContentView: View {
    @Bindable var loginViewModel: LoginViewModel
    var mainViewModel: MainViewModel
    var profileViewModel: ProfileViewModel
    
    var body: some View {
        ZStack(alignment: .bottom) {
            switch loginViewModel.loginState {
            case .loadingLogo:
                LoginLogoView()
                
            case .loggedIn:
                TabBarView(
                    profileViewModel: profileViewModel,
                    mainViewModel: mainViewModel
                )
                
            case .notLoggedIn:
                NavigationStack {
                    LoginView(loginViewModel: loginViewModel)
                }
            }
        }
        .alert(
            loginViewModel.sessionError?.alertTitle ??
            AppError.genericAlertTitle,
            item: $loginViewModel.sessionError
        ) { error in
            if error == .sessionExpired {
                Button("OK", action: profileViewModel.signOut)
            }
        } message: { error in
            Text(error.message)
        }
        .task {
            await loginViewModel.loadData()
        }
    }
}

#Preview {
    PreviewContentView.contentView
}
