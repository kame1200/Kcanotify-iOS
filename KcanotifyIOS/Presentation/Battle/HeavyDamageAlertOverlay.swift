import SwiftUI
import UIKit

public struct HeavyDamageAlertOverlay: View {
    let heavilyDamagedShips: [PredictedShipStatus]
    let onDismiss: () -> Void

    public init(heavilyDamagedShips: [PredictedShipStatus], onDismiss: @escaping () -> Void) {
        self.heavilyDamagedShips = heavilyDamagedShips
        self.onDismiss = onDismiss
    }

    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.red.opacity(0.9), lineWidth: 8)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            VStack {
                HStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.title2)
                        .foregroundStyle(.yellow)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("【大破進撃警告】ダメコン未装備の大破艦がいます！")
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                        Text(heavilyDamagedShips.map(\.shipName).joined(separator: " / "))
                            .font(.caption.bold())
                            .foregroundStyle(.yellow)
                    }

                    Spacer()

                    Button("確認") {
                        onDismiss()
                    }
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.white, in: Capsule())
                    .foregroundStyle(.red)
                }
                .padding()
                .background(Color.red.opacity(0.95), in: RoundedRectangle(cornerRadius: 14))
                .shadow(color: .black.opacity(0.7), radius: 10, y: 4)
                .padding(.horizontal, 20)
                .padding(.top, 12)

                Spacer()
            }
        }
        .onAppear {
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            generator.notificationOccurred(.error)
        }
    }
}
