"""Compound-specific observations for the sedative catalog.

Older binding experiments predate modern GABA-A subunit nomenclature. The
atlas labels GABRA1 as an example of this receptor family. Only studies of
defined subunits support subunit-level conclusions. Preserve the distinction
between binding, changes to currents, and indirect behavioral evidence.
"""


def monograph(cid):
    return f"https://pubchem.ncbi.nlm.nih.gov/compound/{cid}#section=Mechanism-of-Action"


# Shared PubMed identifiers use the same locator because the edition indexes
# bibliography entries by URL. Each drug retains its own result and scope.
# In the 1983 and 1988 assays below, 5-HT2 is the historical name for the
# receptor later renamed 5-HT2A (PMID 8028479). These assays predate the
# modern subtype panel and cannot establish selectivity within that family.
STUDIES = {
    "amobarbital": [
        ("GABRA1", "prolongs responses at", "15381635", "Amobarbital · rat thalamic slices",
         "Amobarbital increased the duration of channel bursts and slowed the decay of inhibitory currents in rat thalamic neurons. GABA-A antagonists reversed the suppression of firing.")],
    "aprobarbital": [
        ("GABRA1", "potentiates responses at", monograph(6464), "Aprobarbital · DrugBank via PubChem",
         "The monograph attributes part of aprobarbital’s depressant action to enhanced GABA-A signaling through a site distinct from the benzodiazepine site.")],
    "barbital": [
        ("GABRA1", "enhances benzodiazepine-site tracer binding at", "2906155", "Barbiturates · in vivo tracer binding",
         "Barbital increased benzodiazepine-site tracer binding in cerebral cortex and cerebellum. It was the least potent of the five barbiturates tested in this assay.")],
    "benzoctamine": [
        ("HTR2A", "antagonizes", "6311738", "Benzoctamine · vascular receptor assays",
         "Benzoctamine competitively opposed serotonin responses at sites then called 5-HT2 and also blocked adrenergic α receptors. These vascular assays do not establish the mechanism of anxiety relief.")],
    "bromazepam": [
        ("GABRA1", "potentiates responses at", "36097257", "Chlornordiazepam and comparator drugs · voltage clamp",
         "Bromazepam amplified currents evoked by GABA in receptors containing α1. This experiment distinguished peak current from the time taken for the response to decay.")],
    "bromisoval": [
        ("GABRA1", "prolongs responses at", "36462491", "Bromovalerylurea · rat cortical recordings",
         "Bromisoval prolonged spontaneous GABA-A inhibitory currents in rat cortical neurons. The effect persisted in the presence of the benzodiazepine-site antagonist flumazenil.")],
    "butobarbital": [
        ("GABRA1", "enhances GABA binding at", "6267224", "Butobarbitone · rat brain membrane binding",
         "Butobarbital increased GABA binding in isolated rat brain membranes. This measurement describes ligand binding and leaves the time course of channel opening unresolved.")],
    "camazepam": [
        ("GABRA1", "binds the benzodiazepine site of", "2874815", "Camazepam and ketazolam · stereoselective binding",
         "In radioligand displacement assays, the (+) enantiomer of camazepam had roughly fourteen times the affinity of the (−) enantiomer.")],
    "captodiame": [
        ("HTR2C", "antagonizes", "23863923", "Captodiamine · hypothalamic signaling",
         "A preclinical study implicated both serotonin 5-HT2C antagonism and sigma-1 agonism in the increase in hypothalamic BDNF observed with captodiame.")],
    "carisoprodol": [
        ("GABRA1", "modulates and can activate", "19244096", "Carisoprodol · recombinant human receptors",
         "Carisoprodol increased the response of human α1β2γ2 GABA-A receptors to GABA and could open channels on its own. The experiment tested the parent compound directly.")],
    "chloral-hydrate": [
        ("GABRA1", "acts through a metabolite that potentiates", "8383736", "Trichloroethanol · hippocampal recordings",
         "Trichloroethanol, the active metabolite of chloral hydrate, enhanced GABA-A synaptic inhibition in hippocampal neurons.")],
    "cinolazepam": [
        ("GABRA1", "potentiates responses at", monograph(3033621), "Cinolazepam · DrugBank via PubChem",
         "The monograph describes cinolazepam acting through the central benzodiazepine site to amplify GABA-mediated inhibition in pathways involved in arousal.")],
    "clotiazepam": [
        ("GABRA1", "potentiates responses at", "18604239", "Clotiazepam · recombinant receptor recordings",
         "Clotiazepam increased sensitivity to GABA in oocytes expressing α1β2 receptors with γ1 or γ2S subunits. The magnitude depended on the γ subunit and receptor mixture.")],
    "cloxazolam": [
        ("GABRA1", "forms metabolites that bind the benzodiazepine site of", "2857046", "Benzodiazepines and metabolites · affinity and activity",
         "Cloxazolam itself showed low affinity in vitro. Its metabolites combined high binding affinity with activity in animal tests, suggesting a role for metabolism in its effects.")],
    "dimdazenil": [
        ("GABRA1", "partially potentiates responses at", "19345644", "EVT 201 · crossover study of insomnia",
         "The trial identifies dimdazenil (EVT 201) as a partial positive allosteric modulator of GABA-A receptors. The clinical study measured sleep outcomes and did not isolate receptor subtypes.")],
    "ethyl-loflazepate": [
        ("GABRA1", "potentiates responses at", "2861304", "Ethyl loflazepate · binding and cerebellar recordings",
         "Ethyl loflazepate and its metabolite CM7116 enhanced GABA suppression of Purkinje cell firing. CM7116 also displaced labeled diazepam more potently than the parent compound.")],
    "fabomotizole": [
        ("MAOA", "binds a regulatory site on", "34064275", "Fabomotizole · radioligand binding reviewed in the introduction",
         "The authors report micromolar affinity for a regulatory site on monoamine oxidase A. They also describe sigma-1 binding. The binding result alone cannot establish which target mediates a clinical effect.")],
    "heptabarbital": [
        ("GABRA1", "potentiates responses at", monograph(10518), "Heptabarbital · DrugBank via PubChem",
         "The monograph describes heptabarbital increasing the inhibitory effect of GABA at its receptor. The entry gives a barbiturate mechanism without assigning a particular receptor subtype.")],
    "hexobarbital": [
        ("GABRA1", "potentiates responses at", "2427687", "Barbiturates · GABA-dependent chloride flux",
         "Hexobarbital enhanced chloride movement in response to GABA in brain membrane vesicles. The assay measured ion transport across the membrane.")],
    "ketazolam": [
        ("GABRA1", "binds the benzodiazepine site of", "2874815", "Camazepam and ketazolam · stereoselective binding",
         "The two ketazolam enantiomers displaced radioligands with similar affinities. Camazepam showed a larger stereochemical difference in the same experiments.")],
    "loprazolam": [
        ("GABRA1", "shows effects sensitive to blockade at", "2050196", "Loprazolam · flumazenil antagonism in mice",
         "Flumazenil blocked the fall in body temperature caused by loprazolam in mice. This supports involvement of the benzodiazepine site but leaves the receptor subtype unresolved.")],
    "lormetazepam": [
        ("GABRA1", "binds the benzodiazepine site of", "1687574", "Lormetazepam · central binding sites",
         "Lormetazepam displaced labeled flumazenil from sites in cerebellar and spinal cord membranes. Affinity was higher at sites classified as ω1 than at ω2 sites.")],
    "medazepam": [
        ("GABRA1", "forms metabolites that bind the benzodiazepine site of", "2857046", "Benzodiazepines and metabolites · affinity and activity",
         "Medazepam had weak affinity for the benzodiazepine site in vitro. Its metabolites showed much stronger binding and activity in vivo, supporting an effect mediated by metabolites.")],
    "mephobarbital": [
        ("GABRA1", "potentiates responses at", "2427687", "Barbiturates · GABA-dependent chloride flux",
         "Mephobarbital increased GABA-stimulated chloride influx in brain membrane vesicles. The investigators compared this modulation with effects on basal chloride movement.")],
    "mexazolam": [
        ("GABRA2", "forms a metabolite that potentiates", "36097257", "Chlornordiazepam and comparator drugs · voltage clamp",
         "Chlornordiazepam, an active metabolite of mexazolam, amplified GABA-evoked peak currents in α2-containing receptors. At α1-containing receptors it slowed current decay without increasing the peak."),
        ("GABRA3", "forms a metabolite that potentiates", "36097257", "Chlornordiazepam and comparator drugs · voltage clamp",
         "Chlornordiazepam also increased the amplitude of GABA-evoked currents in α3-containing receptors in the same patch-clamp study.")],
    "niaprazine": [
        ("HTR2A", "binds", "2853885", "Niaprazine · receptor binding panel",
         "Niaprazine had greater affinity for sites then called 5-HT2 than for 5-HT1A or 5-HT1B sites. A major metabolite showed the opposite pattern. Binding alone cannot establish the direction of signaling.")],
    "nimetazepam": [
        ("GABRA1", "binds the benzodiazepine site of", "2857046", "Benzodiazepines and metabolites · affinity and activity",
         "Nimetazepam itself showed high affinity for the benzodiazepine site in vitro. The same comparison found that several other agents depended more strongly on active metabolites.")],
    "propanidid": [
        ("GABRA1", "enhances agonist binding at", "3006660", "Propanidid · cortical membrane binding",
         "Propanidid enhanced binding of the agonist muscimol in pig cerebral cortex membranes. The response depended on chloride ions in the assay.")],
    "tetrazepam": [
        ("GABRA1", "binds the benzodiazepine site of", "2896795", "Tetrazepam · central binding sites",
         "Tetrazepam competed at central benzodiazepine sites and showed similar affinities in cerebellar and hippocampal preparations.")],
    "trichloroethylene": [
        ("GABRA1", "may potentiate responses at", "25202471", "Trichloroethylene · behavioral discrimination in mice",
         "The behavioral effects of trichloroethylene overlapped with those of several positive GABA-A modulators in mice. The authors proposed a partial role for this pathway. Direct receptor interaction remains unproven by this assay.")],
    "valnoctamide": [
        ("GABRA1", "prolongs responses at", "24995528", "Valnoctamide · hippocampal synaptic currents",
         "Valnoctamide slowed the decay of miniature inhibitory currents in CA1 neurons. Their amplitude and frequency remained stable, and flumazenil did not prevent this effect.")],
}
