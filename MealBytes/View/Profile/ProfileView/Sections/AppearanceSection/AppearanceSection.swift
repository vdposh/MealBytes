//
//  AppearanceSection.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 19/07/2025.
//

import SwiftUI

struct AppearanceSection: View {
    @Environment(ThemeManager.self) var themeManager
    
    var body: some View {
        Section {
            AppearanceView(themeManager: themeManager)
        }
    }
}

#Preview {
    NavigationStack {
        AppearanceView(themeManager: ThemeManager())
    }
}

#Preview {
    PreviewProfileView.profileView
}

#Preview {
    PreviewContentView.contentView
}
