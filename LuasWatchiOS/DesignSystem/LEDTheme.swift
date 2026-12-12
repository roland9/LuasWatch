//
//  LEDTheme.swift
//  LuasWatchiOS
//

import LuasAPI
import SwiftUI

enum LEDTheme {
  // MARK: - Industrial Dark Transit Palette (No official Luas purple/branding)
  static let appBackground = Color(red: 0.047, green: 0.055, blue: 0.071)       // #0C0E12
  static let cardSurface = Color(red: 0.086, green: 0.102, blue: 0.125)         // #161A20
  static let cardSurfaceElevated = Color(red: 0.118, green: 0.137, blue: 0.169) // #1E232B
  static let cardStroke = Color(red: 0.165, green: 0.192, blue: 0.235)          // #2A313C

  // MARK: - Recessed LED Platform Sign Housing
  static let boardHousing = Color(red: 0.102, green: 0.114, blue: 0.137)        // #1A1D23
  static let boardBezelHighlight = Color.white.opacity(0.10)
  static let boardRecess = Color(red: 0.027, green: 0.031, blue: 0.039)         // #07080A
  static let boardDivider = Color(red: 1.0, green: 0.76, blue: 0.04).opacity(0.22)

  // MARK: - Amber LED Phosphor Typography
  static let ledAmber = Color(red: 1.0, green: 0.761, blue: 0.039)              // #FFC20A
  static let ledAmberBright = Color(red: 1.0, green: 0.894, blue: 0.369)        // #FFE45E
  static let ledAmberMuted = Color(red: 1.0, green: 0.761, blue: 0.039).opacity(0.45)
  static let ledAlert = Color(red: 1.0, green: 0.435, blue: 0.227)              // #FF6F3A
  static let ledLiveGreen = Color(red: 0.20, green: 0.84, blue: 0.48)

  // MARK: - Functional Route Indicators Only
  static func lineColor(for route: Route) -> Color {
    switch route {
    case .red: Color("luasRed")
    case .green: Color("luasGreen")
    }
  }

  static func lineLabel(for route: Route) -> String {
    switch route {
    case .red: "Red Line"
    case .green: "Green Line"
    }
  }
}

/// Renders the recessed obsidian LED matrix housing with a subtle dot-matrix pixel grid.
struct LEDMatrixBackground: View {
  var cornerRadius: CGFloat = 14

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        .fill(LEDTheme.boardRecess)

      // Subtle LED dot-matrix texture rendered cheaply via Canvas
      Canvas { context, size in
        let spacing: CGFloat = 5.5
        let dotSize: CGFloat = 1.6
        let dotColor = Color.white.opacity(0.035)
        var y: CGFloat = 3
        while y < size.height - 2 {
          var x: CGFloat = 3
          while x < size.width - 2 {
            let rect = CGRect(x: x, y: y, width: dotSize, height: dotSize)
            context.fill(Path(ellipseIn: rect), with: .color(dotColor))
            x += spacing
          }
          y += spacing
        }
      }
      .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
      .allowsHitTesting(false)

      // Subtle inner glass reflection & recessed edge
      RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        .strokeBorder(
          LinearGradient(
            colors: [
              Color.black.opacity(0.9),
              Color.white.opacity(0.08)
            ],
            startPoint: .top,
            endPoint: .bottom
          ),
          lineWidth: 1.2
        )
    }
  }
}

/// Applies authentic glowing amber LED phosphor styling to monospaced text.
struct LEDPhosphorModifier: ViewModifier {
  var color: Color = LEDTheme.ledAmber
  var glowRadius: CGFloat = 4
  var isDimmed: Bool = false

  func body(content: Content) -> some View {
    content
      .foregroundStyle(isDimmed ? color.opacity(0.45) : color)
      .shadow(
        color: isDimmed ? .clear : color.opacity(0.42),
        radius: glowRadius,
        x: 0,
        y: 0
      )
  }
}

extension View {
  func ledPhosphor(
    color: Color = LEDTheme.ledAmber,
    glowRadius: CGFloat = 4,
    isDimmed: Bool = false
  ) -> some View {
    modifier(LEDPhosphorModifier(color: color, glowRadius: glowRadius, isDimmed: isDimmed))
  }
}

/// Compact pill identifying Red Line or Green Line without official logos.
struct LineBadge: View {
  let route: Route
  var compact: Bool = false

  var body: some View {
    HStack(spacing: 5) {
      Circle()
        .fill(LEDTheme.lineColor(for: route))
        .frame(width: compact ? 7 : 8, height: compact ? 7 : 8)
      Text(compact ? (route == .red ? "RED" : "GREEN") : LEDTheme.lineLabel(for: route).uppercased())
        .font(.system(size: compact ? 10 : 11, weight: .bold, design: .monospaced))
        .tracking(0.6)
    }
    .foregroundStyle(.white.opacity(0.92))
    .padding(.horizontal, compact ? 7 : 9)
    .padding(.vertical, compact ? 3 : 4)
    .background(
      Capsule()
        .fill(LEDTheme.lineColor(for: route).opacity(0.20))
        .overlay(
          Capsule()
            .strokeBorder(LEDTheme.lineColor(for: route).opacity(0.55), lineWidth: 1)
        )
    )
  }
}
