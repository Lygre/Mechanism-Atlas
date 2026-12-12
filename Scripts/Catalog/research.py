"""Assemble sourced compound observations from published pharmacology panels.

Each row in research-panels.json names a paper, a locator and a specific
reported observation. The assay system and endpoint stay attached to that
paper. A pharmacological probe's target is not a clinical drug indication.
"""
from collections import Counter
import json
import pathlib
import re

HERE = pathlib.Path(__file__).resolve().parent
ARTIFACTS = HERE.parents[1] / ".build-artifacts/v1.2"
panels = {}

# Preserve the distinction between a primary measurement and a secondary
# source summarizing other studies. Neither establishes an effect in patients.
REVIEWS = {"12028769", "13064788", "13242166"}
PREDICATES = {
    "Agonism": "activates",
    "Partial agonism": "partially activates",
    "Partial agonism via psilocin": "acts through psilocin at",
    "Antagonism": "antagonizes",
    "Positive allosteric modulation": "positively modulates",
    "Receptor binding": "binds to",
    "Transporter binding": "interacts with",
    "Radioligand displacement": "displaces a tracer at",
    "Uptake inhibition": "inhibits uptake via",
}


def panel(pmc, title, collection, subclass, gene, target, action, system, measure, summary):
    panels[pmc] = dict(
        direct=pmc not in REVIEWS,
        sourceURL="https://pmc.ncbi.nlm.nih.gov/articles/PMC" + pmc + "/",
        sourceTitle=title, collections=[collection], subclass=subclass, gene=gene,
        target=target, action=action, system=system, measure=measure, summary=summary,
    )

panel("13068902", "Norman et al. (2026) · Functional analysis of 53 benzodiazepines",
      "Sedatives", "Benzodiazepine-site modulators", "GABRA1", "GABA-A receptor (α1β2γ2)",
      "Positive allosteric modulation", "CHO cells expressing human α1β2γ2 GABA-A receptors",
      "Patch-clamp recording of GABA-evoked ion current",
      "In a recombinant receptor assay, {name} enhanced the current evoked by GABA at a human GABA-A receptor subtype.")
panel("11893489", "Kundu et al. (2025) · NMDA receptor binding and ERK activation",
      "Dissociatives", "NMDA receptor research ligands", "GRIN1", "NMDA receptor",
      "Radioligand displacement", "HEK-293 cells transfected with GluN2B, as reported by the investigators",
      "Displacement of radiolabeled TCP and ERK activation",
      "{name} was studied in an NMDA receptor binding panel. These experiments characterize receptor interactions without establishing dissociation in people.")
for pmc, title in [
    ("6500773", "Eshleman et al. (2018) · Monoamine transport in cathinone and benzofuran assays"),
    ("8348686", "Kolaczynska et al. (2021) · Pyrovalerone analogues and monoamine transport"),
]:
    panel(pmc, title, "Stimulants", "Monoamine transporter ligands", "SLC6A3", "Dopamine transporter",
          "Uptake inhibition", "HEK-293 cells expressing the human dopamine transporter",
          "Inhibition of radiolabeled dopamine uptake",
          "{name} inhibited dopamine uptake in a cell assay. Transporter-mediated release requires a separate measurement.")
for pmc, title in [
    ("11026150", "Kozell et al. (2024) · Binding and functional assays of 19 substituted nitazenes"),
    ("12147671", "Kozell et al. (2025) · Opioid receptor pharmacology of nitazene variants"),
]:
    panel(pmc, title, "Opioids", "Benzimidazole opioids", "OPRM1", "μ-opioid receptor",
          "Agonism", "CHO cells expressing the human μ-opioid receptor",
          "Radioligand displacement and G-protein activation",
          "{name} bound to the human μ-opioid receptor and activated G-protein signaling in a recombinant system.")
panel("10680598", "Tsai et al. (2023) · Functional profiles of fentanyl and nitazene analogues",
      "Opioids", "Fentanyl analogues", "OPRM1", "μ-opioid receptor", "Agonism",
      "HEK cells expressing the human μ-opioid receptor", "cAMP inhibition and β-arrestin 2 recruitment",
      "In cell assays, {name} activated the μ-opioid receptor through two measured signaling pathways.")

for pmc, title in [
    ("5193076", "Eshleman et al. (2017) · Cathinone uptake and release at human transporters"),
    ("8269116", "Luethi et al. (2019) · Monoaminergic effects of MDMA, methylone and MDPV metabolites"),
]:
    panels[pmc] = dict(panels["6500773"], sourceTitle=title,
                       sourceURL=f"https://pmc.ncbi.nlm.nih.gov/articles/PMC{pmc}/")

for pmc, title in [
    ("4912077", "Wallach et al. (2016) · Diphenidine analogues at NMDA receptors"),
    ("6899220", "Wallach et al. (2019) · Fluorolintane and positional isomers"),
    ("5084681", "Kang et al. (2017) · Ephenidine and NMDA receptor inhibition"),
]:
    panel(pmc, title, "Dissociatives", "NMDA receptor research ligands", "GRIN1", "NMDA receptor",
          "Radioligand displacement", "Rat brain membrane preparation", "Competition with radiolabeled MK-801",
          "{name} competed for binding at the NMDA receptor channel in a rat brain preparation.")

panel("8034271", "Hassanien et al. (2020) · Fentanyl analogues at human μ-opioid receptors",
      "Opioids", "Fentanyl analogues", "OPRM1", "μ-opioid receptor", "Receptor binding",
      "CHO cells expressing the human μ-opioid receptor", "Competition binding affinity",
      "{name} bound to the μ-opioid receptor in a recombinant cell assay. Affinity measures receptor binding separately from the size of a functional response.")
panel("5809328", "Baumann et al. (2017) · Synthetic opioids in receptor and mouse studies",
      "Opioids", "Synthetic opioids", "OPRM1", "μ-opioid receptor", "Agonism",
      "CHO cells expressing mouse MOR-1", "Receptor binding and G-protein activation",
      "{name} bound to and activated the mouse μ-opioid receptor in cell assays.")
panel("7327383", "Proudman et al. (2020) · α-adrenoceptor antagonist binding",
      "Autonomic Drugs", "Adrenergic receptor research ligands", "ADRA1A", "α1A-adrenoceptor", "Receptor binding",
      "CHO cells expressing the human α1A-adrenoceptor", "Competition with radiolabeled prazosin",
      "{name} was tested for affinity across human α1-adrenoceptor subtypes. The α1A measurement is shown here.")
panel("8343220", "Proudman et al. (2021) · Human α1-adrenoceptor agonist selectivity",
      "Autonomic Drugs", "Adrenergic receptor research ligands", "ADRA1A", "α1A-adrenoceptor", "Agonism",
      "CHO cells expressing the human α1A-adrenoceptor", "Intracellular calcium mobilization",
      "{name} elicited a calcium response in cells expressing human α1A-adrenoceptors. This assay examines one component of its pharmacology.")
panel("12028769", "Gao et al. (2025) · Investigational monotherapies for depressive disorders",
      "Antidepressants", "Investigational antidepressants", "", "", "",
      "Review of investigational treatments for depressive disorders", "Pharmacological target under investigation",
      "{name} has been investigated for depressive disorders. The reviewed mechanism is a research hypothesis about its therapeutic action.")


panel("3572571", "Simmler et al. · In vitro pharmacology of designer cathinones",
      "Stimulants", "Monoamine transporter ligands", "SLC6A3", "Dopamine transporter",
      "Uptake inhibition", "HEK-293 cells expressing human dopamine transporters",
      "Dopamine uptake inhibition", "{name} inhibited dopamine uptake at DAT in a recombinant cell assay.")
panel("3582025", "Iversen et al. · Neurochemical profiles of novel psychoactive substances",
      "Stimulants", "Monoamine transporter ligands", "SLC6A2", "Norepinephrine transporter",
      "Uptake inhibition", "In vitro transporter activity panel",
      "Norepinephrine transporter inhibition", "{name} inhibited norepinephrine transport in vitro.")
panel("13064788", "Dodd et al. (2025) · Central nervous system stimulants",
      "Stimulants", "Phenidate derivatives", "SLC6A3", "Dopamine transporter",
      "Transporter binding", "Review of central stimulant pharmacology", "Transporter interactions",
      "{name} interacts with dopamine and norepinephrine transporters, two targets also studied for methylphenidate.")
panel("7923387", "Obeng et al. · Mitragynine and 7-hydroxymitragynine at opioid receptors",
      "Opioids", "Kratom alkaloids", "OPRM1", "μ-opioid receptor",
      "Receptor binding", "CHO cell membranes expressing human μ-opioid receptors", "Competition with labeled DAMGO",
      "The kratom alkaloid {name} bound to human μ-opioid receptors in vitro. The functional response depends on the assay.")
panel("4119213", "Gassaway et al. (2014) · Tianeptine at the μ-opioid receptor",
      "Antidepressants", "Atypical antidepressants", "OPRM1", "μ-opioid receptor",
      "Agonism", "Recombinant μ-opioid receptor assay", "G-protein activation",
      "{name} is an atypical antidepressant with experimentally demonstrated agonism at the μ-opioid receptor.")
panels["4119213"]["collections"].append("Opioids")
panel("13242166", "Alexander et al. · The Concise Guide to Pharmacology 2025/26, G protein-coupled receptors",
      "", "", "", "", "", "IUPHAR/BPS expert review of receptor pharmacology",
      "Curated ligand activity at the specified receptor subtype", "")


def slug(name):
    text = name.lower().replace("α", "alpha").replace("β", "beta")
    return re.sub("[^a-z0-9]+", "-", text).strip("-")


def main():
    compounds = []
    for key, record in json.loads((HERE / "research-panels.json").read_text()):
        compound = {**panels[key], **record}
        compound.setdefault("id", slug(compound["name"]))
        compound["summary"] = compound["summary"].format(name=compound["name"])
        compound["action"] = PREDICATES[compound["action"]]
        for field in ("id", "name", "collections", "gene", "target", "locator", "result", "summary"):
            if not compound[field]:
                raise ValueError(f"Missing {field} for {record['name']} in PMC{key}")
        compounds.append(compound)
    counts = Counter(row["id"] for row in compounds)
    assert max(counts.values()) == 1, [key for key in counts if counts[key] > 1]
    ARTIFACTS.mkdir(parents=True, exist_ok=True)
    (ARTIFACTS / "research.json").write_text(json.dumps(compounds, ensure_ascii=False, indent=2) + "\n")
    print(len(compounds), Counter(c for row in compounds for c in row["collections"]))


if __name__ == "__main__":
    main()
