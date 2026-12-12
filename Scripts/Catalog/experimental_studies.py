"""Curated observations for ingredients with limited target evidence.

The first group measures a preparation without resolving a molecular target.
Only the second group supplies a target or a documented active metabolite.
"""

PREPARATIONS = {
    "paraldehyde": (
        "13662589", "Sympathetic ganglion transmission", "Isolated rat superior cervical ganglion",
        "Ganglion response to nerve stimulation and applied acetylcholine",
        "reversibly blocked", "Ganglionic transmission",
        "Paraldehyde blocked transmission while the ganglion still responded to added acetylcholine. The investigators proposed reduced transmitter release at the presynaptic terminal."),
    "methylpentynol": (
        "13662589", "Sympathetic ganglion transmission", "Isolated rat superior cervical ganglion",
        "Electrical recordings during nerve stimulation",
        "reversibly blocked", "Ganglionic transmission",
        "Methylpentynol interrupted transmission through the ganglion. The preganglionic nerve fiber still conducted at the concentrations that produced this block."),
    "tiropramide": (
        "6114146", "Tiropramide and smooth muscle relaxation", "Isolated rabbit colon",
        "Muscle contraction, cyclic AMP and phosphodiesterase activity",
        "relaxed", "Colonic smooth muscle",
        "Cyclic AMP rose as tiropramide relaxed the preparation. Inhibiting phosphodiesterase in homogenates required about ten times the concentration that relaxed the muscle. This limits a simple enzyme-inhibition explanation."),
    "cyclobarbital": (
        "8638929", "Barbiturates and hepatic cytochrome P450", "Cultured rat hepatocytes",
        "Amounts of CYP2B1/2 and CYP2C6",
        "increased", "Hepatic enzyme expression",
        "After exposure to 1 mM cyclobarbital, the cells contained more CYP2B1/2 and CYP2C6. This experiment addressed metabolic enzyme regulation. It leaves the mechanism of sedation open."),
    "allobarbital": (
        "8313534", "Barbiturates and hepatic enzyme induction", "Male rats without prior experimental initiation",
        "Liver CYP2B-associated monooxygenase activity",
        "increased", "Hepatic enzyme activity",
        "Allobarbital produced relatively weak induction of hepatic CYP2B activity in this experiment. An enzyme response in rat liver cannot explain the sedative action in people."),
    "nikethamide": (
        "18425309", "Nikethamide and respiratory rhythm", "Medullary slices from neonatal rats",
        "Rhythmic discharge before and after ketanserin",
        "altered", "Respiratory rhythm",
        "Ketanserin reversed the change in cycle duration and only partly reversed the amplitude change. The authors proposed a contribution from 5-HT₂A signaling. The experiment did not test direct receptor binding."),
    "etybenzatropine": (
        "3757290", "Central muscarinic control of heart rate", "Cat brainstem stimulation",
        "Heart rate response to cholinergic stimulation of vagal nuclei",
        "opposed", "Vagally mediated slowing of heart rate",
        "Ethylbenztropine opposed the slowing of heart rate after stimulation with carbachol or pilocarpine. This functional evidence suggests a muscarinic component without resolving the subtype or stereochemistry."),
}

# Preserve non-confirming assays, including an inconclusive result rather
# than estimating a consensus potency. These are screen readouts only.
SCREENS = {
    "dimetacrine": (94280, "CYP2D6", [
        (891, "Active", "The screen classified dimetacrine as active with an inhibitor phenotype. The concentration response was partial.")]),
    "pyrithyldione": (4994, "CYP1A2", [
        (1671199, "Active", "The reporter assay classified pyrithyldione as active with an inhibitor phenotype."),
        (410, "Inactive", "A separate CYP1A2 screen classified the same compound as inactive. Activity depends on assay conditions.")]),
    "carbromal": (6488, "CYP2D6", [
        (2284394, "Active", "Carbromal was active in the CYP2D6 screen."),
        (1671196, "Inconclusive", "Another analysis classified the result as inconclusive. The individual replicates included both inhibitor and inactive calls.")]),
}
