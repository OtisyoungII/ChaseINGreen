//
//  AppTheme.swift
//  ChaseINGreen
//
//  Created by Otis Young.
//

import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

enum AppKeyboard {
    static func dismiss() {
        #if os(iOS)
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
        #elseif os(macOS)
        NSApp.keyWindow?.makeFirstResponder(nil)
        #endif
    }
}

enum AppTheme {
    #if os(macOS)
    static let desktopCompactTitle = Font.title3.bold()
    #else
    static let desktopCompactTitle = Font.largeTitle.bold()
    #endif
    static let gold = Color(red: 0.86, green: 0.65, blue: 0.25)
    static let softGold = Color(red: 0.98, green: 0.84, blue: 0.48)
    static let richGold = Color(red: 1.00, green: 0.72, blue: 0.20)

    static let deepBlack = Color(red: 0.025, green: 0.025, blue: 0.035)
    #if os(macOS)
    // Desktop surfaces follow the window appearance; fixed black remains a
    // contrast color for gold badges rather than an application background.
    static let midnight = Color(nsColor: .windowBackgroundColor)
    static let cardBlack = Color(nsColor: .controlBackgroundColor)
    static let primaryText = Color(nsColor: .labelColor)
    static let secondaryText = Color(nsColor: .secondaryLabelColor)
    static let mutedText = Color(nsColor: .secondaryLabelColor)
    static let faintText = Color(nsColor: .tertiaryLabelColor)
    static let fieldText = Color(nsColor: .textColor)
    static let fieldBackground = Color(nsColor: .textBackgroundColor)
    static let fieldPlaceholder = Color(nsColor: .placeholderTextColor)
    #else
    static let midnight = Color(red: 0.055, green: 0.055, blue: 0.075)
    static let cardBlack = Color(red: 0.10, green: 0.10, blue: 0.13)
    static let primaryText = Color.white
    static let secondaryText = Color.white.opacity(0.86)
    static let mutedText = Color.white.opacity(0.72)
    static let faintText = Color.white.opacity(0.58)
    static let fieldText = Color.black
    static let fieldBackground = Color.white
    static let fieldPlaceholder = Color.black.opacity(0.45)
    #endif
    static let cardStroke = gold.opacity(0.42)

    static let success = Color(red: 0.32, green: 0.86, blue: 0.40)
    static let danger = Color(red: 1.00, green: 0.32, blue: 0.32)
    static let warning = Color(red: 1.00, green: 0.62, blue: 0.22)

    static let bodyFont = Font.system(size: 17, weight: .semibold, design: .rounded)
    static let captionFont = Font.system(size: 15, weight: .semibold, design: .rounded)
    static let headlineFont = Font.system(size: 21, weight: .bold, design: .rounded)
    static let titleFont = Font.system(size: 30, weight: .black, design: .rounded)
    
    #if os(macOS)
    static let background = Color(nsColor: .windowBackgroundColor)
    #else
    static let background = deepBlack
    #endif
    static let cardBackground = cardBlack
}

struct AppBackground<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ZStack {
            #if os(macOS)
            AppTheme.background.ignoresSafeArea()
            #else
            LinearGradient(
                colors: [
                    AppTheme.deepBlack,
                    AppTheme.midnight,
                    Color(red: 0.10, green: 0.075, blue: 0.025)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [
                    AppTheme.gold.opacity(0.20),
                    .clear
                ],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 420
            )
            .ignoresSafeArea()

            #endif

            content
                .foregroundStyle(AppTheme.primaryText)
        }
        #if !os(macOS)
        .preferredColorScheme(.dark)
        #endif
    }
}

struct AppCardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding()
            .background(
                LinearGradient(
                    colors: [
                        .white.opacity(0.13),
                        .white.opacity(0.055),
                        AppTheme.gold.opacity(0.08)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay {
                RoundedRectangle(cornerRadius: 22)
                    .stroke(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.24),
                                AppTheme.cardStroke,
                                .white.opacity(0.08)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.2
                    )
            }
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .shadow(color: AppTheme.gold.opacity(0.12), radius: 14, x: 0, y: 8)
    }
}

struct AppSectionTitle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(AppTheme.headlineFont)
            .foregroundStyle(AppTheme.softGold)
            .shadow(color: .black.opacity(0.75), radius: 1, x: 1, y: 2)
    }
}

struct AppReadableText: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(AppTheme.bodyFont)
            .foregroundStyle(AppTheme.secondaryText)
    }
}

struct AppTextFieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .foregroundStyle(AppTheme.fieldText)
            .tint(AppTheme.gold)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(AppTheme.fieldBackground)
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(AppTheme.gold.opacity(0.35), lineWidth: 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

extension View {
    func appCard() -> some View {
        modifier(AppCardBackground())
    }

    func appSectionTitle() -> some View {
        modifier(AppSectionTitle())
    }

    func appReadableText() -> some View {
        modifier(AppReadableText())
    }

    func appTextField() -> some View {
        modifier(AppTextFieldStyle())
    }
}

// Native desktop uses hardware text input and window titles; iOS retains its
// original keyboard and navigation behavior. These helpers carry no trade state.
enum AppInputCapitalization { case never, words, characters }

extension View {
    @ViewBuilder func appInlineNavigationTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
    @ViewBuilder func appDecimalKeyboard() -> some View {
        #if os(iOS)
        keyboardType(.decimalPad)
        #else
        self
        #endif
    }
    @ViewBuilder func appInputCapitalization(_ mode: AppInputCapitalization) -> some View {
        #if os(iOS)
        switch mode {
        case .never: textInputAutocapitalization(.never)
        case .words: textInputAutocapitalization(.words)
        case .characters: textInputAutocapitalization(.characters)
        }
        #else
        self
        #endif
    }
}


enum AppToolbar {
    static var leading: ToolbarItemPlacement {
        #if os(macOS)
        .navigation
        #else
        .topBarLeading
        #endif
    }
    static var trailing: ToolbarItemPlacement {
        #if os(macOS)
        .primaryAction
        #else
        .topBarTrailing
        #endif
    }
    static var secondary: ToolbarItemPlacement {
        #if os(macOS)
        .automatic
        #else
        .bottomBar
        #endif
    }
}

extension View {
    @ViewBuilder func appExpandedChart<Chart: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Chart) -> some View {
        #if os(macOS)
        sheet(isPresented: isPresented) { content().frame(minWidth: 800, minHeight: 600) }
        #else
        fullScreenCover(isPresented: isPresented, content: content)
        #endif
    }
}
