//
//  EmailView.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 10.09.2026.
//

import SwiftUI

struct EmailView: View {
    @FocusState private var emailFocus: Bool?
    @State private var emailViewModel: EmailViewModel
    
    init(currentEmail: String = "") {
        _emailViewModel = State(
            initialValue: EmailViewModel(currentEmail: currentEmail)
        )
    }
    
    var body: some View {
        emailViewContentBody
            .navigationTitle("Email")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                emailViewToolbar
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollEdgeEffectHidden(for: .bottom)
            .alert(
                emailViewModel.alertTitle,
                isPresented: emailAlertBinding
            ) {
                alertActions
            } message: {
                Text(emailViewModel.alertMessage)
            }
            .task {
                emailViewModel.resetState()
                emailFocus = true
            }
    }
    
    private var emailViewContentBody: some View {
        Form {
            Section {
                LoginTextFieldView(
                    text: $emailViewModel.newEmail,
                    focus: $emailFocus,
                    focusCase: true,
                    placeholder: "New Email",
                    textContentType: .emailAddress,
                    submitLabel: .done,
                    onSubmit: {
                        Task {
                            await emailViewModel.changeEmail()
                        }
                    }
                )
            } footer: {
                Text(
                    "Enter a new email. A verification link will be sent to it."
                )
            }
        }
        .disabled(emailViewModel.isLoading)
    }
    
    @ToolbarContentBuilder
    private var emailViewToolbar: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            if emailViewModel.isLoading {
                ProgressView()
            } else {
                Button(role: .confirm) {
                    Task {
                        await emailViewModel.changeEmail()
                    }
                }
                .disabled(!emailViewModel.isFormValid)
            }
        }
    }
    
    private var emailAlertBinding: Binding<Bool> {
        Binding(
            get: { emailViewModel.alertType != nil },
            set: { if !$0 { emailViewModel.alertType = nil } }
        )
    }
    
    @ViewBuilder
    private var alertActions: some View {
        switch emailViewModel.alertType {
        case .password:
            SecureField("Current Password", text: $emailViewModel.password)
            
            Button(role: .cancel) {
                emailViewModel.password = ""
                emailViewModel.alertType = nil
            }
            
            Button(role: .confirm) {
                Task {
                    await emailViewModel.confirmChangeEmail()
                }
            }
            .keyboardShortcut(.defaultAction)
            .disabled(emailViewModel.password.isEmpty)
            
        case .error, .success:
            Button("OK") {
                emailViewModel.alertType = nil
            }
            
        case .none:
            EmptyView()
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
    NavigationStack {
        EmailView()
    }
}
