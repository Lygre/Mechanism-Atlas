"""Target evidence for older ingredients and investigational agents.

Keep species and experimental preparations with each endpoint. A converted
ingredient is linked through its metabolite, not assigned that molecule's
binding affinity. Family-level results identify the example used in the map.
"""
STUDIES = {
    "acetyldihydrocodeine": [
        ("OPRM1", "was assayed at", "https://www.ebi.ac.uk/chembl/api/data/activity/13849078.json",
         "Acetyldihydrocodeine · ChEMBL activity 13849078",
         "In HEK293 cells, 10 µM acetyldihydrocodeine displaced only 5% of the labeled diprenorphine signal at μ receptors. A single concentration cannot establish an affinity or a functional response.")],
    "bezitramide": [
        ("OPRM1", "was assayed at", "6132825", "Leysen et al. · Sufentanil displacement",
         "Bezitramide was included in the rat tissue study of competition for labeled sufentanil binding at μ sites. The assay does not establish how the parent compound and its metabolites contribute to effects in people.")],
    "dextromoramide": [
        ("OPRM1", "displaces a tracer at", "6132825", "Leysen et al. · Sufentanil displacement",
         "Dextromoramide displaced labeled sufentanil in membranes from rat brain and spinal cord. The experiment identified μ-receptor binding sites.")],
    "ethylmorphine": [
        ("OPRM1", "binds to", "1851921", "Chen et al. · μ-opioid binding in rat brain",
         "Ethylmorphine had a higher Kᵢ than codeine but a lower Kᵢ than pholcodine in a labeled DAMGO binding assay. The lower value indicates greater affinity in this preparation.")],
    "levomethadone": [
        ("OPRM1", "activates", "20659105", "Methadone enantiomers · Locus coeruleus recordings",
         "In rat brain slices, L-methadone activated μ receptors and hyperpolarized locus coeruleus neurons. Both enantiomers produced a maximum hyperpolarization of about 30 mV.")],
    "loperamide-oxide": [
        ("OPRM1", "acts through loperamide at", "7628301", "Loperamide oxide · Intestinal metabolism",
         "Investigators found conversion of loperamide oxide to loperamide in the gut of rats, dogs and humans. The receptor pathway shown is that of the active metabolite.",
         ("PMC3319967", "Loperamide · Intestinal opioid signaling",
          "In the intestinal study, loperamide acted through μ receptors. The experiment concerns the metabolite of loperamide oxide."))],
    "nicomorphine": [
        ("OPRM1", "acts through morphine at", "7889023", "Nicomorphine · Human pharmacokinetics",
         "Investigators observed rapid hydrolysis of nicomorphine to morphine in patients. The map illustrates the resulting morphine pathway.",
         ("1851921", "Chen et al. · μ-opioid binding in rat brain",
          "Morphine, a metabolite of nicomorphine, bound to μ receptors in rat brain homogenates with a Kᵢ of 1.2 nM. The value applies to morphine."))],
    "ondelopran": [
        ("OPRM1", "antagonizes", "PMC9574013", "Investigational treatments for alcohol use disorder · Ondelopran",
         "The review identifies ondelopran (LY2196044) as a nonselective opioid receptor antagonist. The μ receptor illustrates one part of this profile.")],
    "phenoperidine": [
        ("OPRM1", "was assayed at", "6132825", "Leysen et al. · Sufentanil displacement",
         "Phenoperidine was tested in a panel of analgesics competing for labeled sufentanil binding to μ sites in rat tissue. The assay measures binding separately from receptor activation.")],
    "pholcodine": [
        ("OPRM1", "binds to", "1851921", "Chen et al. · μ-opioid binding in rat brain",
         "In the rat brain DAMGO displacement assay, pholcodine had a higher Kᵢ than morphine, codeine or ethylmorphine. This assay measures binding affinity.")],
    "piritramide": [
        ("OPRM1", "activates", "8908225", "Piritramide · Pharmacokinetics in surgical patients",
         "The authors describe piritramide as a full μ-receptor agonist. Their study measured drug disposition in surgical patients.")],
    "viminol": [
        ("OPRM1", "was studied at the receptor family including", "38816", "Viminol · Stereoisomer pharmacology",
         "Investigators reported opioid binding and described differing agonist and antagonist effects across viminol stereoisomers. The μ receptor illustrates the family. The study does not establish a single direction of action for viminol.")],
    "amineptine": [
        ("SLC6A3", "inhibits uptake via", "3625193", "Amineptine · Striatal dopamine uptake",
         "At 10 µM in isolated rat striatal nerve terminals, amineptine fully inhibited uptake of labeled dopamine while producing relatively little dopamine release.")],
    "imipramine-oxide": [
        ("SLC6A4", "is linked through imipramine to", "9881651", "Imipramine N-oxide · Reduction in rat blood",
         "Rat blood reduced imipramine N-oxide to imipramine in a quinone-dependent reaction. The transporter pathway shown is that of imipramine.",
         ("PMC8036657", "Tricyclic antidepressants · Transporter pharmacology",
          "Imipramine inhibits serotonin and norepinephrine reuptake. The review describes greater activity for serotonin uptake in this comparison."))],
    "iproclozide": [
        ("MAOA", "inhibits the enzyme family including", "6794533", "Iproclozide · Monoamine oxidase inhibition",
         "The clinical report identifies iproclozide as a monoamine oxidase inhibitor. MAO-A illustrates the enzyme family. The report did not resolve isoform selectivity.")],
    "medifoxamine": [
        ("HTR2A", "binds to", "7988407", "Medifoxamine · Serotonin binding sites",
         "The authors report in vitro Kᵢ values near 1 µM at both 5-HT2A and 5-HT2C sites. Binding alone cannot establish the direction of signaling.")],
    "melitracen": [
        ("SLC6A4", "inhibits uptake via", "PMC12344999", "Melitracen · Antidepressant pharmacology",
         "The authors describe inhibition of serotonin and norepinephrine reuptake at presynaptic terminals. The clinical study tested a combination product."),
        ("SLC6A2", "inhibits uptake via", "PMC12344999", "Melitracen · Antidepressant pharmacology",
         "The review of melitracen pharmacology in this study includes inhibition of norepinephrine reuptake.")],
    "minaprine": [
        ("MAOA", "is associated with reduced activity of", "3954800", "Minaprine · Monoamine oxidase in rat brain",
         "Minaprine was a weak inhibitor of both MAO isoforms in vitro. Transient MAO-A inhibition after exposure in rats suggested a contribution from metabolites.")],
    "nialamide": [
        ("MAOA", "inhibits", "7901387", "Nialamide · Brain monoamine oxidation in rats",
         "In a rat study of both MAO isoforms, nialamide inhibited monoamine oxidase activity without a corresponding increase in brain GABA. The map shows MAO-A.")],
    "opipramol": [
        ("HRH1", "antagonizes", "11199949", "Opipramol · Receptor profile",
         "The study background describes histamine H1 blockade alongside dopamine and serotonin receptor effects and affinity for sigma receptors.")],
    "oxaflozane": [
        ("HTR1A", "acts through flumexadol at", "PMC13308888", "Dual serotonin receptor ligands · Oxaflozane",
         "Hepatic dealkylation yields flumexadol. The review attributes agonism at 5-HT1A and 5-HT2C receptors to this metabolite.")],
    "pivagabine": [
        ("GABRA1", "altered stress responses involving", "10101733", "Pivagabine · Cortical membranes in rats",
         "Pivagabine attenuated a stress-induced increase in tracer binding to the GABA-A receptor complex in rat cortex. This observation does not establish direct binding or α1 selectivity.")],
    "quinupramine": [
        ("HRH1", "binds to", "6098759", "Quinupramine · Rat brain receptor binding",
         "Quinupramine showed high affinity for histamine H1 and muscarinic sites in a panel of receptor binding assays using rat brain membranes.")],
}
