//
//  ContentView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 30/03/2025.
//

import SwiftUI
import FirebaseAuth

struct ContentView: View {
    var loginViewModel: LoginViewModel
    var mainViewModel: MainViewModel
    var profileViewModel: ProfileViewModel
    
    var body: some View {
        ZStack(alignment: .bottom) {
            switch loginViewModel.loginState {
            case .loadingLogo:
                LoginLogoView()
                
            case .loggedIn:
                TabBarView(
                    loginViewModel: loginViewModel,
                    profileViewModel: profileViewModel,
                    mainViewModel: mainViewModel
                )
                
            case .notLoggedIn:
                NavigationStack {
                    LoginView(loginViewModel: loginViewModel)
                }
            }
        }
        .task {
            await loginViewModel.loadData()
        }
    }
}

#Preview {
    PreviewContentView.contentView
}
