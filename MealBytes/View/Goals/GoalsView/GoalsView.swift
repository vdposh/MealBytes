//
//  GoalsView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 24/03/2025.
//

import SwiftUI

struct GoalsView: View {
    @FocusState private var customFocus: CustomIntakeFocus?
    @FocusState private var macrosFocus: MacronutrientsFocus?
    @Environment(\.dismiss) private var dismiss
    
    @Bindable var goalsViewModel: GoalsViewModel
    
    private let customOrder: [CustomIntakeFocus] = [
        .calories, .fat, .carbohydrate, .protein
    ]
    
    private let macrosOrder: [MacronutrientsFocus] = [
        .fat, .carbohydrate, .protein
    ]
    
    var body: some View {
        goalsViewContentBody
            .navigationTitle("Goals")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                goalsViewToolbar
            }
            .safeAreaInset(edge: .bottom) {
                keyboardToolbar
            }
            .interactiveDismissDisabled(goalsViewModel.hasUnsavedChanges)
            .onChange(of: goalsViewModel.currentEditingSnapshot) {
                goalsViewModel.refreshHasUnsavedChanges()
            }
            .navigationDestination(
                isPresented: $goalsViewModel.showIntakeSource
            ) {
                IntakeSourceView(goalsViewModel: goalsViewModel)
            }
            .task {
                goalsViewModel.beginEditing()
            }
    }
    
    // MARK: - Content
    private var goalsViewContentBody: some View {
        Form {
            goalsViewBuilder
            intakeSourceSection
        }
    }

    @ViewBuilder
    private var goalsViewBuilder: some View {
        switch goalsViewModel.selectedIntakeSource {
        case .personal:
            if let personalIntakeViewModel = goalsViewModel
                .personalIntakeViewModel as? PersonalIntakeViewModel {
                PersonalIntakeView(
                    personalIntakeViewModel: personalIntakeViewModel
                )
            }
        case .macros:
            if let macrosIntakeViewModel = goalsViewModel
                .macrosIntakeViewModel as? MacrosIntakeViewModel {
                MacrosIntakeView(
                    focus: $macrosFocus,
                    macrosIntakeViewModel: macrosIntakeViewModel
                )
            }
        case .custom:
            if let customIntakeViewModel = goalsViewModel
                .customIntakeViewModel as? CustomIntakeViewModel {
                CustomIntakeView(
                    customIntakeViewModel: customIntakeViewModel,
                    focus: $customFocus
                )
            }
        }
    }
    
    private var intakeSourceSection: some View {
        Section {
            Button {
                goalsViewModel.showIntakeSource = true
                macrosFocus = nil
                customFocus = nil
            } label: {
                LabeledContent {
                    HStack(spacing: 10) {
                        Text(goalsViewModel.selectedIntakeSource.title)
                            .lineLimit(1)
                        
                        Image(systemName: "chevron.right")
                            .font(.footnote)
                            .fontWeight(.bold)
                            .foregroundStyle(Color(.placeholderText))
                            .padding(.trailing, 2)
                    }
                } label: {
                    Label {
                        Text("Goal Source")
                            .foregroundStyle(Color.primary)
                    } icon: {
                        Image(systemName: "target")
                            .fontWeight(.medium)
                            .foregroundStyle(.customRed)
                    }
                }
            }
        }
    }
    
    // MARK: - Toolbar
    @ToolbarContentBuilder
    private var goalsViewToolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") {
                goalsViewModel.refreshHasUnsavedChanges()
                if goalsViewModel.hasUnsavedChanges {
                    goalsViewModel.showDiscardConfirmation = true
                } else {
                    dismiss()
                }
            }
            .confirmationDialog(
                "",
                isPresented: $goalsViewModel.showDiscardConfirmation
            ) {
                Button("Discard Changes", role: .destructive) {
                    goalsViewModel.discardUnsavedChanges()
                    dismiss()
                }
            } message: {
                Text("Do you want to discard your goal changes")
            }
        }
        
        ToolbarItem(placement: .confirmationAction) {
            Button(role: .confirm) {
                Task {
                    await goalsViewModel.saveSelected()
                    dismiss()
                }
            }
            .disabled(!goalsViewModel.isSelectedValid)
        }
    }
    
    // MARK: - SafeArea
    @ViewBuilder
    private var keyboardToolbar: some View {
        switch goalsViewModel.selectedIntakeSource {
        case .custom:
            buildKeyboardToolbar(
                current: customFocus,
                ordered: customOrder,
                normalize: goalsViewModel.normalizeSelected,
                set: { customFocus = $0 }
            )
        case .macros:
            buildKeyboardToolbar(
                current: macrosFocus,
                ordered: macrosOrder,
                normalize: goalsViewModel.normalizeSelected,
                set: { macrosFocus = $0 }
            )
        case .personal:
            EmptyView()
        }
    }
}

#Preview {
    PreviewContentView.contentView
}
