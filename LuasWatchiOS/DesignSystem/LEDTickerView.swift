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
  @State private var containerWidth: CGFloat = 0
  @State private var offset: CGFloat = 0
  @State private var animationID = UUID()

  private var cleanedMessage: String {
    message.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var isAlertMessage: Bool {
    let lower = cleanedMessage.lowercased()
    return !lower.contains("operating normally") && !lower.isEmpty
  }

  private var shouldScroll: Bool {
    textWidth > containerWidth && containerWidth > 0
  }

  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: isAlertMessage ? "exclamationmark.triangle.fill" : "info.circle.fill")
        .font(.system(size: 11, weight: .semibold))
        .ledPhosphor(color: isAlertMessage ? LEDTheme.ledAlert : LEDTheme.ledAmberMuted, glowRadius: isAlertMessage ? 4 : 1)

      GeometryReader { proxy in
        let availableWidth = proxy.size.width
        ZStack(alignment: .leading) {
          tickerText
            .fixedSize(horizontal: true, vertical: false)
            .background(
              GeometryReader { textProxy in
                Color.clear
                  .onAppear {
                    textWidth = textProxy.size.width
                    containerWidth = availableWidth
                    restartScrollIfNeeded()
                  }
                  .onChange(of: cleanedMessage) { _, _ in
                    textWidth = textProxy.size.width
                    containerWidth = availableWidth
                    restartScrollIfNeeded()
                  }
              }
            )
            .offset(x: offset)
        }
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
        .onChange(of: availableWidth) { _, newWidth in
          containerWidth = newWidth
          restartScrollIfNeeded()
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
    .id(animationID)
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

  private func restartScrollIfNeeded() {
    offset = 0
    guard shouldScroll else { return }

    let distance = textWidth - containerWidth + 24
    let duration = max(4.0, Double(distance) / 36.0)

    DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
      withAnimation(
        .linear(duration: duration)
          .delay(0.4)
        // next version TODO: scroll continuously, not back/forth
          .repeatForever(autoreverses: true)
      ) {
        offset = -distance
      }
    }
  }
}
