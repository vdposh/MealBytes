//
//  TabBarView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 22/03/2025.
//

import SwiftUI

struct TabBarView: View {
    @State private var selectedTab: Tabs = .diary
    @Bindable var profileViewModel: ProfileViewModel
    var mainViewModel: MainViewModel
    
    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Diary", systemImage: "book.closed.fill", value: .diary) {
                NavigationStack {
                    MainView(mainViewModel: mainViewModel)
                }
            }
            
            Tab("Settings", systemImage: "gear", value: .settings) {
                NavigationStack {
                    ProfileView(profileViewModel: profileViewModel)
                }
            }
        }
        .disabled(profileViewModel.isDeletingAccount)
        .task {
            await profileViewModel.loadProfileData()
        }
    }
}

enum Tabs {
    case diary, settings, search
}

#Preview {
    PreviewContentView.contentView
}
