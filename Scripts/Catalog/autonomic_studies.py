"""Historical and international autonomic agents with traceable evidence.

A physiologic example may be more specific than a historical study. In that
case the relationship and summary both limit the claim to the receptor family.
Research on uptake or storage similarly does not prove direct binding.
"""
STUDIES = {}


def add(drug, gene, action, citation, label, observation):
    STUDIES.setdefault(drug, []).append((gene, action, citation, label, observation))


def ncit(drug, code, name, gene, relationship, summary):
    """Use an explicit pharmacologic parent concept in NCIt 26.11e."""
    url = "https://ncithesaurus.nci.nih.gov/ncitbrowser/ConceptReport.jsp?dictionary=NCI_Thesaurus&ns=ncit&code=" + code
    add(drug, gene, relationship, url, f"{name} · NCI Thesaurus {code} · parent concepts", summary)


def profile(drug, cid, section, gene, action, text):
    add(drug, gene, action, "https://pubchem.ncbi.nlm.nih.gov/compound/" + str(cid),
        f"PubChem CID {cid} · {section}", text)


def family(drug, gene, action, citation, label, text):
    add(drug, gene, action + " the family illustrated by", citation, label, text)


def antimuscarinic(drug, name, code):
    ncit(drug, code, name, "CHRM3", "antagonizes the family illustrated by",
         f"NCI classifies {name.lower()} as a muscarinic antagonist. M3 illustrates how blocking "
         "a muscarinic receptor can oppose acetylcholine signaling. Subtype preference is unresolved here.")


def alpha(drug, name, code):
    ncit(drug, code, name, "ADRA1A", "activates the family illustrated by",
         f"NCI classifies {name.lower()} as an α-adrenergic agonist. The map uses α1A as an example. "
         "This classification supplies no subtype-specific measurement.")


def beta(drug, name, code):
    ncit(drug, code, name, "ADRB2", "activates the family illustrated by",
         f"NCI classifies {name.lower()} as a β-adrenergic agonist. The β2 receptor illustrates "
         "this family. The classification alone does not establish selectivity for that subtype.")


# The original WHO identifier is the systematic name of emetonium iodide.
# NCIt supports the direction of action without distinguishing muscarinic
# from nicotinic sites. State the mapping as an example throughout.
ncit("2-benzhydryloxyethyl-diethyl-methylammonium-iodide", "C221978", "Emetonium iodide",
     "CHRM3", "opposes cholinergic signaling illustrated by",
     "NCI classifies emetonium iodide as an anticholinergic agent. M3 illustrates cholinergic "
     "signaling. The entry gives no evidence identifying a particular receptor or subtype.")

family("adrenalone", "ADRA1A", "activates", "https://www.kegg.jp/entry/D02774",
       "Adrenalone · D02774 · drug class",
       "Adrenalone is an α1-receptor agonist associated with vasoconstriction. The map uses α1A "
       "as a member of the α1 family. The classification gives no measure of subtype preference.")

add("amezinium-metilsulfate", "SLC6A2", "inhibits uptake via", "7197971",
    "Amezinium · biochemical studies · neuronal uptake",
    "Amezinium reduced norepinephrine uptake in rodent tissues. Experiments in isolated nerve "
    "terminals also showed uptake of amezinium itself.")
add("amezinium-metilsulfate", "MAOA", "inhibits", "7197971",
    "Amezinium · biochemical studies · monoamine oxidation",
    "Amezinium reversibly inhibited MAO-A in rat heart homogenate. This assay concerns metabolism "
    "of monoamines and is distinct from the neuronal uptake experiments.")

family("azapetine", "ADRA1A", "antagonizes", "6146710", "Azapetine · rat cerebral cortex",
       "Azapetine blocked norepinephrine-stimulated inositol metabolism in rat brain slices. "
       "The study identified an α1 response. The α1A subtype serves as an example.")
beta("bamethan", "Bamethan", "C76116")
antimuscarinic("benzilone", "Benzilonium", "C87444")
family("bevonium", "CHRM3", "antagonizes", "https://www.kegg.jp/entry/D01532",
       "Bevonium methylsulfate · D01532 · target",
       "The monograph identifies muscarinic antagonism for bevonium methylsulfate. M3 illustrates "
       "the family without implying that the drug preferentially binds this subtype.")

add("bietaserpine", "SLC18A2", "affects monoamine stores illustrated by",
    "https://www.jstage.jst.go.jp/article/jphs1951/23/4/23_4_523/_pdf/-char/en#page=9",
    "Bietaserpine · monoamines and gastric secretion in rats · p. 531",
    "After bietaserpine exposure, norepinephrine content fell more in rat stomach than in brain. "
    "VMAT2 illustrates monoamine storage. This tissue experiment cannot establish direct binding.")

add("bornaprine", "CHRM1", "antagonizes", "7945741", "Bornaprine · muscarinic pharmacology and sleep",
    "The study identifies bornaprine as an antagonist at both M1 and M2 receptors. In a small "
    "volunteer study, participants spent a lower proportion of sleep in REM after exposure.")
add("bornaprine", "CHRM2", "antagonizes", "7945741", "Bornaprine · muscarinic pharmacology and sleep",
    "The investigators describe M2 antagonism alongside M1 antagonism. The sleep study cannot "
    "isolate the contribution of either subtype.")
profile("butylscopolamine", 160883, "Mechanism of action · DrugBank", "CHRM3", "antagonizes",
        "Hyoscine butylbromide blocks muscarinic M3 receptors in gastrointestinal smooth muscle, "
        "opposing acetylcholine-induced contraction.")

family("cafedrine", "ADRB2", "elicited responses involving", "37758747",
       "Cafedrine alone · calcium imaging in human tracheal epithelium",
       "In isolated tracheal cells, cafedrine alone raised intracellular calcium. β blockade "
       "prevented the response at the high experimental concentrations. β2 illustrates the family.")
family("camylofin", "CHRM3", "antagonizes", "https://www.ijrcog.org/index.php/ijrcog/article/view/5814",
       "Mayadeo · Camylofin dihydrochloride · mechanism of action",
       "The review describes a muscarinic component of camylofin’s effects alongside direct smooth "
       "muscle relaxation. M3 is an example of a muscarinic receptor involved in smooth muscle tone.")
add("carbuterol", "ADRB2", "activates", "6129117", "Carbuterol · β2 agonism and smooth muscle",
    "The authors identify carbuterol as a β2 agonist in a study of lower esophageal sphincter "
    "pressure. This study evaluated a smooth muscle response outside the airways.")
add("centhaquine", "ADRA2B", "activates", "36726848", "Centhaquine · adrenergic receptors in shock",
    "The review describes centhaquine activity at venous α2B receptors in models of reduced "
    "circulating volume. It also discusses a separate central α2A pathway.")
add("centhaquine", "ADRA2A", "activates", "36726848", "Centhaquine · adrenergic receptors in shock",
    "The authors describe activation of central α2A receptors alongside the peripheral α2B "
    "response. The proposed contributions depend on the experimental setting.")
add("choline-alfoscerate", "ACHE", "supplies a precursor in the pathway involving", "38875437",
    "Choline alfoscerate · cholinergic precursor",
    "Choline alfoscerate supplies choline for acetylcholine synthesis. Acetylcholinesterase marks "
    "the breakdown step in this pathway. A precursor role does not establish enzyme inhibition.")
family("cimetropium-bromide", "CHRM3", "antagonizes", "4026901",
       "Cimetropium · intestinal smooth muscle and radioligand displacement",
       "Cimetropium displaced a muscarinic tracer from gastrointestinal membranes and competitively "
       "opposed bethanechol in guinea pig tissue. M3 illustrates the receptor family.")
family("cyclopentamine", "ADRB2", "showed blockade of", "4390216",
       "Cyclopentamine · in vitro β-adrenergic blockade",
       "An in vitro study describes β blockade by cyclopentamine. β2 illustrates this family. "
       "This finding alone cannot identify the mechanism of the nasal response.")

add("debrisoquine", "SLC6A2", "is transported by", "8740147",
    "Debrisoquine · uptake and monoamine metabolism in perfused rat lungs",
    "Debrisoquine was a substrate for the norepinephrine uptake system in rat lung. In this "
    "preparation the transporter was present in pulmonary endothelial cells.")
family("desfesoterodine", "CHRM3", "antagonizes", "12076307",
       "5-Hydroxymethyl tolterodine · muscarinic receptor studies",
       "Desfesoterodine, the 5-hydroxymethyl metabolite of tolterodine, antagonized muscarinic "
       "receptors in vitro. M3 illustrates the receptor family.")
family("difemerine", "CHRM3", "is indexed under",
       "https://www.kegg.jp/kegg-bin/get_htext?htext=br08310&query=D07079",
       "Difemerine · D07079 · muscarinic acetylcholine receptors",
       "The target index links difemerine to muscarinic acetylcholine receptors. M3 illustrates the "
       "family. This annotation gives no subtype-specific affinity or functional measurement.")
antimuscarinic("dihexyverine", "Dihexyverine", "C97978")
alpha("dimetofrine", "Dimetofrine", "C65408")
add("dopexamine", "ADRB2", "activates", "2862944", "Dopexamine · peripheral receptor assays",
    "Dopexamine activates β2 receptors as well as peripheral dopamine receptors. The study "
    "compared these responses in experimental preparations.")
family("dopexamine", "DRD1", "activates", "2862944", "Dopexamine · vascular dopamine response",
       "Dopexamine stimulated a vascular D1-like response in dogs and reduced renal vascular "
       "resistance. D1 illustrates the receptor family.")
family("emepronium", "CHRM3", "binds to", "3247311", "Emepronium · rat brain receptor binding panel",
       "Emepronium displaced a muscarinic tracer in rat brain membranes with an IC₅₀ of 236 nM. "
       "M3 represents the family. The assay did not resolve a subtype.")

ncit("fazadinium-bromide", "C80530", "Fazadinium bromide", "CHRNA1",
     "antagonizes the receptor family illustrated by",
     "NCI classifies fazadinium as a nicotinic antagonist. The α1 subunit illustrates the muscle "
     "receptor complex involved in neuromuscular transmission.")
alpha("fenoxazoline", "Fenoxazoline", "C74265")
antimuscarinic("fenpiverinium", "Fenpiverinium", "C87638")
family("fentonium", "CHRM3", "antagonizes", "https://www.kegg.jp/entry/D07951",
       "Fentonium bromide · D07951 · target",
       "The fentonium bromide monograph identifies muscarinic antagonism. The map shows M3 as an "
       "example of this family, without implying subtype selectivity.")
alpha("gepefrine", "Gepefrine", "C72920")

add("guanazodine", "SLC18A2", "affects monoamine stores illustrated by", "1035187",
    "Guanazodine · peripheral monoamine content in rats",
    "Rat hearts contained less norepinephrine after guanazodine exposure. The investigators "
    "implicated adrenergic neuron blockade. VMAT2 illustrates storage, and direct binding remains unproven.")
add("guanoclor", "SLC18A2", "affects monoamine stores illustrated by", "14150915",
    "Guanoclor · British Medical Journal · 1964 · pp. 238–239",
    "A historical review describes amine depletion and reduced conversion of dopamine to "
    "norepinephrine in animals. VMAT2 illustrates storage without implying direct transporter inhibition.")
family("guanoxabenz", "ADRA2A", "acts via guanabenz at", "9802321",
       "Guanoxabenz · conversion to guanabenz in rat spleen preparations",
       "In rat spleen cytosol, guanoxabenz underwent reduction to guanabenz. This conversion "
       "contributed to high-affinity α2 binding. The map uses α2A as an example.")
family("guanoxan", "ADRA1A", "triggered an indirect response involving", "155460",
       "Guanoxan · effects on rat smooth muscle",
       "At higher concentrations guanoxan induced contractions sensitive to α blockade. The "
       "authors attributed them to released norepinephrine. The α1A receptor is a family example.")
profile("hexoprenaline", 3609, "MeSH pharmacological classification", "ADRB2", "activates",
        "MeSH classifies hexoprenaline as a β2 agonist. Its pharmacological classification also "
        "includes bronchodilator and uterine relaxant activity.")
antimuscarinic("homatropine-methylbromide", "Homatropine methylbromide", "C61784")
family("hydroxyamfetamine", "ADRA1A", "indirectly recruits", "11176985",
       "Hydroxyamphetamine · ocular norepinephrine release in rabbits",
       "Hydroxyamphetamine mobilized ocular norepinephrine in rabbits. α1 blockade prevented the "
       "rise in intraocular pressure. The map uses α1A to illustrate this indirect response.")
add("ibopamine", "DRD1", "yields epinine, which activates", "7743693",
    "Ibopamine · active metabolite and dopaminergic activity",
    "Ibopamine is a prodrug of epinine. The review describes stronger D1-like than D2-like agonist "
    "activity for epinine. D1 illustrates the receptor family.")
family("indanazoline", "ADRA1A", "activates", "7192114", "Indanazoline · animal vasoconstriction studies",
       "Indanazoline caused vasoconstriction in animal experiments. The authors described direct "
       "α-receptor stimulation. The map uses α1A as an example without assigning subtype selectivity.")
family("isometheptene", "ADRA1A", "elicited a response involving", "15094323",
       "Isometheptene · vascular responses in rats",
       "In rats, prazosin reduced the blood pressure response to isometheptene. The authors "
       "proposed predominantly indirect activation with a smaller direct α1 component. α1A is an example.")
family("isometheptene", "ADRB1", "indirectly recruits", "15094323",
       "Isometheptene · heart rate responses in rats",
       "β blockade eliminated the rise in heart rate in a rat preparation. The authors proposed "
       "indirect sympathomimetic activity. β1 illustrates the receptor family.")
beta("isoxsuprine", "Isoxsuprine", "C61795")
add("itopride", "ACHE", "inhibits", "7869618", "Itopride · cholinesterase assays",
    "Itopride inhibited purified acetylcholinesterase. Inhibition of cholinesterase activity in "
    "guinea pig gastrointestinal tissue was weaker than in the purified enzyme assay.")
add("levmetamfetamine", "SLC6A2", "promotes release in the pathway involving", "PMC6895396",
    "Methamphetamine isomers · introduction · norepinephrine release",
    "The authors describe norepinephrine release by the levo isomer in rat nerve terminal "
    "preparations. The transporter illustrates the norepinephrine pathway. Isomer-specific effects differ.")
add("mazaticol", "CHRM1", "displaces a tracer at", "2236897",
    "Mazaticol · muscarinic binding in rat brain",
    "Mazaticol inhibited binding of a muscarinic tracer in rat brain. It ranked first in potency "
    "among the seven agents in the pirenzepine displacement experiment.")
family("mebeverine", "SCN9A", "blocks", "2444442", "Mebeverine · recordings in unmyelinated nerve fibers",
       "Mebeverine blocked voltage-gated sodium channels in mammalian unmyelinated nerve fibers. "
       "Nav1.7 illustrates the family. The experiment did not identify a subtype or establish the intestinal mechanism.")
add("methoserpidine", "SLC18A2", "affects monoamine stores illustrated by", "14496718",
    "Methoserpidine · noradrenaline content of brain and peripheral tissue",
    "Methoserpidine reduced norepinephrine content in rabbit sympathetic ganglia while brain content "
    "was unchanged. VMAT2 illustrates storage. Direct binding remains unproven.")
add("methoxyphenamine", "ADRB2", "binds to", "29373124", "Methoxyphenamine · receptor chromatography",
    "A receptor chromatography study measured dissociation of methoxyphenamine from β2 receptors. "
    "The measurement concerns binding kinetics and leaves functional efficacy unresolved.")
family("methylatropine", "CHRM3", "antagonizes", "3343890",
       "Methylatropine · central and peripheral muscarinic responses",
       "The study compared methylatropine and atropine using central and peripheral muscarinic "
       "responses. M3 represents the receptor family without implying a selective action.")
alpha("metizoline", "Metizoline", "C99577")
family("moxisylyte", "ADRA1A", "antagonizes", "9711459", "Moxisylyte · clinical pharmacology review",
       "The review describes competitive antagonism of norepinephrine, preferentially at postsynaptic "
       "α1 receptors. The map uses α1A as one example.")
add("nicergoline", "ADRA1A", "antagonizes", "10027088", "Nicergoline · rat vascular responses",
    "Nicergoline blocked vascular responses mediated by α1A receptors in rats. The experimental "
    "selectivity applies to the preparations and stimuli studied.")
family("norfenefrine", "ADRA1A", "activates", "6351455",
       "Norfenefrine · circulatory responses at rest and during exertion",
       "The authors interpreted the circulatory responses to norfenefrine as predominantly "
       "α-adrenergic stimulation. α1A illustrates the family. This study did not resolve a subtype.")
