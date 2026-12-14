import SwiftUI

struct RossCards: View {
    let data: RossReview
    let label: String
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Ross V2", systemImage: "waveform.path.ecg").font(.title2.bold())
                Spacer()
                Text("STOPPED").font(.caption.bold()).foregroundStyle(.red)
            }
            Text(label).font(.subheadline.weight(.semibold))
            Text("Observation only · No eligible account for execution").font(.caption)
            if let metrics = data.latency {
                RossTiming(metrics: metrics)
            } else {
                Text("Execution latency unavailable · No broker trace attached").font(.caption)
            }
            if data.rows.isEmpty { Text("No ranked observations available.") }
            ForEach(data.rows) { pick in
                let current = pick.fresh && now.timeIntervalSince1970 >= data.as_of && now.timeIntervalSince1970 < pick.expires
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("#\(pick.rank)").bold().foregroundStyle(.teal)
                        Text(pick.identity).font(.headline)
                        Spacer()
                        Text(pick.lifecycle).font(.caption.bold()).foregroundStyle(.orange)
                    }
                    Text("\(pick.price.formatted())  ·  Score \(pick.score?.formatted() ?? "unknown")  ·  \(current ? "Fresh" : "Expired or unverified")")
                    Text(Date(timeIntervalSince1970: pick.source).formatted(date: .abbreviated, time: .standard))
                    Text("Setup · " + (pick.families.isEmpty ? "No signal" : pick.families.joined(separator: ", ")))
                    Text("Strategy · " + (pick.strategy.isEmpty ? "No compatible family" : pick.strategy.joined(separator: ", ")))
                    if let floor = pick.minimum_reference { Text("Minimum at last price · $\(floor) before fees") }
                    Text("Required USD · \(pick.capital_required ?? "Unknown")    Risk limit · \(pick.risk_limit ?? "Unknown")")
                    Text("Entry and protection withheld")
                    Text(pick.reasons.map { $0.replacingOccurrences(of: "_", with: " ").lowercased() }.joined(separator: " · "))
                        .foregroundStyle(.secondary)
                    Text(pick.provenance.components(separatedBy: "@").first ?? "").font(.caption2)
                }.font(.caption).padding(12).background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
            }
        }.monospacedDigit()
    }
}

struct RossTiming: View {
    let metrics: RossReview.Latency
    func number(_ x: Double?) -> String {
        x?.formatted(.number.precision(.fractionLength(0...2))) ?? "—"
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Transaction latency").font(.headline)
            Text("\(metrics.source) · \(metrics.count) records").foregroundStyle(.secondary)
            Grid(alignment: .leading, horizontalSpacing: 8) {
                GridRow { Text("Stage (ms)"); Text("N"); Text("p50"); Text("p95"); Text("p99"); Text("Max") }.bold()
                ForEach(metrics.milliseconds.keys.sorted(), id: \.self) { key in
                    if let sample = metrics.milliseconds[key] {
                        GridRow {
                            Text(key.replacingOccurrences(of: "_", with: " "))
                            Text(String(sample.n))
                            Text(number(sample.p50))
                            Text(number(sample.p95))
                            Text(number(sample.p99))
                            Text(number(sample.maximum))
                        }
                    }
                }
            }
            Text("Median slippage (bp) · " + number(metrics.slippage_bps.p50))
            ForEach(metrics.rates.keys.sorted(), id: \.self) { name in
                if let rate = metrics.rates[name] {
                    LabeledContent(name.replacingOccurrences(of: "_", with: " "),
                        value: rate.fraction?.formatted(.percent.precision(.fractionLength(1))) ?? "Unknown")
                }
            }
            Text("— = insufficient evidence. Transport and provider delay are combined.").foregroundStyle(.secondary)
        }.font(.caption).padding(12).background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
    }
}
