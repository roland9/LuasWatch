//
//  LEDTickerView.swift
//  LuasWatchiOS
//

import SwiftUI

/// Renders the live service message returned by the Luas XML feed in the bottom LED slot,
/// smoothly scrolling horizontally when the message is wider than the board.
struct LEDTickerView: View {
  let message: String

  @State private var textWidth: CGFloat = 0
  private let gap: CGFloat = 24

  private var cleanedMessage: String {
    message.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var isAlertMessage: Bool {
    let lower = cleanedMessage.lowercased()
    return !lower.contains("operating normally") && !lower.isEmpty
  }

  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: isAlertMessage ? "exclamationmark.triangle.fill" : "info.circle.fill")
        .font(.system(size: 11, weight: .semibold))
        .ledPhosphor(color: isAlertMessage ? LEDTheme.ledAlert : LEDTheme.ledAmberMuted, glowRadius: isAlertMessage ? 4 : 1)

      GeometryReader { proxy in
        let availableWidth = proxy.size.width
        let shouldScroll = textWidth > availableWidth && availableWidth > 0
        let distance = textWidth + gap

        HStack(spacing: gap) {
          tickerText
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
              textWidth = width
            }
          if shouldScroll {
            tickerText.accessibilityHidden(true)
          }
        }
        .fixedSize(horizontal: true, vertical: false)
        .keyframeAnimator(initialValue: CGFloat.zero, repeating: shouldScroll) { content, offset in
          content.offset(x: shouldScroll ? offset : 0)
        } keyframes: { _ in
          LinearKeyframe(-distance, duration: Double(distance) / 36)
          // The second copy now occupies the first copy's starting position.
          MoveKeyframe(CGFloat.zero)
        }
        .id(distance)
        .frame(width: availableWidth, height: proxy.size.height, alignment: .leading)
        .clipped()
        .mask {
          if shouldScroll {
            HStack(spacing: 0) {
              LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                .frame(width: 8)
              Color.black
              LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: 10)
            }
          } else {
            Color.black
          }
        }
      }
      .frame(height: 18)
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 8)
    .background(
      RoundedRectangle(cornerRadius: 8, style: .continuous)
        .fill(Color.black.opacity(0.55))
        .overlay(
          RoundedRectangle(cornerRadius: 8, style: .continuous)
            .strokeBorder(
              isAlertMessage ? LEDTheme.ledAlert.opacity(0.45) : LEDTheme.boardDivider,
              lineWidth: 1
            )
        )
    )
    .id(cleanedMessage)
  }

  private var tickerText: some View {
    Text(cleanedMessage.uppercased())
      .font(.system(size: 11, weight: .semibold, design: .monospaced))
      .tracking(0.3)
      .ledPhosphor(
        color: isAlertMessage ? LEDTheme.ledAlert : LEDTheme.ledAmber.opacity(0.85),
        glowRadius: isAlertMessage ? 4 : 2
      )
  }
}
