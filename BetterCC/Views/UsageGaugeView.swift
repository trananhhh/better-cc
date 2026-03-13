import SwiftUI

/// Circular gauge showing utilization percentage with color-coded arc.
struct UsageGaugeView: View {
    let title: String
    let value: Double      // 0.0 – 1.0
    let color: Color
    let detail: String     // e.g. "120K / 200K tokens"

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                // Background arc (270° sweep starting at bottom-left)
                Circle()
                    .trim(from: 0.0, to: 0.75)
                    .stroke(color.opacity(0.2), lineWidth: 6)
                    .rotationEffect(.degrees(135))

                // Value arc
                Circle()
                    .trim(from: 0.0, to: min(value, 1.0) * 0.75)
                    .stroke(
                        color,
                        style: StrokeStyle(lineWidth: 6, lineCap: .round)
                    )
                    .rotationEffect(.degrees(135))
                    .animation(.easeInOut(duration: 0.4), value: value)

                // Percentage label
                Text("\(Int(value * 100))%")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
            }
            .frame(width: 70, height: 70)

            Text(title)
                .font(.caption2)
                .fontWeight(.medium)

            Text(detail)
                .font(.system(size: 9))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

#Preview {
    HStack(spacing: 20) {
        UsageGaugeView(title: "5-Hour", value: 0.35, color: .green, detail: "70K / 200K")
        UsageGaugeView(title: "Weekly", value: 0.72, color: .yellow, detail: "1.4M / 2.0M")
        UsageGaugeView(title: "Critical", value: 0.92, color: .red, detail: "184K / 200K")
    }
    .padding()
}
