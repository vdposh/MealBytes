//
//  View(Hitbox)+Extensions.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 13/11/2026.
//

import ObjectiveC.runtime
import SwiftUI

extension View {
    func onReceiveSearchBarHitbox(
        onKeyboardHide: (() -> Void)? = nil
    ) -> some View {
        self.onReceive(
            NotificationCenter.default.publisher(
                for: UIResponder.keyboardWillShowNotification
            )
        ) { _ in
            FloatingBarFix.kbVisible = true
            FloatingBarFix.patch()
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: UIResponder.keyboardDidShowNotification
            )
        ) { _ in
            FloatingBarFix.wasKeyboardShown = true
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: UIResponder.keyboardWillHideNotification
            )
        ) { _ in
            if FloatingBarFix.wasKeyboardShown {
                FloatingBarFix.wasKeyboardShown = false
                onKeyboardHide?()
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: UIResponder.keyboardDidHideNotification
            )
        ) { _ in
            FloatingBarFix.kbVisible = false
            FloatingBarFix.wasKeyboardShown = false
        }
    }
}

@MainActor
private enum FloatingBarFix {
    static var kbVisible = false
    static var wasKeyboardShown = false
    private static var patched = Set<ObjectIdentifier>()
    
    static func patch() {
        UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.windows }
            .flatMap { $0 }
            .forEach(scan)
    }
    
    private static func scan(_ v: UIView) {
        let sel = #selector(UIView.hitTest(_:with:))
        if String(describing: type(of: v)).contains("FloatingBar"),
           let cls: AnyClass = object_getClass(v),
           patched.insert(ObjectIdentifier(cls)).inserted,
           let m = class_getInstanceMethod(cls, sel)
        {
            typealias HT = @convention(c) (
                AnyObject, Selector, CGPoint, UIEvent?
            ) -> UIView?
            let orig = unsafeBitCast(
                method_getImplementation(m),
                to: HT.self
            )
            let block:
            @convention(block) (
                AnyObject, CGPoint, UIEvent?
            ) -> UIView? = { obj, pt, ev in
                let ignore = MainActor.assumeIsolated {
                    guard let v = obj as? UIView,
                          String(describing: type(of: v))
                        .contains("FloatingBar"),
                          let w = v.window,
                          !kbVisible
                            else { return false }
                    let y = v.convert(pt, to: w).y
                    let top = w.safeAreaInsets.top + 64
                    let bottom = w.bounds.height - w.safeAreaInsets.bottom
                    - 64
                    return y > top && y < bottom
                }
                return ignore ? nil : orig(obj, sel, pt, ev)
            }
            class_replaceMethod(
                cls,
                sel,
                imp_implementationWithBlock(block),
                method_getTypeEncoding(m)
            )
        }
        v.subviews.forEach(scan)
    }
}
