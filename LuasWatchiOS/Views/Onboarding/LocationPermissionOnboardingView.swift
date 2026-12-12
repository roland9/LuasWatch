//
//  LocationPermissionOnboardingView.swift
//  LuasWatchiOS
//

import SwiftUI

/// Minimal pre-permission explanation screen presented before the native iOS Location dialog
/// on first launch. Follows Apple HIG & App Store Guideline 5.1.1(iv): explains why location
/// is helpful with a single neutral "Continue" button that immediately presents the system alert.
struct LocationPermissionOnboardingView: View {
  let onContinue: () -> Void

  @State private var didTapContinue = false
  @State private var hapticCount = 0

  var body: some View {
    ZStack {
      LEDTheme.appBackground
        .ignoresSafeArea()

      VStack(spacing: 0) {
        Spacer(minLength: 24)

        // Compact recessed LED tram emblem (unofficial dark industrial aesthetic)
        ledEmblem
          .padding(.bottom, 28)

        VStack(spacing: 10) {
          Text("Find Your Nearest Luas Stop")
            .font(.system(size: 28, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)

          Text("Real-time Dublin tram departures tailored to where you are.")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
        }
        .padding(.bottom, 28)

        // Three scannable reasons why location helps
        VStack(alignment: .leading, spacing: 18) {
          featureRow(
            icon: "location.fill",
            title: "Nearest platform automatically",
            detail: "Highlights your closest Green or Red Line stop the moment you open the app."
          )

          featureRow(
            icon: "figure.walk",
            title: "Walking time & catchability",
            detail: "Shows how far the stop is on foot and which upcoming trams you can catch."
          )

          featureRow(
            icon: "lock.shield.fill",
            title: "Private & optional",
            detail: "Location stays on your device and is never stored or shared. You can pick any stop manually."
          )
        }
        .padding(18)
        .background(
          RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(LEDTheme.cardSurface)
            .overlay(
              RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(LEDTheme.cardStroke, lineWidth: 1)
            )
        )

        Spacer(minLength: 28)

        // Single HIG-compliant primary continuation button
        Button {
          guard !didTapContinue else { return }
          didTapContinue = true
          hapticCount += 1
          onContinue()
        } label: {
          HStack(spacing: 8) {
            if didTapContinue {
              ProgressView()
                .tint(.black)
                .scaleEffect(0.85)
            }
            Text("Continue")
              .font(.headline.weight(.bold))
          }
          .foregroundStyle(.black)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 16)
          .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
              .fill(LEDTheme.ledAmber)
          )
        }
        .buttonStyle(.plain)
        .disabled(didTapContinue)
        .accessibilityIdentifier("OnboardingContinueButton")
      }
      .padding(.horizontal, 24)
      .padding(.bottom, 28)
    }
    .preferredColorScheme(.dark)
    .sensoryFeedback(.selection, trigger: hapticCount)
  }

  private var ledEmblem: some View {
    VStack(spacing: 12) {
      ZStack(alignment: .topTrailing) {
        VStack(spacing: 10) {
          Image(systemName: "tram.fill")
            .font(.system(size: 40, weight: .semibold))
            .ledPhosphor(color: LEDTheme.ledAmberBright, glowRadius: 8)

          HStack(spacing: 10) {
            Capsule()
              .fill(Color("luasGreen"))
              .frame(width: 26, height: 4)
              .shadow(color: Color("luasGreen").opacity(0.6), radius: 4)
            Capsule()
              .fill(Color("luasRed"))
              .frame(width: 26, height: 4)
              .shadow(color: Color("luasRed").opacity(0.6), radius: 4)
          }
        }
        .frame(width: 104, height: 104)
        .background(LEDMatrixBackground(cornerRadius: 22))
        .overlay(
          RoundedRectangle(cornerRadius: 22, style: .continuous)
            .strokeBorder(LEDTheme.boardBezelHighlight, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.6), radius: 18, x: 0, y: 8)

        Image(systemName: "location.fill")
          .font(.system(size: 13, weight: .bold))
          .foregroundStyle(.black)
          .frame(width: 28, height: 28)
          .background(Circle().fill(LEDTheme.ledAmber))
          .overlay(Circle().strokeBorder(LEDTheme.appBackground, lineWidth: 2.5))
          .offset(x: 8, y: -8)
      }
    }
  }

  private func featureRow(icon: String, title: String, detail: String) -> some View {
    HStack(alignment: .top, spacing: 14) {
      Image(systemName: icon)
        .font(.system(size: 16, weight: .semibold))
        .foregroundStyle(LEDTheme.ledAmber)
        .frame(width: 34, height: 34)
        .background(
          RoundedRectangle(cornerRadius: 9, style: .continuous)
            .fill(LEDTheme.ledAmber.opacity(0.14))
        )

      VStack(alignment: .leading, spacing: 3) {
        Text(title)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.white)
        Text(detail)
          .font(.caption)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
  }
}

#Preview {
  LocationPermissionOnboardingView(onContinue: {})
}
