"""Compound-level corrections and extensions to the indexed mechanisms.

Each tuple is a target gene, relation, PubMed ID (or monograph), locator/title and
an original summary. Experimental and clinical findings retain their own scope.
"""
NALBUPHINE = "https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=38569b5f-fb37-135e-e063-6294a90a54df"
STUDIES = {
    "nalbuphine": [
        ("OPRK1", "activates", NALBUPHINE, "Nalbuphine · Clinical Pharmacology",
         "The product label describes κ agonism as part of nalbuphine’s mixed opioid profile."),
        ("OPRM1", "antagonizes", NALBUPHINE, "Nalbuphine · Clinical Pharmacology",
         "The label describes μ antagonism. This can oppose effects of a μ agonist.")],
    "xenon": [("GRIN1", "inhibits", "18073551", "Xenon and isoflurane · NMDA electrophysiology",
               "In receptor recordings, xenon inhibited NMDA responses more strongly as glycine concentration fell, consistent with competition at the co-agonist site.")],
    "tianeptine": [("OPRM1", "activates", "25026323", "Tianeptine · receptor binding and functional assays",
                    "Tianeptine activated μ receptors in cellular G protein and cAMP assays. The experiment does not establish a clinical antidepressant mechanism.")],
    "trimebutine": [("OPRM1", "acts at peripheral", "9364286", "Trimebutine · gastrointestinal pharmacology",
                     "The review describes peripheral μ, κ and δ opioid agonism and altered gastrointestinal peptide release.")],
    "ifenprodil": [("GRIN2B", "inhibits", "26170175", "Ifenprodil · NMDA receptor conformational changes",
                    "Ifenprodil inhibited GluN2B-containing receptors in a study of NMDA receptor conformations.")],
    "tofisopam": [("PDE4A", "inhibits", "20967473", "Tofisopam · phosphodiesterase assays",
                   "Tofisopam inhibited several phosphodiesterase isoenzymes, including PDE4A1. The assay does not establish which mechanism accounts for clinical effects.")],
    "etifoxine": [("GABRB2", "modulates", "12871647", "Etifoxine · GABA-A β subunits",
                   "Experimental GABA-A responses to etifoxine depended on the β subunit. The mapped β2 gene is a subunit example.")],
    "brexanolone": [("GABRA1", "positively modulates", "40562419", "Neurosteroid GABA-A modulators · review",
                     "Brexanolone is a neurosteroid positive allosteric modulator of GABA-A receptors. The α1 subunit illustrates the receptor family.")],
    "clomethiazole": [("GABRA1", "potentiates responses at", "1319334", "Chlormethiazole · inhibitory currents",
                       "The drug increased GABA-evoked currents and channel open probability in the studied preparations. The α1 subunit is a family example.")],
    "reboxetine": [("SLC6A2", "inhibits", "10812041", "Reboxetine · uptake measurements",
                    "In vitro and in vivo pharmacology identified preferential inhibition of norepinephrine uptake.")],
    "daridorexant": [("HCRTR1", "antagonizes", "42710466", "Dual orexin antagonists · sleep parameters",
                      "Daridorexant antagonizes both orexin receptors. The review evaluated sleep outcomes in randomized human studies.")],
    "5-hydroxytryptophan": [("DDC", "is converted to serotonin by", "NBK545168", "Serotonin synthesis",
                              "Decarboxylation of 5-hydroxy-L-tryptophan produces serotonin.")],
    "tryptophan": [("DDC", "enters the pathway involving", "NBK545168", "Serotonin synthesis",
                    "Tryptophan is hydroxylated to 5-hydroxytryptophan before the decarboxylase step that yields serotonin.")],
    "alaproclate": [("SLC6A4", "reduces uptake via", "3929296", "Serotonin uptake inhibitors · animal study",
                     "Alaproclate was studied as a serotonin uptake inhibitor in an experiment examining interactions with cholinergic signaling.")],
    "zimeldine": [("SLC6A4", "reduces uptake via", "3929296", "Serotonin uptake inhibitors · animal study",
                   "Zimeldine was a serotonin uptake inhibitor comparator in a study of cholinergic responses in rodents.")],
    "ketobemidone": [("OPRM1", "was tested at", "35072756", "Synthetic opioids · affinity and activation panel",
                      "Ketobemidone was included in a panel comparing μ-receptor affinity and functional activity across experimental preparations.")],
}
for key in ["diethyl-ether", "chloroform"]:
    STUDIES[key] = [("GLRA1", "potentiates", "10049183", "Anesthetics · recombinant glycine receptor currents",
                     "The anesthetic enhanced glycine-evoked responses at recombinant human α1 glycine receptors.")]
