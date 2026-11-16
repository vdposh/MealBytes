//
//  AppearanceView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 30.03.2026.
//

import SwiftUI

struct AppearanceView: View {
    var themeManager: ThemeManager
    
    var body: some View {
        Picker("Appearance", selection: Binding(
            get: { themeManager.selectedTheme },
            set: { themeManager.selectedTheme = $0 }
        )) {
            ForEach(ThemeMode.allCases, id: \.self) { theme in
                Text(theme.themeName).tag(theme)
            }
        }
    }
}

#Preview {
    NavigationStack {
        AppearanceView(themeManager: ThemeManager())
    }
}
