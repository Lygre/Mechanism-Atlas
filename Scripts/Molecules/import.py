#!/usr/bin/env python3
"""Rebuild offline molecular assets with RDKit 2026.09.3.

Run with a scratch coordinate directory as the argument, adding --download to
populate the pinned PubChem and wwPDB inputs. Use --check to verify the drawings,
3D models, atom annotations and glossary without changing the app bundle. During catalog preparation
--roster can supply the pending expansion instead of Content/expanded.json.
Xcode and SwiftPM consume the resulting assets directly without Python, a network
connection or a chemistry toolkit.
"""
import argparse
import hashlib
import json
from pathlib import Path
import time
import urllib.request

from rdkit import Chem, rdBase
from rdkit.Chem import AllChem, rdMolDescriptors
from rdkit.Chem.Draw import rdMolDraw2D

from experimental import deposited_structure
from annotations import annotation, GLOSSARY, NOTES

HERE = Path(__file__).resolve().parent
CONTENT = HERE.parents[1] / "Content"
OUTPUT = CONTENT / "Molecules"


def read_reference(spec):
    """Check both formula and stereo-sensitive identity against the reviewed source."""
    reference = Chem.MolFromSmiles(spec["smiles"])
    if (reference is None or Chem.MolToInchiKey(reference) != spec["key"]
            or rdMolDescriptors.CalcMolFormula(reference) != spec["formula"]):
        raise ValueError(f"Source identity mismatch for {spec['key']}")
    return reference


def draw_structure(mol):
    # Use a white backing and dark bond strokes for legibility in either system appearance.
    # Long peptide probes need more pixels between neighboring atom labels.
    scale = 2 if mol.GetNumHeavyAtoms() > 75 else 1
    drawing = rdMolDraw2D.MolDraw2DCairo(760 * scale, 460 * scale)
    style = drawing.drawOptions()
    style.padding = 0.08
    style.bondLineWidth = 2.65 * scale
    style.maxFontSize = 32
    style.minFontSize = 19
    style.setAtomPalette({6: (0.07, 0.16, 0.19), 7: (0.12, 0.28, 0.58),
                          8: (0.63, 0.13, 0.16), 9: (0.14, 0.42, 0.30),
                          16: (0.55, 0.33, 0.06), 17: (0.11, 0.39, 0.25)})
    rdMolDraw2D.PrepareAndDrawMolecule(drawing, mol)
    drawing.FinishDrawing()
    # Read the actual transform chosen by the drawer. Recomputing coordinates
    # from a bounding box would lose padding and label-dependent translations.
    points = [drawing.GetDrawCoords(i) for i in range(mol.GetNumAtoms())]
    return drawing.GetDrawingText(), [(p.x / (760 * scale), p.y / (460 * scale)) for p in points]


def deposited_model(spec, cache, download):
    cid = spec.get("modelCID", spec["cid"])
    source = cache / f"{cid}.sdf"
    if not source.exists() and download:
        # PubChem's PUG-REST limit is five requests per second. Fetch sequentially.
        time.sleep(0.33)
        url = f"https://pubchem.ncbi.nlm.nih.gov/rest/pug/compound/cid/{cid}/SDF?record_type=3d"
        with urllib.request.urlopen(url, timeout=30) as response:
            source.write_bytes(response.read())
    data = source.read_text()
    # PUG-REST writes the retrieval time in the second header line. Pin the
    # coordinate/bond block and CID, which identify the same model across downloads.
    lines = data.splitlines()
    coordinate_block = "\n".join([lines[0], *lines[3:lines.index("M  END") + 1]])
    if hashlib.sha256(coordinate_block.encode()).hexdigest() != spec["sdfSHA256"]:
        raise ValueError(f"Conformer for CID {cid} changed. Review before refreshing.")
    mol = Chem.MolFromMolBlock(data, removeHs=True)
    if mol is None or not mol.GetConformer().Is3D():
        raise ValueError(f"Missing 3D coordinates for CID {cid}")
    return mol


def compute_model(reference):
    mol = Chem.AddHs(reference)
    params = AllChem.ETKDGv3()
    params.randomSeed = 67291
    if AllChem.EmbedMolecule(mol, params) != 0:
        # A second, deterministic embedding can resolve tightly constrained rings.
        params.useRandomCoords = True
        if AllChem.EmbedMolecule(mol, params) != 0:
            raise ValueError("No conformer found for the reviewed graph")
    if AllChem.MMFFHasAllMoleculeParams(mol):
        # Long, flexible bisquaternary ligands can require several thousand steps.
        result = AllChem.MMFFOptimizeMolecule(mol, maxIters=6000)
        if result != 0:
            raise ValueError("Could not relax the computed conformer")
    mol = Chem.RemoveHs(mol)
    # ETKDG overlaps independently embedded salt components. Translate each fragment
    # intact for display. Relative positions between unbonded ions are schematic.
    components = sorted(Chem.GetMolFrags(mol), key=len, reverse=True)
    conf = mol.GetConformer()
    right = max(conf.GetAtomPosition(i).x for i in components[0])
    for fragment in components[1:]:
        shift = right + 3.0 - min(conf.GetAtomPosition(i).x for i in fragment)
        for i in fragment:
            position = conf.GetAtomPosition(i)
            position.x += shift
            conf.SetAtomPosition(i, position)
            right = max(right, position.x)
    return mol


def make_record(did, drug_name, spec, cache, download, experimental):
    reference = read_reference(spec)
    model_graph = Chem.MolFromSmiles(spec.get("modelSMILES", spec["smiles"]))
    # Representative isomers must have precisely the same constitutional structure.
    if Chem.MolToInchiKey(model_graph)[:14] != spec["key"][:14]:
        raise ValueError(f"Wrong representative chemical graph for {did}")
    # Some research ligands only have a published structural diagram. Their
    # reviewed graph links back to that paper, with its exact table in the form.
    url = (f"https://pubchem.ncbi.nlm.nih.gov/compound/{spec['cid']}"
           if "cid" in spec else spec["sourceURL"])
    source = spec.get("modelSource", url)
    if did == "xenon":
        if spec["smiles"] != "[Xe]":
            raise ValueError("Xenon must be a single neutral atom.")
        mol = Chem.Mol(reference)
        mol.AddConformer(Chem.Conformer(1))
        description = "A single xenon atom has no internal bonds or conformational degrees of freedom."
    elif did == "nitrous-oxide":
        # NIST CCCBDB gas-phase measurements, in order N-terminal, N-center, O.
        mol = Chem.Mol(reference)
        assert [a.GetSymbol() for a in mol.GetAtoms()] == ["N", "N", "O"]
        conf = Chem.Conformer(3)
        for index, x in enumerate([-1.1282, 0, 1.1842]):
            conf.SetAtomPosition(index, (x, 0, 0))
        mol.AddConformer(conf)
        description = "Experimental gas-phase geometry from the NIST CCCBDB."
    elif did in experimental:
        pin = experimental[did]
        mol, _ = deposited_structure(pin, model_graph, cache, download)
        source = f"https://www.rcsb.org/structure/{pin['entry']}"
        if pin.get("peptide"):
            description = (f"Receptor-bound DAMGO from cryo-EM, PDB {pin['entry']}, peptide chain "
                           f"{pin['asym']}. The deposited model was fitted at 3.5 Å resolution.")
        else:
            description = (f"Conformation fitted to experimental data, PDB {pin['entry']}, "
                           f"ligand {pin['ccd']}, PDB chain {pin['asym']}.")
    elif "sdfSHA256" in spec:
        mol = deposited_model(spec, cache, download)
        description = f"Computed PubChem 3D conformer, CID {spec.get('modelCID', spec['cid'])}."
    else:
        mol = compute_model(model_graph)
        description = "Illustrative conformer computed with RDKit ETKDGv3 from the linked structure."
    # Recalculate stereochemistry from spatial coordinates before accepting a model.
    # Preserve the reference graph for rendering even when the record leaves a
    # stereocenter unspecified and the conformer depicts one configuration.
    spatial = Chem.Mol(mol)
    Chem.AssignStereochemistryFrom3D(spatial, replaceExistingTags=True)
    if not spatial.HasSubstructMatch(model_graph, useChirality=True) or mol.GetNumAtoms() != reference.GetNumAtoms():
        raise ValueError(f"3D coordinates fail the chemical identity check for {did}")
    Chem.Kekulize(mol, clearAromaticFlags=True)
    conf = mol.GetConformer()
    atoms = []
    for atom in mol.GetAtoms():
        x, y, z = conf.GetAtomPosition(atom.GetIdx())
        atoms.append(dict(element=atom.GetSymbol(), charge=atom.GetFormalCharge(),
                          x=round(x, 4), y=round(y, 4), z=round(z, 4)))
    bonds = [dict(start=bond.GetBeginAtomIdx(), end=bond.GetEndAtomIdx(),
                  order=int(bond.GetBondTypeAsDouble())) for bond in mol.GetBonds()]
    return dict(drugID=did, name=drug_name, formula=spec["formula"], inchiKey=spec["key"],
                sourceURL=url, modelSourceURL=source, chemicalForm=spec.get("form", "Molecular form shown in the linked PubChem record."),
                modelDescription=description, atoms=atoms, bonds=bonds), reference, spatial


def edition_names(roster):
    """Use exact IDs from the reviewed roster. Never match by a similar name."""
    edition = json.loads((CONTENT / "edition.json").read_text())
    records = []
    for pack in edition["packs"]:
        if roster is None or pack != "expanded.json":
            records.extend(json.loads((CONTENT / pack).read_text())["drugs"])
    if roster is not None:
        records.extend(json.loads(roster.read_text()))
    names = {record["id"]: record["name"] for record in records}
    if len(names) != len(records):
        raise ValueError("Repeated compound ID in the edition roster")
    return names


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=Path)
    parser.add_argument("--download", action="store_true")
    parser.add_argument("--check", action="store_true", help="Check all generated bytes without changing assets")
    parser.add_argument("--roster", type=Path, help="Use a pending expansion roster in place of expanded.json")
    args = parser.parse_args()
    args.cache.mkdir(exist_ok=True, parents=True)
    if rdBase.rdkitVersion != "2026.09.3":
        raise ValueError(f"Review structure rendering after changing RDKit versions: {rdBase.rdkitVersion}")
    specs = json.loads((HERE / "identities.json").read_text())
    review = json.loads((HERE / "experimental-sources.json").read_text())
    names = edition_names(args.roster)
    if (set(names) != set(specs) or review["rosterCount"] != len(names)
            or not set(review["models"]).issubset(names)):
        raise ValueError(f"Review identity pins before rebuilding. Missing {sorted(names.keys() - specs.keys())}, "
                         f"unexpected {sorted(specs.keys() - names.keys())}. Check the experimental roster count.")
    if len({spec["key"] for spec in specs.values()}) != len(specs):
        raise ValueError("Multiple entries share a chemical identity. Review aliases before rebuilding.")
    images = OUTPUT / "Depictions"
    models = OUTPUT / "Models"
    annotations = OUTPUT / "Annotations"
    if not set(NOTES).issubset(specs):
        raise ValueError("Note attached to an unknown compound.")
    if not args.check:
        annotations.mkdir(exist_ok=True, parents=True)
        images.mkdir(exist_ok=True, parents=True)
        models.mkdir(exist_ok=True, parents=True)
    mismatches = [path for directory, suffix in [(images, "png"), (models, "json"), (annotations, "json")]
                  for path in directory.glob(f"*.{suffix}") if path.stem not in specs]
    for did, spec in sorted(specs.items()):
        record, reference, spatial = make_record(did, names[did], spec, args.cache, args.download,
                                                 review["models"])
        encoded = json.dumps(record, separators=(",", ":"), ensure_ascii=False) + "\n"
        image, points = draw_structure(reference)
        study = annotation(did, spec["key"], reference, spatial, points, encoded.encode(), image)
        notes = json.dumps(study, separators=(",", ":"), ensure_ascii=False) + "\n"
        for path, data in [(images / f"{did}.png", image), (models / f"{did}.json", encoded.encode()),
                           (annotations / f"{did}.json", notes.encode())]:
            if path.is_file() and path.read_bytes() == data:
                continue
            if args.check:
                mismatches.append(path)
            else:
                path.write_bytes(data)
    glossary = OUTPUT / "Glossary.json"
    definitions = json.dumps(GLOSSARY, indent=2, sort_keys=True, ensure_ascii=False) + "\n"
    if args.check:
        if not glossary.is_file() or glossary.read_text() != definitions:
            mismatches.append(glossary)
    else:
        glossary.write_text(definitions)
    if mismatches:
        raise ValueError("Review missing, changed or orphaned assets: " +
                         ", ".join(str(path.relative_to(OUTPUT)) for path in sorted(mismatches)))
    action = "Verified" if args.check else "Produced"
    print(f"{action} structures, conformers and atom annotations for {len(specs)} compounds.")


if __name__ == "__main__":
    main()
