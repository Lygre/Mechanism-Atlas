import AtlasCore
import SwiftUI

/// The atom selector and member lists let students inspect the full graph even
/// when an atom is obscured, or the drawing is too dense to select by touch.
struct MoleculeAtomPanel: View {
    let molecule: Molecule
    @Binding var selectedAtom: Int?
    @Binding var feature: MolecularFeature?

    @State private var choosingAtom = false

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Atom inspection").font(.headline).accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 0)
                        if selectedAtom != nil {
                            Button("Clear") { selectedAtom = nil }.buttonStyle(.borderless)
                        }
                    }.id("start")
                    #if os(macOS)
                    Picker("Selected atom", selection: $selectedAtom) {
                        Text("Select an atom").tag(Int?.none)
                        ForEach(molecule.atoms.indices, id: \.self) { index in
                            Text(atomName(index)).tag(Optional(index))
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .accessibilityIdentifier("molecule-atom-picker")
                    #else
                    atomGrid
                    #endif
                    if let index = selectedAtom {
                        atomDetails(at: index)
                    } else {
                        Text("Select an atom in either view or use the atom selector. Drag to rotate in 3D or pan a magnified drawing in 2D.")
                            .font(.subheadline)
                        if !molecule.features.isEmpty {
                            Text("Explore a structure").font(.headline).accessibilityAddTraits(.isHeader)
                            featureList(molecule.features)
                        }
                    }
                    Divider()
                    aboutModel
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .task {
                    guard let feature else { return }
                    await Task.yield()
                    if !Task.isCancelled { scroll.scrollTo(feature.occurrenceID, anchor: .top) }
                }
                .onChange(of: selectedAtom) { _, _ in
                    choosingAtom = false
                    scroll.scrollTo("start", anchor: .top)
                }
            }
        }
    }

    #if os(iOS)
    // A large structure can have dozens of sites. Keep the numbered grid in
    // the reader's panel so selecting an atom never covers the model.
    @ViewBuilder private var atomGrid: some View {
        Button {
            choosingAtom.toggle()
        } label: {
            HStack {
                Text(selectedAtom.map(atomName) ?? "Select an atom")
                Spacer()
                Image(systemName: choosingAtom ? "chevron.up" : "chevron.down").font(.caption.bold())
            }.frame(minHeight: 44).contentShape(Rectangle())
        }
        .accessibilityIdentifier("molecule-atom-picker")
        .accessibilityValue(choosingAtom ? "Expanded" : "Collapsed")
        if choosingAtom {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: 6)], spacing: 6) {
                ForEach(molecule.atoms.indices, id: \.self) { index in
                    Button {
                        choosingAtom = false
                        selectedAtom = index
                    } label: {
                        Text("\(molecule.atoms[index].element) \(index + 1)")
                            .font(.subheadline.monospacedDigit().weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(selectedAtom == index ? Color.white : .atlasInk)
                            .background(selectedAtom == index ? Color.atlasCover : Color.atlasCard,
                                        in: RoundedRectangle(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.atlasRule))
                    }.buttonStyle(.plain).accessibilityLabel(atomName(index))
                        .accessibilityAddTraits(selectedAtom == index ? .isSelected : [])
                }
            }
        }
    }
    #endif

    @ViewBuilder private func atomDetails(at index: Int) -> some View {
        let position = molecule.positions[index]
        let atom = molecule.atoms[index]
        let groups = molecule.features(at: index)
        let neighbors = molecule.bonds.filter { $0.start == index || $0.end == index }
        VStack(alignment: .leading, spacing: 5) {
            Text("Formal charge " + (atom.charge > 0 ? "+" : "") + String(atom.charge))
            Text("Attached hydrogens \(position.hydrogens)")
            if position.aromatic { Text("Part of an aromatic ring") }
        }.font(.subheadline)
        if groups.isEmpty {
            if neighbors.isEmpty {
                Text("This atom is a separate component. It has no covalent bonds in this model.")
            } else {
                Text("No named structure in this edition matches this atom. Follow a bond to explore its neighbors.")
            }
        } else {
            Text("Structures containing atom \(index + 1)").font(.headline).accessibilityAddTraits(.isHeader)
            Text("Gold marks the atom. Teal traces the selected structure.")
                .font(.footnote).foregroundStyle(Color.atlasMuted)
            featureList(groups)
        }
        if !neighbors.isEmpty {
            Divider()
            Text("Follow a bond").font(.headline).accessibilityAddTraits(.isHeader)
            ForEach(Array(neighbors.enumerated()), id: \.offset) { _, bond in
                let neighbor = bond.start == index ? bond.end : bond.start
                Button {
                    selectedAtom = neighbor
                } label: {
                    Label(atomName(neighbor) + " · " + order(bond.order), systemImage: "arrow.turn.down.right")
                        .frame(minHeight: 32, alignment: .leading)
                }.font(.subheadline).buttonStyle(.borderless)
            }
        }
    }

    private func featureList(_ matches: [MolecularFeature]) -> some View {
        // Put compound-specific findings within reach, especially on peptides
        // with many repeating functional groups. Keep stable occurrence IDs.
        let ordered = matches.filter { $0.relevance != nil } + matches.filter { $0.relevance == nil }
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(ordered) { group in
                let active = feature?.id == group.id
                VStack(alignment: .leading, spacing: 10) {
                    Button {
                        if selectedAtom == nil { selectedAtom = group.atoms.first }
                        feature = active ? nil : group
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(group.kind.title)
                                    .foregroundStyle(Color.atlasMuted).font(.caption)
                                Text(group.title).font(.subheadline.weight(.semibold))
                                Text("Atoms " + group.atoms.map { String($0 + 1) }.joined(separator: ", "))
                                    .font(.caption.monospacedDigit()).foregroundStyle(Color.atlasMuted)
                            }
                            Spacer(minLength: 4)
                            if group.relevance != nil {
                                Image(systemName: "book").accessibilityLabel("Includes a source for this drug")
                            }
                            Image(systemName: active ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(active ? Color.atlasGreen : Color.atlasMuted)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(active ? .isSelected : [])
                    .accessibilityValue(active ? "Selected" : "")
                    .accessibilityIdentifier("molecule-feature-\(group.key)-\(group.id)")
                    if active {
                        Text(group.explanation).font(.subheadline)
                        if let note = group.relevance {
                            Divider()
                            Text("In " + molecule.name).font(.subheadline.bold())
                            Text(note.text).font(.subheadline)
                            Link(destination: note.url) {
                                Label(note.title, systemImage: "arrow.up.right.square")
                            }.font(.footnote.weight(.semibold))
                            Text(note.locator).font(.footnote).foregroundStyle(Color.atlasMuted)
                        }
                    }
                }
                .padding(12)
                .studyCard()
                .id(group.occurrenceID)
                .overlay {
                    if active {
                        RoundedRectangle(cornerRadius: 12).strokeBorder(Color.atlasGreen, lineWidth: 2)
                            .allowsHitTesting(false)
                    }
                }
            }
        }
    }

    private var aboutModel: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("About this model").font(.headline).accessibilityAddTraits(.isHeader)
            if !molecule.chemicalForm.isEmpty { Text(molecule.chemicalForm) }
            Text(molecule.modelDescription)
            Text("Atom numbers follow this model. Hydrogens are implicit. Formal charges and alternating aromatic bonds describe the displayed form.")
            Text("RDKit matches atom and bond patterns and identifies a representative set of small rings. Groups may overlap. Their presence alone does not establish a drug effect.")
            Link("Chemical structure source", destination: molecule.sourceURL)
            Link("3D model source", destination: molecule.modelSourceURL)
            if let url = URL(string: "https://openstax.org/books/organic-chemistry/pages/3-1-functional-groups") {
                Link("OpenStax · Functional groups", destination: url)
            }
            if let url = URL(string: "https://www.rdkit.org/docs/RDKit_Book.html") {
                Link("RDKit · Aromaticity and rings", destination: url)
            }
        }.font(.subheadline)
    }

    private func atomName(_ index: Int) -> String {
        "\(MoleculePalette.name(molecule.atoms[index].element)) · atom \(index + 1)"
    }

    private func order(_ value: Int) -> String {
        switch value {
        case 1: "single bond"
        case 2: "double bond"
        case 3: "triple bond"
        default: "bond order \(value)"
        }
    }
}
