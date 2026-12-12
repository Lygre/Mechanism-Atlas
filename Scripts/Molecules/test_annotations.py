"""Regression checks for the offline graph analysis. Run with the pinned importer environment."""
import json
from pathlib import Path
import unittest

from rdkit import Chem

from annotations import classify, correspondence, notes_for

IDS = json.loads(Path(__file__).with_name("identities.json").read_text())


def compound(did):
    return Chem.MolFromSmiles(IDS[did]["smiles"])


def motifs(mol):
    return [row["key"] for row in classify(mol)]


class AnnotationTests(unittest.TestCase):
    def test_map_survives_renumbering_and_respects_configurations(self):
        reference = compound("esketamine")
        model = Chem.RenumberAtoms(reference, list(reversed(range(reference.GetNumAtoms()))))
        permutation = correspondence(reference, model)
        self.assertEqual(set(permutation), set(range(model.GetNumAtoms())))
        for atom in reference.GetAtoms():
            self.assertEqual(model.GetAtomWithIdx(permutation[atom.GetIdx()]).GetSymbol(), atom.GetSymbol())
        with self.assertRaises(ValueError):
            correspondence(reference, compound("arketamine"))
        with self.assertRaises(ValueError):
            correspondence(reference, Chem.MolFromSmiles("CO"))
        self.assertTrue(correspondence(compound("ketamine"), model))

    def test_aromatic_fused_and_spiro_are_different(self):
        naphthalene = classify(Chem.MolFromSmiles("c1cccc2ccccc12"))
        benzene = [x for x in naphthalene if x["key"] == "benzene"]
        self.assertEqual(len(benzene), 2)
        self.assertEqual(len(set(benzene[0]["bonds"]) & set(benzene[1]["bonds"])), 1)
        fused = next(x for x in naphthalene if x["key"] == "fused")
        self.assertEqual(len(fused["atoms"]), 10)
        self.assertEqual(len(fused["bonds"]), 11)
        self.assertIn("spiro", motifs(Chem.MolFromSmiles("C1CCC2(CC1)CCCC2")))
        self.assertIn("bridged", motifs(Chem.MolFromSmiles("C1CC2CCC1C2")))
        self.assertNotIn("fused", motifs(Chem.MolFromSmiles("c1ccccc1-c2ccccc2")))

    def test_functional_groups_obey_carbonyl_and_amide_context(self):
        for smiles, include, exclude in [
                ("CC(=O)OC", "ester", ["ether", "ketone", "acid"]),
                ("CC(=O)NC", "amide", ["secondaryAmine", "ketone"]),
                ("COC(=O)NC", "carbamate", ["secondaryAmine", "ester", "ether"]),
                ("CC(=O)O", "acid", ["alcohol", "ester"]),
                ("NCCO", "primaryAmine", ["amide", "phenol"]),
                ("c1cccc(c1)O", "phenol", ["alcohol", "ether"]),
                ("CN(C)C", "tertiaryAmine", ["secondaryAmine"]),
                ("C[N+](C)(C)C", "ammonium", ["tertiaryAmine"]),
                ("C[N+](=O)[O-]", "nitro", ["ammonium"]),
                ("CO[N+](=O)[O-]", "nitrate", ["nitro"]),
                ("C=C(O)C", "enol", ["alcohol", "phenol"]),
                ("CP(=O)(O)C", "phosphinicAcid", ["phosphate"]),
                ("CC(N)=O", "amide", ["primaryAmine", "ketone"])]:
            with self.subTest(smiles=smiles):
                found = motifs(Chem.MolFromSmiles(smiles))
                self.assertIn(include, found)
                self.assertFalse(set(found) & set(exclude))

    def test_distinct_scaffolds_and_salts_in_real_catalog(self):
        for did, expected in {
            "morphine": {"morphinan", "phenol", "alcohol", "tertiaryAmine", "ether", "benzene"},
            "diamorphine": {"morphinan", "ester"},
            "amphetamine": {"phenethylamine", "amphetamine", "primaryAmine"},
            "ketamine": {"arylcyclohexylamine", "ketone", "secondaryAmine"},
            "cocaine": {"tropane", "ester"},
            "metoprolol": {"aryloxypropanolamine", "secondaryAmine"},
            "albuterol": {"arylethanolamine", "alcohol", "phenol"},
            "diazepam": {"benzodiazepine", "amide"},
            "phenobarbital": {"barbiturate"},
            "fentanyl": {"anilidopiperidine", "piperidine", "amide"},
            "caffeine": {"xanthine", "fused"},
            "sodium-oxybate": {"carboxylate", "counterion"},
            "damgo": {"peptide", "amide", "primaryAmine"},
            "nitrous-oxide": {"nitrousOxide"}
        }.items():
            with self.subTest(did=did):
                self.assertTrue(expected <= set(motifs(compound(did))), (did, motifs(compound(did))))
        self.assertNotIn("spiro", motifs(compound("morphine")))
        self.assertEqual(motifs(compound("xenon")), [])
        self.assertNotIn("phenol", motifs(compound("codeine")))
        self.assertEqual(motifs(compound("damgo")).count("peptide"), 4)
        self.assertEqual(motifs(compound("diamorphine")).count("ester"), 2)

    def test_chain_fragments_complete_coverage_without_promoting_them_to_functional_groups(self):
        from annotations import GLOSSARY
        groups = classify(Chem.MolFromSmiles("CCCCCC"))
        self.assertEqual([g["atoms"] for g in groups if g["key"] == "methylene"], [[2], [3]])
        self.assertEqual(GLOSSARY["methylene"]["kind"], "fragment")
        for did in IDS:
            if did == "xenon":
                continue
            mol = compound(did)
            mapped = {a for group in classify(mol) for a in group["atoms"]}
            self.assertEqual(mapped, set(range(mol.GetNumAtoms())), did)

    def test_relevance_requires_specific_drug_and_identified_occurrence(self):
        codeine = classify(compound("codeine"))
        notes = notes_for("codeine", codeine)
        self.assertTrue(notes)
        self.assertEqual(codeine[notes[0]["group"]]["key"], "methoxy")
        self.assertFalse(notes_for("unlisted", codeine))
        with self.assertRaises(ValueError):
            notes_for("codeine", [])
        with self.assertRaises(ValueError):
            notes_for("codeine", codeine * 2)


if __name__ == "__main__":
    unittest.main()
