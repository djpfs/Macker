//===----------------------------------------------------------------------===//
// DashboardChartsView — general statistics charts (CPU, Memory, I/O) with the
// ability to filter by a single container or aggregate across all running
// containers. Series are derived from AppState.statsHistory.
//===----------------------------------------------------------------------===//

import SwiftUI
import ContainerBackend

/// A named time series for a chart.
private struct Series {
    let name: String
    let color: Color
    let values: [Double]
}

/// The time window shown on the dashboard charts.
private enum ChartInterval: String, CaseIterable, Identifiable {
    case oneMinute = "1m"
    case fiveMinutes = "5m"
    case fifteenMinutes = "15m"
    case thirtyMinutes = "30m"
    case oneHour = "1h"

    var id: String { rawValue }

    /// The window length in seconds.
    var seconds: TimeInterval {
        switch self {
        case .oneMinute: 60
        case .fiveMinutes: 300
        case .fifteenMinutes: 900
        case .thirtyMinutes: 1800
        case .oneHour: 3600
        }
    }
}

/// The dashboard statistics section: a container filter plus CPU/Memory/I/O
/// charts.
struct DashboardChartsView: View {
    @Environment(AppState.self) private var state
    @State private var selectedContainer: String?
    @State private var interval: ChartInterval = .fiveMinutes

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Statistics")
                    .font(.headline)
                Spacer()
                Picker("Interval", selection: $interval) {
                    ForEach(ChartInterval.allCases) { interval in
                        Text(interval.rawValue).tag(interval)
                    }
                }
                .labelsHidden()
                .frame(width: 80)
                Picker("Container", selection: $selectedContainer) {
                    Text("All containers").tag(String?.none)
                    ForEach(runningContainers) { container in
                        Text(container.id).tag(String?.some(container.id))
                    }
                }
                .labelsHidden()
                .frame(width: 240)
            }

            MetricChart(
                title: "CPU",
                unit: "%",
                series: cpuSeries,
                emptyMessage: emptyChartMessage
            )
            MetricChart(
                title: "Memory",
                unit: "bytes",
                series: memorySeries,
                emptyMessage: emptyChartMessage
            )
            MetricChart(
                title: "Block I/O",
                unit: "bytes/s",
                series: ioSeries,
                emptyMessage: emptyChartMessage
            )
        }
    }

    private var runningContainers: [ContainerSnapshot] {
        state.containers.filter { $0.status == .running }
    }

    private var chartsUnavailable: Bool {
        !state.isDaemonRunning || windowedSamples.count < 2
    }

    private var emptyChartMessage: String {
        if !state.isDaemonRunning {
            return "Runtime unreachable"
        }
        if state.statsHistory.isEmpty {
            return "Collecting statistics..."
        }
        return "No samples in this window"
    }

    /// Whether the filter targets a single container or all running ones.
    private var isFiltered: Bool { selectedContainer != nil }

    // MARK: - Series computation

    private var cpuSeries: [Series] {
        [Series(name: "CPU", color: MackerTheme.accent, values: chartsUnavailable ? [] : cpuPercentSeries)]
    }

    private var memorySeries: [Series] {
        [Series(name: "Memory", color: Color(red: 0.82, green: 0.48, blue: 0.18), values: chartsUnavailable ? [] : memoryBytesSeries)]
    }

    private var ioSeries: [Series] {
        [
            Series(name: "Read", color: Color(red: 0.22, green: 0.62, blue: 0.42), values: chartsUnavailable ? [] : ioReadSeries),
            Series(name: "Write", color: Color(red: 0.78, green: 0.32, blue: 0.32), values: chartsUnavailable ? [] : ioWriteSeries),
        ]
    }

    /// CPU usage percent per sample (rate between consecutive samples).
    private var cpuPercentSeries: [Double] {
        let samples = windowedSamples
        guard samples.count >= 2 else { return [] }
        var result: [Double] = []
        for i in 1..<samples.count {
            let prev = samples[i - 1]
            let curr = samples[i]
            let dt = curr.timestamp.timeIntervalSince(prev.timestamp)
            guard dt > 0 else { continue }
            let prevUsec = cpuUsec(in: prev)
            let currUsec = cpuUsec(in: curr)
            // Guard against counter resets / container removal between samples.
            let deltaUsec = currUsec > prevUsec ? currUsec - prevUsec : 0
            let deltaSeconds = Double(deltaUsec) / 1_000_000
            result.append(deltaSeconds / dt * 100)
        }
        return result
    }

    /// Memory usage in bytes per sample.
    private var memoryBytesSeries: [Double] {
        windowedSamples.map { Double(memoryBytes(in: $0)) }
    }

    /// Block read rate (bytes/s) per sample.
    private var ioReadSeries: [Double] {
        rateSeries { $0.blockReadBytes ?? 0 }
    }

    /// Block write rate (bytes/s) per sample.
    private var ioWriteSeries: [Double] {
        rateSeries { $0.blockWriteBytes ?? 0 }
    }

    /// Compute a per-second rate for a cumulative counter across samples.
    private func rateSeries(_ counter: @escaping (ContainerStats) -> UInt64) -> [Double] {
        let samples = windowedSamples
        guard samples.count >= 2 else { return [] }
        var result: [Double] = []
        for i in 1..<samples.count {
            let prev = samples[i - 1]
            let curr = samples[i]
            let dt = curr.timestamp.timeIntervalSince(prev.timestamp)
            guard dt > 0 else { continue }
            let prevValue = aggregate(in: prev, counter: counter)
            let currValue = aggregate(in: curr, counter: counter)
            // Guard against counter resets / container removal between samples.
            let delta = currValue > prevValue ? currValue - prevValue : 0
            result.append(Double(delta) / dt)
        }
        return result
    }

    /// Sum a counter across the selected containers in a sample.
    private func aggregate(in sample: StatsSample, counter: (ContainerStats) -> UInt64) -> UInt64 {
        selectedStats(in: sample).reduce(0) { $0 + counter($1) }
    }

    /// Sum CPU microseconds across the selected containers in a sample.
    private func cpuUsec(in sample: StatsSample) -> UInt64 {
        selectedStats(in: sample).reduce(0) { $0 + ($1.cpuUsageUsec ?? 0) }
    }

    /// Sum memory bytes across the selected containers in a sample.
    private func memoryBytes(in sample: StatsSample) -> UInt64 {
        selectedStats(in: sample).reduce(0) { $0 + ($1.memoryUsageBytes ?? 0) }
    }

    /// The stats samples within the selected time window, oldest first.
    private var windowedSamples: [StatsSample] {
        let cutoff = Date().addingTimeInterval(-interval.seconds)
        return state.statsHistory.filter { $0.timestamp >= cutoff }
    }

    /// The stats for the selected container, or all containers in the sample.
    private func selectedStats(in sample: StatsSample) -> [ContainerStats] {
        if let id = selectedContainer {
            return sample.stats[id].map { [$0] } ?? []
        }
        return Array(sample.stats.values)
    }
}

/// A titled chart with one or more overlaid series.
private struct MetricChart: View {
    let title: String
    let unit: String
    let series: [Series]
    var emptyMessage: String = "No samples yet"
    @Environment(\.colorScheme) private var colorScheme

    private var hasValues: Bool {
        series.contains { !$0.values.isEmpty }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                HStack(spacing: 12) {
                    ForEach(series, id: \.name) { s in
                        HStack(spacing: 4) {
                            Circle()
                                .fill(s.color)
                                .frame(width: 7, height: 7)
                            Text(s.name)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            ZStack {
                Sparkline(values: series.first?.values ?? [], color: series.first?.color ?? .accentColor)
                ForEach(series.dropFirst(), id: \.name) { s in
                    Sparkline(values: s.values, color: s.color)
                }
                if !hasValues {
                    Text(emptyMessage)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.ultraThinMaterial, in: Capsule())
                }
            }
            .frame(height: 108)
            .background(MackerTheme.surfaceRaised(colorScheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(MackerTheme.hairline(colorScheme))
            )

            Text(footerText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }

    private var footerText: String {
        if let last = series.first?.values.last {
            return "\(title): \(format(last)) \(unit)"
        }
        return "\(title): —"
    }

    private func format(_ value: Double) -> String {
        if unit == "%" {
            return String(format: "%.1f", value)
        }
        return ByteCountFormatter.string(fromByteCount: Int64(value), countStyle: .file)
    }
}
