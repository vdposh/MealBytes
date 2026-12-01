//
//  MealBytesApp.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 06/03/2025.
//

import SwiftUI
import FirebaseCore
import FirebaseAuth

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [
            UIApplication.LaunchOptionsKey: Any
        ]? = nil
    ) -> Bool {
        FirebaseApp.configure()
        return true
    }
}

@main
struct MealBytesApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var systemColorScheme
    
    @State private var mainViewModel: MainViewModel
    @State private var loginViewModel: LoginViewModel
    @State private var profileViewModel: ProfileViewModel
    @State private var themeManager: ThemeManager
    
    init() {
        let mainViewModel = MainViewModel()
        let loginViewModel = LoginViewModel(mainViewModel: mainViewModel)
        let profileViewModel = ProfileViewModel(
            loginViewModel: loginViewModel,
            mainViewModel: mainViewModel
        )
        let themeManager = ThemeManager()
        
        _mainViewModel = State(initialValue: mainViewModel)
        _loginViewModel = State(initialValue: loginViewModel)
        _profileViewModel = State(initialValue: profileViewModel)
        _themeManager = State(initialValue: themeManager)
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView(
                loginViewModel: loginViewModel,
                mainViewModel: mainViewModel,
                profileViewModel: profileViewModel
            )
            .environment(themeManager)
            .preferredColorScheme(themeManager.appliedColorScheme)
            .onChange(of: scenePhase) {
                if scenePhase == .active {
                    mainViewModel.refreshDay()
                    
                    Task {
                        await loginViewModel.loadLoginData()
                        
                        if loginViewModel.isLoggedIn {
                            await profileViewModel.loadProfileData()
                        }
                        
                        try? await TokenManager.shared.fetchToken()
                    }
                }
            }
        }
    }
}

#Preview {
    PreviewContentView.contentView
}
