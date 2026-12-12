import AtlasCore
import Charts
import SwiftUI

/// A new study starts at the most detailed source. Route and profile changes
/// replace the whole selection, so no point moves to a different study.
struct PharmacokineticsStudy: View {
    let library: PharmacokineticsLibrary
    let drug: Drug
    @Binding var study: StudySnapshot

    var body: some View {
        let profiles = library.profiles(for: drug.id)
        let routes = profiles.map(\.route).reduce(into: [String]()) {
            if !$0.contains($1) { $0.append($1) }
        }
        VStack(alignment: .leading, spacing: 16) {
            Text("Pharmacokinetics").font(.system(.title2, design: .serif, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            if let route = routes.first(where: { $0 == study.route }) ?? routes.first {
                let choices = profiles.filter { $0.route == route }
                if let profile = choices.first(where: { $0.id == study.profileID }) ?? choices.first {
                    VStack(alignment: .leading, spacing: 10) {
                        if routes.count > 1 {
                            Picker("Route", selection: Binding(get: { route }, set: { newRoute in
                                study.selectProfile(profiles.first { $0.route == newRoute })
                            })) {
                                ForEach(routes, id: \.self) { Text($0).tag($0) }
                            }.pickerStyle(.menu).accessibilityIdentifier("kinetics-route")
                        } else {
                            Label(route, systemImage: "arrow.right.circle").font(.headline)
                        }
                        if choices.count > 1 {
                            Picker("Study", selection: Binding(get: { profile.id }, set: { id in
                                study.selectProfile(choices.first { $0.id == id })
                            })) {
                                ForEach(choices) { item in
                                    Text("\(item.formulation) · \(item.kind.title)").tag(item.id)
                                }
                            }.pickerStyle(.menu).accessibilityIdentifier("kinetics-study")
                        }
                        BookLabel(text: profile.kind.title).foregroundStyle(Color.atlasGreen)
                        Text(profile.formulation).font(.title3.weight(.semibold))
                            .accessibilityIdentifier("kinetics-profile-" + profile.id)
                        Text(profile.population)
                        Text(profile.context).font(.callout).foregroundStyle(Color.atlasMuted)
                        Link(destination: profile.source.url) {
                            Label(profile.source.title, systemImage: "arrow.up.right.square")
                                .multilineTextAlignment(.leading)
                        }.font(.callout)
                        if profile.kind == .index {
                            Link("NCATS · Fast Response Database v1.5", destination: URL(string: "https://drugs.ncats.io/downloads-public")!)
                                .font(.callout)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(16).studyCard()
                    if let series = profile.series {
                        SampleChart(series: series, selectedTime: sampleTime(in: profile)).id(profile.id)
                    }
                    timing(profile)
                    phases(profile)
                }
            } else {
                Label("This edition has no route-specific pharmacokinetic profile for \(drug.name).",
                      systemImage: "text.magnifyingglass")
                    .font(.headline).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("kinetics-gap")
                Text("This gap leaves the time course unresolved. A related molecule or a measured target location cannot predict exposure in a person.")
                    .font(.callout).foregroundStyle(Color.atlasMuted)
                phases(nil)
            }
            Text("Study conditions describe the research protocol. These values cannot predict an individual response or guide dosing.")
                .font(.footnote).foregroundStyle(Color.atlasMuted)
        }
    }

    // A final chart gesture can arrive after a profile change. Never let
    // an outgoing chart attach one study's sample to another study.
    private func sampleTime(in profile: KineticProfile) -> Binding<Double?> {
        Binding(get: { study.profileID == profile.id ? study.minutes : nil }, set: { value in
            guard study.profileID == nil || study.profileID == profile.id else { return }
            study.selectProfile(profile)
            study.minutes = value
        })
    }

    @ViewBuilder
    private func timing(_ profile: KineticProfile) -> some View {
        let events = profile.findings.filter(\.phase.requiresTime)
        let elapsed = events.filter { $0.phase != .halfLife && $0.phase != .effect }
        let intervals = events.filter { $0.phase == .halfLife }
        let effects = events.filter { $0.phase == .effect }
        VStack(alignment: .leading, spacing: 12) {
            Text("Time course").font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            if events.isEmpty && profile.series == nil {
                Text("No timed observations are included for this preparation.")
                    .font(.callout).foregroundStyle(Color.atlasMuted)
            }
            ForEach(Array(elapsed.enumerated()), id: \.offset) { _, event in
                reading(event, icon: "clock")
            }
            if !intervals.isEmpty {
                ForEach(Array(intervals.enumerated()), id: \.offset) { _, interval in
                    reading(interval, icon: "circle.lefthalf.filled")
                }
                Text("A half-life describes a 50% decline during a particular process. For absorption, it concerns the amount still awaiting uptake. For elimination, it concerns drug remaining in the body. Effect duration can differ.")
                    .font(.footnote).foregroundStyle(Color.atlasMuted)
            }
            if !effects.isEmpty {
                Divider()
                Text("Pharmacodynamic observations").font(.headline)
                ForEach(Array(effects.enumerated()), id: \.offset) { _, event in
                    reading(event, icon: "waveform.path.ecg")
                }
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).studyCard()
    }

    private func reading(_ finding: KineticFinding, icon: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: icon).foregroundStyle(Color.atlasGreen).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(finding.time ?? "").font(.headline.monospacedDigit()).foregroundStyle(Color.atlasGreen)
                Text(finding.phase.title).font(.subheadline.weight(.semibold))
                Text(finding.detail).font(.callout)
                Text(finding.locator).font(.footnote).foregroundStyle(Color.atlasMuted)
            }
        }.accessibilityElement(children: .combine)
    }

    private func phases(_ profile: KineticProfile?) -> some View {
        let stages = KineticPhase.allCases.filter { !$0.requiresTime }
        let missingAll = profile?.findings.contains { !$0.phase.requiresTime } != true
        return VStack(alignment: .leading, spacing: 12) {
            Text("How the body handles the drug").font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            if missingAll {
                Text(profile == nil
                     ? "This edition leaves all four questions open."
                     : "This source record provides a half-life alone. It cannot establish the four pathways below.")
                    .font(.callout).foregroundStyle(Color.atlasMuted)
            }
            ForEach(stages, id: \.self) { phase in
                let findings = profile?.findings.filter { $0.phase == phase } ?? []
                VStack(alignment: .leading, spacing: 5) {
                    Text(phase.title).font(.headline).foregroundStyle(Color.atlasGreen)
                    Text(phase.question).font(.subheadline).foregroundStyle(Color.atlasMuted)
                    ForEach(Array(findings.enumerated()), id: \.offset) { _, item in
                        Text(item.detail)
                        Text(item.locator).font(.footnote).foregroundStyle(Color.atlasMuted)
                    }
                    if findings.isEmpty && !missingAll {
                        Text("No separate measurement included for this study.")
                            .font(.callout).italic()
                    }
                }.fixedSize(horizontal: false, vertical: true)
                if phase != .elimination { Divider() }
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).studyCard()
    }
}

private extension KineticPhase {
    var question: String {
        switch self {
        case .absorption: "How does the drug reach systemic circulation?"
        case .distribution: "Which tissues or proteins does it reach?"
        case .metabolism: "What transforms the molecule, and are the products active?"
        case .elimination: "How does the body clear the drug or its metabolites?"
        default: ""
        }
    }
}

private extension KineticSource {
    var title: String {
        switch self {
        case .label: "Product label"
        case .study: "Human study"
        case .index: "Curated study record"
        }
    }
}

/// An axis selection snaps to a sampled time. No lines or model-based values
/// are drawn between measurements. The table is also a fully accessible control.
private struct SampleChart: View {
    let series: ConcentrationSeries
    @Binding var selectedTime: Double?
    @Environment(\.dynamicTypeSize) private var typeSize

    // Chart gestures report a continuous coordinate and can reset to nil when
    // released. Retain only the actual sampled time in the study.
    private var chartSelection: Binding<Double?> {
        Binding(get: { selectedTime }, set: { value in
            guard let value, value.isFinite else { return }
            selectedTime = series.samples.min { abs($0.minutes - value) < abs($1.minutes - value) }?.minutes
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Measured concentrations").font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            Text("\(series.matrix) · \(series.analyte) · \(series.unit)").font(.callout)
            Chart(series.samples) { sample in
                PointMark(x: .value("Elapsed time (min)", sample.minutes),
                          y: .value("Concentration (\(series.unit))", sample.value))
                    .symbolSize(selectedTime == sample.minutes ? 150 : 70)
                    .foregroundStyle(Color.atlasGreen)
                    .accessibilityLabel("\(number(sample.minutes)) minutes")
                    .accessibilityValue(value(sample))
            }
            .chartXAxis { AxisMarks(values: series.samples.map(\.minutes)) }
            .chartXAxisLabel("Minutes after administration")
            .chartXScale(domain: 0...((series.samples.last?.minutes ?? 1) * 1.12))
            .chartXSelection(value: chartSelection)
            .frame(height: typeSize.isAccessibilitySize ? 260 : 180)
            .accessibilityIdentifier("kinetics-chart")
            ForEach(series.samples) { sample in
                let selected = selectedTime == sample.minutes
                Button {
                    selectedTime = sample.minutes
                } label: {
                    let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                    layout {
                        Text("\(number(sample.minutes)) min")
                        if !typeSize.isAccessibilitySize { Spacer() }
                        Text(value(sample)).fontWeight(selected ? .bold : .regular)
                    }
                    .font(.callout.monospacedDigit()).padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .background(selected ? Color.atlasGreen.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityValue(selected ? "Selected" : "")
                    .accessibilityIdentifier("kinetics-sample-" + String(format: "%g", sample.minutes))
            }
            Text(series.note).font(.callout)
            Text(series.locator).font(.footnote).foregroundStyle(Color.atlasMuted)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(16).studyCard()
    }

    private func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...6)))
    }

    private func value(_ sample: ConcentrationSample) -> String {
        let spread = sample.variability.map { " ± " + number($0) } ?? ""
        return number(sample.value) + spread + " " + series.unit
    }
}
