//
//  ContentView.swift
//  Text Scroller
//
//  Created by Jack Mangano on 5/1/25.
//

import SwiftUI
import AppKit
import Combine

// MARK: - Visual Effect Blur for macOS
struct VisualEffectBlur: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .sidebar
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.state = .active
    }
}

/// Main view that shows an endlessly scrolling line of text.
/// A detachable Settings sheet lets you adjust appearance and behaviour in‑app.
struct ContentView: View {
    // MARK: ‑ Public adjustable properties
    @State private var displayText: String = "Sample Scrolling Text"
    @State private var fontSize: CGFloat = 48
    @State private var selectedFontName: String = NSFont.systemFont(ofSize: 12).fontName
    @State private var kerning: CGFloat = 0
    @State private var textColor: Color = .white
    @State private var backgroundColor: Color = .black
    @State private var backgroundOpacity: Double = 1.0
    @State private var blurRadius: CGFloat = 0
    @State private var seamless: Bool = true
    
    // MARK: ‑ Animation state
    @State private var animationOffset: CGFloat = 0
    @State private var textWidth: CGFloat = 0
    @State private var containerWidth: CGFloat = 0
    let animationSpeed: CGFloat = 40    // points per second
    
    // MARK: ‑ Private
    @State private var showingSettings: Bool = false
    
    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Frosted glass blur of whatever is behind the window
                VisualEffectBlur()
                    .ignoresSafeArea()
                    .opacity(blurRadius / 30)  // map blur slider (0-30) to opacity (0-1)
                
                // Solid color overlay
                backgroundColor
                    .opacity(backgroundOpacity)
                    .ignoresSafeArea()
                
                // Scrolling text
                scrollingText
                    .onAppear {
                        containerWidth = geo.size.width
                        startAnimation()
                    }
                    .onChange(of: geo.size.width) { newW in
                        containerWidth = newW
                    }
                    .onChange(of: geo.size.height) { newH in
                        // Scale font to window height (diagonal resize)
                        fontSize = max(10, newH * 0.65)
                    }
            }
            .toolbar {
                ToolbarItem {
                    Button("Settings") { showingSettings.toggle() }
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView(
                    displayText: $displayText,
                    fontSize: $fontSize,
                    selectedFontName: $selectedFontName,
                    kerning: $kerning,
                    textColor: $textColor,
                    backgroundColor: $backgroundColor,
                    backgroundOpacity: $backgroundOpacity,
                    blurRadius: $blurRadius,
                    seamless: $seamless
                )
                .frame(width: 420)
                .padding()
            }
            .onAppear { makeWindowTransparent() }
        }
    }
    
    // MARK: ‑ Scrolling text builder
    private var scrollingText: some View {
        let font = Font.custom(selectedFontName, size: fontSize)
        
        return HStack(spacing: seamless ? 0 : containerWidth) {
            // Two copies so that one can follow the other
            ForEach(0..<2, id: \.self) { _ in
                Text(displayText)
                    .font(font)
                    .kerning(kerning)
                    .foregroundColor(textColor)
                    .fixedSize()
                    .background(
                        GeometryReader { proxy in
                            Color.clear
                                .onAppear { textWidth = proxy.size.width }
                        }
                    )
            }
        }
        .offset(x: animationOffset)
        .onReceive(timer) { _ in
            guard textWidth > 0 else { return }
            animationOffset -= animationSpeed / 60
            let loopDistance = textWidth + (seamless ? 0 : containerWidth)
            if abs(animationOffset) >= loopDistance {
                animationOffset = 0
            }
        }
        .onChange(of: seamless) { _ in animationOffset = 0 }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .clipped()
    }
    
    // 60 fps timer publisher
    private var timer: Publishers.Autoconnect<Timer.TimerPublisher> {
        Timer.publish(every: 1 / 60, on: .main, in: .common).autoconnect()
    }
    
    private func startAnimation() { animationOffset = 0 }
    
    /// Make the NSWindow transparent so capture tools like OBS retain alpha.
    private func makeWindowTransparent() {
        DispatchQueue.main.async {
            if let window = NSApp.keyWindow {
                window.isOpaque = false
                window.backgroundColor = .clear
                window.titlebarAppearsTransparent = true
                window.titleVisibility = .hidden
                window.styleMask.insert(.fullSizeContentView)
            }
        }
    }
}

// MARK: ‑ Settings sheet
struct SettingsView: View {
    @Binding var displayText: String
    @Binding var fontSize: CGFloat
    @Binding var selectedFontName: String
    @Binding var kerning: CGFloat
    @Binding var textColor: Color
    @Binding var backgroundColor: Color
    @Binding var backgroundOpacity: Double
    @Binding var blurRadius: CGFloat
    @Binding var seamless: Bool
    
    var body: some View {
        Form {
            TextField("Scrolling Text", text: $displayText)
            HStack {
                Text("Font Size")
                Slider(value: $fontSize, in: 10...300)
                Text(Int(fontSize).description)
            }
            FontFamilyPicker(selectedFontName: $selectedFontName)
            HStack {
                Text("Kerning")
                Slider(value: $kerning, in: -5...15, step: 0.5)
                Text(String(format: "%.1f", kerning))
            }
            ColorPicker("Text Color", selection: $textColor)
            ColorPicker("Background Color", selection: $backgroundColor)
            HStack {
                Text("BG Opacity")
                Slider(value: $backgroundOpacity, in: 0...1)
            }
            HStack {
                Text("Blur")
                Slider(value: $blurRadius, in: 0...30)
            }
            Toggle("Seamless Looping", isOn: $seamless)
        }
    }
}

// MARK: ‑ Simple SwiftUI Font Family Picker
struct FontFamilyPicker: View {
    @Binding var selectedFontName: String
    private let families: [String] = NSFontManager.shared.availableFontFamilies.sorted()
    
    var body: some View {
        Picker("Font", selection: $selectedFontName) {
            ForEach(families, id: \.self) { family in
                Text(family)
                    .font(.custom(family, size: 14))   // display using the font itself
                    .tag(family)
            }
        }
        .pickerStyle(.menu)        // menu style works across macOS; change if you prefer
        .frame(height: 120)        // give it some room to spin
    }
}

// MARK: ‑ Preview
#Preview {
    ContentView()
}
