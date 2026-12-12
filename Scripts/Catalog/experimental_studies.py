"""Curated observations for ingredients with limited target evidence.

The first group measures a preparation without resolving a molecular target.
Only the second group supplies a target or a documented active metabolite.
"""

# These particular claims use a representative protein to explain a pathway.
# A different assay for the same substance can still have a resolved target.
PATHWAY_EXAMPLES = {
    ("2-benzhydryloxyethyl-diethyl-methylammonium-iodide", "ext-target-chrm3"),
    ("aceclidine", "ext-target-chrm3"),
    ("adrenalone", "aut-alpha1"),
    ("almitrine", "ext-target-kcnma1"),
    ("azapetine", "aut-alpha1"),
    ("bamethan", "aut-beta2"),
    ("bemegride", "ext-target-gabra1"),
    ("benzilone", "ext-target-chrm3"),
    ("bevonium", "ext-target-chrm3"),
    ("bietaserpine", "ext-target-slc18a2"),
    ("brexanolone", "ext-target-gabra1"),
    ("cafedrine", "aut-beta2"),
    ("camylofin", "ext-target-chrm3"),
    ("cathine", "aut-beta1"),
    ("cimetropium-bromide", "ext-target-chrm3"),
    ("clomethiazole", "ext-target-gabra1"),
    ("cyclopentamine", "aut-beta2"),
    ("desfesoterodine", "ext-target-chrm3"),
    ("difemerine", "ext-target-chrm3"),
    ("dihexyverine", "ext-target-chrm3"),
    ("dimetofrine", "aut-alpha1"),
    ("dopexamine", "ext-target-drd1"),
    ("emepronium", "ext-target-chrm3"),
    ("etifoxine", "ext-target-gabrb2"),
    ("fazadinium-bromide", "ext-target-chrna1"),
    ("fenoxazoline", "aut-alpha1"),
    ("fenozolone", "st-dat"),
    ("fenozolone", "st-net"),
    ("fenpiverinium", "ext-target-chrm3"),
    ("fentonium", "ext-target-chrm3"),
    ("gabapentin", "ext-target-cacna2d1"),
    ("gepefrine", "aut-alpha1"),
    ("guanazodine", "ext-target-slc18a2"),
    ("guanoclor", "ext-target-slc18a2"),
    ("guanoxabenz", "ext-target-adra2a"),
    ("guanoxan", "aut-alpha1"),
    ("homatropine-methylbromide", "ext-target-chrm3"),
    ("hydroxyamfetamine", "aut-alpha1"),
    ("ibopamine", "ext-target-drd1"),
    ("indanazoline", "aut-alpha1"),
    ("iproclozide", "ext-target-maoa"),
    ("isometheptene", "aut-alpha1"),
    ("isometheptene", "aut-beta1"),
    ("isoxsuprine", "aut-beta2"),
    ("levmetamfetamine", "st-net"),
    ("loprazolam", "ext-target-gabra1"),
    ("mebeverine", "ext-target-scn9a"),
    ("methoserpidine", "ext-target-slc18a2"),
    ("methylatropine", "ext-target-chrm3"),
    ("metizoline", "aut-alpha1"),
    ("moxisylyte", "aut-alpha1"),
    ("norfenefrine", "aut-alpha1"),
    ("ondelopran", "op-mor"),
    ("oxitropium-bromide", "ext-target-chrm3"),
    ("pipenzolate", "ext-target-chrna1"),
    ("propentofylline", "ext-target-slc29a1"),
    ("racemic-methyldopa", "ext-target-adra2a"),
    ("remimazolam", "ext-target-gabra1"),
    ("rociverine", "ext-target-chrm3"),
    ("terodiline", "ext-target-chrm3"),
    ("tiemonium-iodide", "ext-target-chrm3"),
    ("tolonidine", "ext-target-adra2a"),
    ("trimazosin", "aut-alpha1"),
    ("tropatepine", "ext-target-chrm1"),
    ("tymazoline", "aut-alpha1"),
    ("viminol", "op-mor"),
    ("xylazine", "ext-target-adra2a"),
}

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
