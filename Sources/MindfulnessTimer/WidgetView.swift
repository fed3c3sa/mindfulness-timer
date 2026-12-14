import SwiftUI

struct WidgetView: View {
    let model: TimerModel

    var body: some View {
        WidgetContent(display: model.display)
    }
}

struct WidgetContent: View {
    let display: WidgetDisplay

    var body: some View {
        HStack(spacing: 12) {
            ProgressRing(progress: display.progress, tint: display.tint, symbol: display.symbol, pulses: display.isAlert)
                .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text(display.caption)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(display.time)
                    .font(.system(size: 22, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(display.isAlert ? AnyShapeStyle(Color.orange) : AnyShapeStyle(.primary))
                    .contentTransition(.numericText(countsDown: display.countsDown))
                    .animation(.snappy, value: display.time)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .frame(width: FloatingPanel.size.width, height: FloatingPanel.size.height)
        .help(display.summary)
    }
}

/// A circular progress ring in the style of the iOS timer.
struct ProgressRing: View {
    var progress: Double
    var tint: Color
    var symbol: String
    var pulses: Bool

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.22), lineWidth: 4)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(tint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: progress)
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.pulse, options: .repeating, isActive: pulses)
        }
    }
}
