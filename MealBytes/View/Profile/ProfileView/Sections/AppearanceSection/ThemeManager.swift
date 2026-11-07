//
//  ThemeManager.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 05/06/2025.
//

import SwiftUI
import Observation

@Observable
final class ThemeManager {
    private static let selectedThemeKey = "selectedTheme"
    
    var selectedTheme: ThemeMode {
        didSet {
            UserDefaults.standard.set(
                selectedTheme.rawValue,
                forKey: Self.selectedThemeKey
            )
        }
    }
    
    var appliedColorScheme: ColorScheme? {
        switch selectedTheme {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }
    
    init() {
        let raw = UserDefaults.standard.string(
            forKey: Self.selectedThemeKey
        )
        self.selectedTheme = raw.flatMap(ThemeMode.init(rawValue:)) ?? .system
    }
}

enum ThemeMode: String, CaseIterable {
    case light
    case dark
    case system
    
    var themeName: String {
        switch self {
        case .light: "Light"
        case .dark: "Dark"
        case .system: "System"
        }
    }
}

#Preview {
    PreviewContentView.contentView
}

#Preview {
    PreviewProfileView.profileView
}

#Preview {
    PreviewLoginView.loginView
}
