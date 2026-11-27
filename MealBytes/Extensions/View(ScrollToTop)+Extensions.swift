//
//  View(ScrollToTop)+Extensions.swift
//  MealBytes
//
//  Created by Vlad Posherstnik on 10.06.2026.
//

import SwiftUI
import UIKit

extension View {
    func scrollToTop<Value: Equatable>(onChangeOf value: Value) -> some View {
        overlay(alignment: .topLeading) {
            ScrollToTopTrigger(value: value)
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
        }
    }
}

private struct ScrollToTopTrigger<Value: Equatable>: UIViewRepresentable {
    let value: Value
    
    func makeUIView(context: Context) -> TriggerView {
        let view = TriggerView(frame: .zero)
        view.lastValue = value
        view.isUserInteractionEnabled = false
        return view
    }
    
    func updateUIView(_ view: TriggerView, context: Context) {
        guard view.lastValue != value else { return }
        view.lastValue = value
        
        // Defer scrolling until after updateUIView returns.
        Task { [weak view] in
            guard let view,
                  view.lastValue == value,
                  let window = view.window else { return }
            
            var container = view.superview
            while let ancestor = container, ancestor !== window {
                if let scrollView = ancestor.findScrollView() {
                    scrollView.scrollToTop()
                    return
                }
                container = ancestor.superview
            }
        }
    }
    
    final class TriggerView: UIView {
        var lastValue: Value?
    }
}

extension UIScrollView {
    func scrollToTop(animated: Bool = true) {
        let topOffset = CGPoint(
            x: contentOffset.x,
            y: -adjustedContentInset.top
        )
        setContentOffset(topOffset, animated: animated)
    }
}

extension UIView {
    func findScrollView() -> UIScrollView? {
        if let scrollView = self as? UIScrollView {
            return scrollView
        }
        
        for subview in subviews {
            if let scrollView = subview.findScrollView() {
                return scrollView
            }
        }
        return nil
    }
}
