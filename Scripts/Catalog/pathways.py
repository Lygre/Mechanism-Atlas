"""Physiology of the targets used in the extended teaching catalog.

These are shared explanations of normal signaling. They describe the receptor or
enzyme independently of the direction and strength of a particular drug action.
The study-level drug edges are assembled separately in build_edition.py.
"""

PHYSIOLOGY = {}


def family(symbols, source, signal, mechanism, tissue, response):
    for gene in symbols.split():
        PHYSIOLOGY[gene] = (source, signal, mechanism, tissue, response)


family("OPRM1 OPRK1 OPRD1", "NBK546642", "Gi/o signaling",
       "When activated, opioid receptors can inhibit adenylyl cyclase, suppress presynaptic calcium entry and increase potassium conductance.",
       "Synaptic transmission", "Lower calcium entry can limit transmitter release. Potassium efflux can decrease neuronal excitability.")
family("OPRL1", "36434658", "N-type calcium current",
       "Nociceptin receptor activation can suppress Cav2.2 calcium currents through G proteins.",
       "Presynaptic signaling", "Changes in calcium entry at nerve terminals can alter transmitter release.")
family("GRIA1", "39841263", "Fast glutamatergic transmission",
       "Glutamate opens AMPA receptor channels during rapid excitatory synaptic signaling.",
       "Synaptic plasticity", "In long-term potentiation, delivery of GluA1-containing receptors to the synapse can increase the response.")
family("P2RX7", "9233643", "Extracellular ATP sensing",
       "In human macrophages, extracellular ATP can stimulate the P2X7 receptor.",
       "Inflammatory signaling", "Receptor stimulation promoted release of interleukin-1β in the macrophage experiment.")
family("GABRA1 GABRA2 GABRA3 GABRA4 GABRA5 GABRB2 GABRB3 GABRG2", "NBK482238",
       "GABA-gated chloride current", "GABA opens a chloride-permeable channel. Benzodiazepine-site modulation can change how often it opens in response to GABA.",
       "Neuronal inhibition", "In many mature neurons, increased chloride conductance makes action potentials less likely.")
family("GABBR1 GABBR2", "9547222", "Presynaptic calcium current",
       "In the studied synapses, activation of GABA-B receptors reduced calcium currents through G protein signaling.",
       "Synaptic transmission", "Less calcium entry reduced excitatory postsynaptic currents in the preparation.")
family("GRIN1 GRIN2A GRIN2B", "NBK519495", "Voltage-dependent channel opening",
       "With glutamate and a co-agonist bound, depolarization relieves magnesium block of the NMDA channel.",
       "Postsynaptic calcium entry", "The open channel conducts ions including calcium, a signal involved in synaptic plasticity.")
family("SLC6A3 SLC6A2", "NBK539896", "Catecholamine uptake",
       "Transporters move released dopamine or norepinephrine back into nerve terminals.",
       "Synaptic clearance", "Reducing uptake can prolong extracellular catecholamine signaling. Transporter-mediated release is a separate process.")
family("SLC6A4", "NBK538182", "Serotonin uptake", "SERT carries extracellular serotonin into the presynaptic terminal.",
       "Synaptic clearance", "Inhibition reduces serotonin clearance. Changes at the synapse and changes in depressive symptoms follow different time courses.")
family("MAOA MAOB", "NBK538182", "Monoamine oxidation", "Monoamine oxidase catabolizes monoamines. Its two isoforms differ in substrate preference.",
       "Monoamine availability", "Enzyme inhibition can increase the amount of transmitter available within a nerve terminal.")
family("ADRA1A ADRA1B ADRA1D", "NBK534230", "Gq signaling", "Alpha-1 activation recruits phospholipase C and can raise cytosolic calcium.",
       "Vascular smooth muscle", "Calcium supports smooth muscle contraction. In resistance vessels, contraction narrows the lumen.")
family("ADRA2A ADRA2B ADRA2C", "NBK534230", "Gi signaling", "Alpha-2 activation can reduce adenylyl cyclase activity and cAMP production.",
       "Sympathetic feedback", "At presynaptic autoreceptors, activation can reduce further norepinephrine release.")
family("ADRB1", "NBK534230", "Gs signaling", "Beta-1 activation stimulates adenylyl cyclase and increases cAMP.",
       "Cardiac activity", "Beta-1 stimulation in the heart can increase pacemaker rate and contractile force.")
family("ADRB2", "NBK534230", "Gs signaling", "Beta-2 activation can stimulate adenylyl cyclase and raise cAMP.",
       "Airway smooth muscle", "Beta-2 stimulation relaxes bronchial smooth muscle, widening the airway.")
family("ADRB3", "NBK534230", "Gs signaling", "Beta-3 receptors can couple to Gs and regulate cAMP.",
       "Bladder relaxation", "Beta-3 stimulation can relax detrusor smooth muscle during bladder filling.")
family("CHRM1 CHRM3 CHRM5", "NBK553130", "Gq signaling", "Muscarinic M1, M3 and M5 receptors recruit phospholipase C through Gq.",
       "Muscarinic responses", "Depending on receptor subtype and location, this pathway can alter smooth muscle tone, glandular secretion or neural activity.")
family("CHRM2 CHRM4", "NBK553130", "Gi signaling", "Activation of M2 or M4 receptors can inhibit adenylyl cyclase.",
       "Cholinergic modulation", "The location matters. For example, M2 activation can slow the firing of cardiac pacemaker cells.")
family("CHRNA1 CHRNB1", "NBK537168", "Motor end plate current", "Acetylcholine opens nicotinic ion channels at the neuromuscular junction.",
       "Muscle activation", "Sufficient end plate depolarization initiates a muscle action potential. Both sustained depolarization and competitive blockade can impair transmission.")
family("CHRNA3 CHRNB4", "12606764", "Ganglionic ion current", "Nicotinic receptors containing β4 subunits mediate currents in autonomic ganglia.",
       "Autonomic transmission", "Changes in β4-dependent transmission affected cardiac and intestinal function in the experimental model.")
family("CHRNA4 CHRNB2 CHRNA7", "NBK538163", "Ligand-gated ion current", "Acetylcholine opens nicotinic receptor channels permeable to cations.",
       "Neuronal excitation", "Cation influx can depolarize a neuron. Receptor composition and exposure time affect the response.")
family("ACHE", "NBK538163", "Acetylcholine hydrolysis", "Acetylcholinesterase terminates cholinergic signaling by hydrolyzing acetylcholine.",
       "Cholinergic transmission", "Enzyme inhibition prolongs acetylcholine exposure at muscarinic and nicotinic synapses.")
family("SLC18A2", "28596586", "Vesicular monoamine storage", "VMAT2 transports monoamines into secretory vesicles.",
       "Transmitter storage", "Disrupting this transporter depleted neuronal monoamine stores in the cited animal model.")
family("HTR1A", "mesh/68044263", "Gi/o signaling", "5-HT1 receptors preferentially couple to Gi/o proteins.",
       "Cyclic AMP regulation", "Activation can decrease intracellular cAMP. The net circuit response depends on the cells expressing the receptor.")
family("HTR2A HTR2C", "11976386", "Phospholipase C", "5-HT2 stimulation can couple to Gq, phospholipase C and inositol trisphosphate production.",
       "Neuronal calcium signaling", "In the cortical preparation, calcium mobilization engaged calcineurin and reduced L-type calcium current.")
family("HCRTR1 HCRTR2", "PMC11750618", "Orexin signaling", "Orexin receptors participate in the hypothalamic drive that sustains wakefulness.",
       "Sleep and arousal", "Blocking orexin signaling reduces wake-promoting input to arousal circuits.")
family("HRH1", "PMC11750618", "Histamine signaling", "Histamine acting through central H1 receptors contributes to wakefulness.",
       "Arousal", "An antagonist reaching central H1 receptors can reduce wakefulness. Brain penetration varies by compound.")
family("HRH3", "32435195", "Histamine feedback", "H3 autoreceptors regulate histaminergic neurons.",
       "Arousal", "Blocking inhibitory feedback promoted wakefulness through histamine-dependent mechanisms in mice.")
family("MTNR1A MTNR1B", "PMC11750618", "Melatonin signaling", "MT1 and MT2 receptors respond to the circadian signal melatonin.",
       "Sleep timing", "Melatonin receptor signaling helps coordinate timing of sleep with the circadian cycle.")
family("ADORA1 ADORA2A", "11283304", "Adenosine signaling", "Extracellular adenosine modulates synaptic transmission via adenosine receptors.",
       "Arousal", "Relief of tonic adenosine-mediated inhibition can contribute to stimulation and wakefulness.")
family("DDC", "NBK545168", "Serotonin synthesis", "Aromatic L-amino acid decarboxylase converts 5-hydroxytryptophan to serotonin.",
       "Transmitter synthesis", "Availability of precursor and enzyme activity both influence serotonin production.")
family("GLRA1", "10049183", "Glycine-gated current", "Glycine binding opens a chloride-permeable receptor channel.",
       "Inhibitory currents", "Several anesthetics enhanced glycine-evoked currents in the recombinant human α1 receptor preparation.")
family("PDE4A PDE4D", "11429444", "Cyclic AMP hydrolysis", "Type 4 phosphodiesterases break down cAMP.",
       "Local cAMP signaling", "Inhibiting phosphodiesterases altered compartmental cAMP concentrations in a cellular assay.")
family("KCNK3 KCNK9", "30284397", "Background potassium current", "TASK channels provide a background potassium conductance in carotid body cells.",
       "Chemoreceptor excitation", "In the experimental preparation, inhibition of TASK current was associated with increased calcium signaling.")
family("DRD1", "24004608", "D1-like receptor signaling", "D1-like receptors can recruit Gs and increase cAMP.",
       "Smooth muscle response", "D1 stimulation facilitated relaxation of airway smooth muscle in the experimental preparation.")

# For a subset of older ingredients no compound-specific mechanism was available
# in the indexed sources. This selection is a teaching comparison, never an
# inferred binding observation. It is labeled independently in the trace and map.
EXAMPLES = {
    "Opioids": "OPRM1", "Dissociatives": "GRIN1", "Antidepressants": "SLC6A4",
    "Autonomic Drugs": "CHRM3", "Stimulants": "SLC6A3", "Sedatives": "GABRA1",
    "Alpha adrenoceptor antagonist": "ADRA1A", "Central anticholinergic": "CHRM1",
    "Nasal or ocular sympathomimetic": "ADRA1A", "Central or peripheral sympatholytic": "ADRA2A",
    "Sympathetic agonist or related cardiovascular agent": "ADRA1A",
    "Bronchodilator or uterine relaxant": "ADRB2", "Neuromuscular blocker": "CHRNA1",
    "Respiratory stimulant": "KCNK3", "Centrally acting appetite suppressant": "SLC6A2",
    "Cholinesterase modulation": "ACHE", "MAO inhibitor": "MAOA", "Ocular cholinergic agent": "ACHE",
    "Choline precursor": "ACHE", "Xanthine comparator": "ADORA1", "Xanthine": "ADORA1",
    "Sedating H1 antihistamine": "HRH1", "Orexin pathway": "HCRTR1",
    "Melatonin pathway": "MTNR1A", "NMDA receptor comparator": "GRIN1"
}

family("SLC29A1", "27995448", "Equilibrative transport",
       "Human ENT1 carries adenosine across cell membranes.",
       "Nucleoside uptake", "Inhibition of ENT1 can reduce uptake of adenosine from the fluid around cells.")
family("KCNMA1", "38584598", "Calcium-sensitive potassium current",
       "BK channels respond to changes in membrane voltage and intracellular calcium.",
       "Membrane excitability", "Potassium current through open BK channels can help repolarize excitable cells.")
family("CACNA2D1", "19339603", "Calcium channel trafficking",
       "The α2δ-1 auxiliary subunit participates in trafficking of voltage-gated calcium channels.",
       "Presynaptic delivery", "In an experimental neuropathic pain model, the amount of α2δ-1 delivered to nerve terminals increased after injury.")
family("SCN9A", "20033988", "Voltage-gated sodium current",
       "NaV1.7 channels can amplify small depolarizations in primary sensory neurons.",
       "Sensory neuron excitability", "Changes to channel activity can alter how often a neuron fires when depolarized.")
