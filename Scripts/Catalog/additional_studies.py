"""Additional historical and investigational compounds.

Reference subtypes are identified in the text. A functional assay or a
metabolite can support a pathway without proving binding by the parent.
"""
STUDIES = {}


def add(key, gene, predicate, cite, title, description, supporting=None):
    STUDIES.setdefault(key, []).append((gene, predicate, cite, title, description, supporting))


add("propiverine", "CHRM3", "binds to", "10374898", "Muscarinic antagonist binding profiles",
    "The study compared propiverine binding across cloned human M1–M5 receptors. M3 is one of the subtypes tested.")
add("timepidium-bromide", "CHRM3", "binds to", "10374898", "Muscarinic antagonist binding profiles",
    "Timepidium was examined at cloned human M1 through M5 receptors. M3 illustrates one measured binding site.")
add("prifinium-bromide", "CHRM4", "binds to", "7616422", "Prifinium · subtype binding",
    "The authors reported the highest affinity for M4 in their comparison of prifinium at five cloned muscarinic subtypes.")
add("phenglutarimide", "CHRM1", "was tested at", "8968538", "Phenglutarimide · stereoselective binding",
    "The investigators compared individual enantiomers at M1–M4. The M1 experiment used NB-OK-1 cells. Affinity depends on stereochemistry.")
add("otilonium-bromide", "CHRM3", "inhibits signaling through", "12429587", "Otilonium · human colonic crypts",
    "Otilonium reduced M3-linked calcium responses in isolated human colonic crypts.")
add("oxitropium-bromide", "CHRM3", "binds the receptor family illustrated by", "2598990", "Oxitropium · radioreceptor assay",
    "Oxitropium competed with labeled N-methylscopolamine for muscarinic binding. M3 is a family example. The assay did not establish subtype preference.")
add("terodiline", "CHRM3", "competes at the receptor family illustrated by", "10347840", "Terodiline · muscarinic binding",
    "Terodiline competed with a muscarinic radioligand in guinea pig tissues. The map uses M3 as a family example.")
add("tiemonium-iodide", "CHRM3", "opposes signaling in the family illustrated by", "18034667", "Tiemonium · clinical report",
    "The clinical report describes antimuscarinic activity. The M3 example does not establish a preferred subtype or the cause of a reported event.")
add("rociverine", "CHRM3", "opposes signaling in the family illustrated by", "582702", "Rociverine · smooth muscle studies",
    "Rociverine showed antimuscarinic activity alongside a direct relaxant action on muscle. M3 illustrates the receptor family.")
add("tropatepine", "CHRM1", "opposes signaling in the family illustrated by", "1356120", "Tropatepine · respiratory sinus arrhythmia",
    "The investigators interpreted the responses as consistent with central muscarinic antagonism. M1 is a family example.")
add("pipenzolate", "CHRNA1", "was studied in a preparation containing", "4155972", "Pipenzolate · frog motor end plate",
    "Pipenzolate bromide accelerated loss of the response to carbachol in frog muscle. The human motor end plate subunit illustrates the system studied.")
add("rimiterol", "ADRB2", "activates", "10940", "Rimiterol · human bronchodilation study",
    "In a human β2 selectivity study, rimiterol reduced bronchoconstriction provoked by histamine.")
add("trimazosin", "ADRA1A", "antagonizes the receptor family illustrated by", "2878751", "Trimazosin · vascular responses in rabbits",
    "A rabbit study characterized trimazosin as an α1 antagonist. The α1A subtype illustrates the family.")
add("tymazoline", "ADRA1A", "acts on the receptor family illustrated by", "https://pubchem.ncbi.nlm.nih.gov/compound/34154#section=Mechanism-of-Action",
    "PubChem · tymazoline pharmacology", "The monograph associates nasal vasoconstriction with α-adrenergic action. The map illustrates α1A without implying selectivity.")
add("tolonidine", "ADRA2A", "was studied in the pathway illustrated by", "3797809", "Tolonidine · behavioral and electrocortical responses",
    "The rat study implicated central α2 signaling in effects on sleep and temperature. The α2A subtype is an example.")
add("racemic-methyldopa", "ADRA2A", "has an active component linked to", "8872294", "Methyldopa · central sympatholytic pharmacology",
    "The active methyldopa pathway involves conversion to α-methylnorepinephrine and central α2 stimulation. Activity of the two enantiomers cannot be equated. The map illustrates α2A.")
add("tuaminoheptane", "SLC6A2", "inhibits uptake via", "2386550", "Tuamine · bovine chromaffin cells",
    "Tuamine competitively inhibited sodium-dependent noradrenaline uptake in cultured bovine chromaffin cells.")
add("tyramine", "SLC6A2", "is a substrate of", "8794928", "Tyramine · norepinephrine transport",
    "The study used para-tyramine as a norepinephrine transporter substrate to examine changes in transport.")
add("almitrine", "KCNMA1", "inhibits currents represented by", "9463492", "Almitrine · carotid body patch clamp",
    "Almitrine reduced opening of a high-conductance calcium-sensitive potassium channel in isolated carotid body cells. Human BK is the corresponding channel example.")
add("fencamfamin", "SLC6A3", "inhibits uptake via", "6136281", "Fencamfamine · uptake and release",
    "The in vitro findings favored inhibition of dopamine uptake over amphetamine-like release.")
add("fenozolone", "SLC6A3", "inhibits uptake via", "29714", "Fenozolone · experimental catecholamine uptake",
    "In rat brain preparations, fenozolone inhibited dopamine uptake in striatum and cortex. The map illustrates the human transport system.")
add("fenozolone", "SLC6A2", "inhibits uptake via", "29714", "Fenozolone · experimental catecholamine uptake",
    "Fenozolone reduced norepinephrine uptake in rat hypothalamic and cortical tissue.")
add("theobromine", "ADORA1", "competes at", "3786337", "Theobromine · adenosine antagonism",
    "The paper discusses inhibition of agonist binding at A1 in vitro and tests adenosine antagonism in mice. Behavioral effects require separate assessment.")
add("propentofylline", "SLC29A1", "inhibits transport represented by", "8373440", "Propentofylline · adenosine transport",
    "Propentofylline inhibited adenosine uptake in three cell transport systems, including sensitive equilibrative transport. ENT1 illustrates this route.")
add("bemegride", "GABRA1", "inhibits", "2160252", "Bemegride · cultured mouse spinal neurons",
    "Bemegride reduced currents elicited by GABA and by pentobarbitone. The α1 subunit illustrates the GABA-A family.")
add("pentetrazol", "GABRA1", "inhibits", "11504794", "Pentylenetetrazole · recombinant receptors",
    "Pentylenetetrazole inhibited GABA-A channel responses in a recombinant receptor experiment.")
add("cathine", "ADRB1", "indirectly recruits signaling illustrated by", "39034439", "Cathine · cardiovascular responses in rats",
    "Disruption of sympathetic nerves attenuated cathine-induced tachycardia. The authors proposed noradrenaline release. Cardiac β1 is a downstream example, without a direct binding assignment.")
for gene in ["SLC6A3", "SLC6A2"]:
    add("pipradrol", gene, "inhibits uptake via", "https://pubchem.ncbi.nlm.nih.gov/compound/10083#section=Mechanism-of-Action",
        "PubChem · pipradrol pharmacology", "The monograph describes pipradrol as an inhibitor of dopamine and norepinephrine reuptake.")

# The two observations in each chain have distinct sources and subjects.
for key, paper, name in [("clobenzorex", "9987865", "Clobenzorex"), ("mefenorex", "8001591", "Mefenorex"),
                         ("etilamfetamine", "9083828", "Ethylamphetamine"), ("fenetylline", "3188572", "Fenetylline")]:
    add(key, "SLC6A3", "yields a metabolite studied at", paper, name + " · metabolism study",
        "The metabolism study identified amphetamine as a metabolite. The pathway shows an action of amphetamine, without attributing it to the parent molecule.",
        ("19279270", "Amphetamine · dopamine transporter trafficking",
         "Amphetamine changed dopamine transporter trafficking in experimental preparations."))
add("adrafinil", "SLC6A3", "yields a metabolite studied at", "https://pubchem.ncbi.nlm.nih.gov/compound/3033226#section=Pharmacodynamics",
    "PubChem · adrafinil pharmacodynamics", "Adrafinil is converted to modafinil. The illustrated transporter study examined modafinil.",
    ("19293415", "Modafinil · human PET study", "The imaging study found dopamine transporter occupancy after modafinil."))

add("carfentanil", "OPRM1", "activates", "37005796", "Carfentanil · μ receptor signaling",
    "Carfentanil activated μ receptors in cell assays that compared G protein signaling with β-arrestin recruitment.")
add("ethanol", "GRIN1", "inhibits currents through", "2467382", "Ethanol · hippocampal neuron recordings",
    "Ethanol inhibited NMDA-evoked current in hippocampal neurons. This is one component of its broad central effects.")
add("baclofen", "GABBR1", "activates", "9744963", "Baclofen · presynaptic calcium current",
    "The GABA-B agonist baclofen reduced presynaptic calcium current and synaptic transmission in a central synapse preparation.")
add("gabapentin", "CACNA2D1", "binds the subunit family illustrated by", "8621444", "Gabapentin · calcium channel subunit binding",
    "Radiolabeled gabapentin bound to the calcium channel α2δ subunit. The map illustrates α2δ-1. This is a gabapentinoid comparator.")
add("pregabalin", "CACNA2D1", "modifies trafficking of", "19339603", "Pregabalin · calcium channel trafficking",
    "The gabapentinoid pregabalin reduced injury-associated trafficking of α2δ-1 to presynaptic terminals in an experimental model.")
add("gaboxadol", "GABRA4", "activates receptors containing", "17005728", "Gaboxadol · tonic inhibition",
    "Mouse experiments implicated receptors containing the α4 subunit in gaboxadol responses and tonic inhibition.")
add("atomoxetine", "SLC6A2", "inhibits", "12431845", "Atomoxetine · norepinephrine transporter selectivity",
    "Atomoxetine is a nonstimulant comparator. The study examined norepinephrine transporter inhibition and changes in extracellular catecholamines in rat prefrontal cortex.")
add("chlorpheniramine", "HRH1", "antagonizes", "1967498", "Chlorpheniramine · stereoisomers",
    "The two enantiomers differ in H1 antagonist potency. The dextrorotatory form is more potent at this receptor.")
add("dexchlorpheniramine", "HRH1", "occupies", "8564232", "Dexchlorpheniramine · PET receptor occupancy",
    "Human PET measurements showed that the dextrorotatory form of chlorpheniramine occupied H1 receptors in frontal cortex.")
add("tiletamine", "GRIN1", "binds a site associated with", "1847186", "Tiletamine · PCP recognition sites",
    "The veterinary anesthetic tiletamine was studied at PCP recognition sites associated with NMDA receptors.")
add("3-ho-pcp", "GRIN1", "binds a site associated with", "7620917", "3-OH-PCP · rat brain mapping",
    "Autoradiography examined labeled 3-OH-PCP binding in rat brain at both NMDA-associated and other sites.")
add("norketamine", "GRIN1", "has an enantiomer that inhibits", "29945718", "Norketamine · enantiomer studies",
    "In an electrophysiology experiment, (S)-norketamine inhibited NMDA-mediated responses. This finding is specific to the studied enantiomer.")
add("ibogaine", "GRIN1", "blocks channels of", "8793904", "Ibogaine · hippocampal neurons",
    "Ibogaine blocked NMDA-evoked currents in cultured rat hippocampal neurons. This comparison covers one of its actions.")
add("xylazine", "ADRA2A", "activates the receptor family illustrated by", "41846959", "Xylazine · adrenergic activity",
    "Xylazine is a veterinary sedative with α2 agonist activity. The map illustrates the α2A subtype.")
add("theodrenaline", "ADRB1", "was studied in a mixture at", "28588484", "Cafedrine and theodrenaline · isolated human atrium",
    "A study of the cafedrine and theodrenaline combination investigated β1 involvement in increased atrial contractility. The mixture does not resolve the action of theodrenaline alone.")
