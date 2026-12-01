//
//  View(ScrollToTop)+Extensions.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 10.06.2026.
//

import SwiftUI
import UIKit

extension View {
    func scrollToTop<Value: Equatable>(
        onChangeOf value: Value,
        inSheet: Bool = false
    ) -> some View {
        onChange(of: value) {
            guard let root = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive })?
                .keyWindow?.rootViewController else { return }
            
            let controller = inSheet ?
            root.presentedViewController ?? root
            : root
            controller.viewIfLoaded?.findScrollView()?.scrollToTop()
        }
    }
}

private extension UIScrollView {
    func scrollToTop() {
        let topOffset = CGPoint(
            x: contentOffset.x,
            y: -adjustedContentInset.top
        )
        setContentOffset(topOffset, animated: true)
    }
}

private extension UIView {
    func findScrollView() -> UIScrollView? {
        if let scrollView = self as? UIScrollView {
            return scrollView
        }
        
        for subview in subviews where !subview.isHidden {
            if let scrollView = subview.findScrollView() {
                return scrollView
            }
        }
        return nil
    }
}
