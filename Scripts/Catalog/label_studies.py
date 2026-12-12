"""Mechanisms reviewed against US prescribing information and source studies.

Records follow studies.py. Product-specific adverse reactions are separate
observations in human-labels.json. An assay's Ki is a binding measurement.
It does not establish the clinical importance of a particular target.
"""

STUDIES = {}


def label(drug, product, set_id, version, sections, *observations):
    """Keep the reviewed SPL version and pharmacology section with each claim."""
    url = "https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=" + set_id
    locator = f"{product} · US prescribing information · SPL v{version} · {sections}"
    STUDIES[drug] = [(gene, action, url, locator, text) for gene, action, text in observations]


label("gepirone", "EXXUA", "0c78edd8-6acb-433c-9d34-2527da8d64e1", 3, "Sections 12.1–12.2",
      ("HTR1A", "activates",
       "Gepirone and 3′-hydroxygepirone are 5-HT1A agonists. Their reported binding Ki values are "
       "38 and 58 nM, respectively. The link to the antidepressant response remains uncertain."))

label("milnacipran", "SAVELLA", "16a4a314-f97e-4e91-95e9-576a3773d284", 41, "Section 12.1",
      ("SLC6A2", "inhibits uptake via",
       "Milnacipran inhibits neuronal uptake of norepinephrine and serotonin. In vitro, inhibition "
       "of norepinephrine uptake was about three times as potent as inhibition of serotonin uptake."),
      ("SLC6A4", "inhibits uptake via",
       "Milnacipran reduced serotonin reuptake in preclinical studies. The contribution of this "
       "action to pain relief in fibromyalgia remains uncertain."))

label("viloxazine", "QELBREE", "aedf408d-0f84-418d-9416-7c39ddb0d29a", 16, "Sections 12.1–12.2",
      ("SLC6A2", "inhibits uptake via",
       "Viloxazine inhibits the norepinephrine transporter. The label reports a Ki of 0.13 μM. "
       "How this action contributes to changes in ADHD symptoms remains uncertain."),
      ("HTR2C", "partially activates",
       "Viloxazine also acts as a partial agonist at 5-HT2C receptors. The label reports a binding "
       "Ki of 0.66 μM. The clinical contribution of this interaction is unresolved."))

# Use receptor assemblies tested in the published in vitro experiments. The
# clinical label describes GABA-A modulation without assigning a subtype.
STUDIES["zuranolone"] = [
    ("GABRA1", "potentiates responses at", "32976892", "Zuranolone · recombinant receptors · Figure 1",
     "Zuranolone enhanced GABA-evoked current in cells expressing human α1β2γ2 receptors, "
     "a synaptic GABA-A receptor configuration. The experiment tested nine configurations."),
    ("GABRA4", "potentiates responses at", "32976892", "Zuranolone · recombinant receptors · Figure 1",
     "Zuranolone also enhanced GABA-evoked current at recombinant α4β3δ receptors. "
     "This assembly models an extrasynaptic GABA-A receptor.")]

label("eluxadoline", "VIBERZI", "7821bd40-4c84-4984-951b-6436ae20421a", 28, "Section 12.1",
      ("OPRM1", "activates",
       "Eluxadoline activates μ and κ receptors and antagonizes δ receptors. The label reports a "
       "human μ-receptor Ki of 1.8 nM and describes gastrointestinal receptor studies in animals."),
      ("OPRD1", "antagonizes",
       "Eluxadoline antagonizes δ-opioid receptors. Its reported binding Ki at the human δ receptor "
       "is 430 nM."),
      ("OPRK1", "activates",
       "The label describes κ agonism. Its κ binding measurement comes from guinea pig cerebellum. "
       "The label gives no affinity measurement for the human κ receptor."))

label("naldemedine", "SYMPROIC", "b1a1256c-a1eb-4abe-ab1e-30e4711afd16", 10, "Sections 12.1–12.2",
      ("OPRM1", "antagonizes peripheral",
       "Naldemedine blocks μ receptors in the gut, counteracting opioid-related slowing of transit. "
       "Its polar side chain and transport by P-glycoprotein help limit brain exposure."),
      ("OPRD1", "binds to",
       "Naldemedine also binds to δ receptors. The label attributes the gastrointestinal transit "
       "effect to peripheral μ antagonism."),
      ("OPRK1", "binds to",
       "The product information describes κ-receptor binding without isolating a contribution "
       "of this interaction to gastrointestinal transit."))

label("naloxegol", "MOVANTIK", "28596788-b73f-4247-85fc-3105f51fff5a", 5, "Sections 12.1–12.2",
      ("OPRM1", "antagonizes peripheral",
       "Naloxegol blocks μ receptors in the gut and opposes opioid-related slowing of transit. "
       "PEGylation reduces passive permeability, and P-glycoprotein contributes to efflux."))

label("oliceridine", "OLINVYK", "ce167984-8b9d-40b7-84ce-d0f33fff1eaa", 11, "Sections 12.1–12.2",
      ("OPRM1", "activates",
       "Oliceridine is a full opioid agonist with relative selectivity for μ receptors. In "
       "nonclinical models, naloxone opposed its effects on responses to painful stimuli."))

# studies.py supplies the OX1 study for daridorexant. Preserve both branches.
label("daridorexant", "QUVIVIQ", "3a2d1503-b816-40c9-9fac-7e03c5a3bcef", 13, "Sections 12.1–12.2",
      ("HCRTR2", "antagonizes",
       "Daridorexant blocks orexin binding at OX2 receptors, with a reported Ki of 0.93 nM. "
       "Antagonism at both orexin receptors may reduce wake-promoting input."))

label("lemborexant", "DAYVIGO", "7074cb65-77b3-45d2-8e8d-da8dc0f70bfd", 39, "Sections 12.1–12.2",
      ("HCRTR1", "antagonizes",
       "Lemborexant competitively blocks both orexin receptor subtypes. The label reports an "
       "IC₅₀ of 6.1 nM at OX1 receptors. Reduced orexin signaling may lessen the drive to stay awake."),
      ("HCRTR2", "antagonizes",
       "At OX2 receptors the reported IC₅₀ is 2.6 nM for lemborexant. Its metabolite M10 also "
       "interacts with this receptor."))

label("remimazolam", "BYFAVO", "4e1838f2-b999-41a7-a761-d94f09aa531f", 9, "Section 12.1",
      ("GABRA1", "binds the benzodiazepine site of",
       "Remimazolam binds to benzodiazepine sites on GABA-A receptors in the brain. The label "
       "reports no clear subtype preference. The α1 subunit illustrates the receptor family."))

label("pitolisant", "WAKIX", "8daa5562-824e-476c-9652-26ceef3d4b0e", 18, "Sections 12.1–12.2",
      ("HRH3", "acts as an inverse agonist at",
       "Pitolisant acts as an antagonist and inverse agonist at H3 receptors, with a reported Ki of "
       "1 nM. The link between this action and its effects in narcolepsy remains uncertain."))

label("aceclidine", "VIZZ", "7aed8024-ad30-44d6-8f3b-63338ad3ce52", 6, "Section 12.1",
      ("CHRM3", "activates the receptor family illustrated by",
       "Aceclidine stimulates muscarinic receptors and contracts the iris sphincter. A smaller "
       "pupil increases depth of focus. M3 illustrates the family without implying subtype selectivity."))

# The label explicitly identifies galantamine as the inhibitor. Do not
# attribute direct enzyme inhibition to the intact prodrug.
label("benzgalantamine", "ZUNVEYL", "af47bf67-1f07-4650-8064-24c38afc4656", 7, "Sections 12.1–12.2",
      ("ACHE", "yields galantamine, which inhibits",
       "Benzgalantamine is a prodrug of galantamine. Galantamine reversibly competes at "
       "acetylcholinesterase, slowing acetylcholine breakdown. The label gives no direct "
       "pharmacodynamic measurements for the prodrug."))

label("levosalbutamol", "XOPENEX HFA", "70a35706-d7a8-4a48-98c6-1cab1c42fe8d", 3, "Section 12.1",
      ("ADRB2", "activates",
       "Levosalbutamol, called levalbuterol in the US label, activates β2 receptors. Increased "
       "cAMP signaling in airway smooth muscle favors relaxation and wider airways."))

label("lofexidine", "LUCEMYRA", "0a848cc2-4dda-40d9-8b01-d789fe8981ed", 2, "Sections 12.1–12.2",
      ("ADRA2A", "activates",
       "Lofexidine activates central α2 receptors, reducing norepinephrine release and sympathetic "
       "tone. In vitro, the reported EC₅₀ for α2A activation was 4.9 nM."),
      ("ADRA2C", "activates",
       "Lofexidine also activated α2C receptors in vitro, with a reported EC₅₀ of 0.9 nM. The "
       "assay cannot isolate this subtype’s contribution to the clinical response."))

label("revefenacin", "YUPELRI", "6dfebf04-7c90-436a-9b16-750d3c1ee0a6", 15, "Section 12.1",
      ("CHRM3", "antagonizes",
       "Revefenacin blocks M3 receptors on airway smooth muscle, favoring bronchodilation. "
       "Binding affinity is similar across the five muscarinic receptor subtypes."))

# Section 12.1 of the label describes peripheral acetylcholine receptors.
# The FDA pharmacology review additionally identifies the M3 subtype.
STUDIES["sofpironium-bromide"] = [
    ("CHRM3", "antagonizes",
     "https://www.accessdata.fda.gov/drugsatfda_docs/nda/2024/217347Orig1s000MultidisciplineR.pdf#page=36",
     "SOFDRA · FDA multidisciplinary review · Section 5.3 · primary pharmacology",
     "Sofpironium competes with acetylcholine at muscarinic receptors on sweat glands. The FDA "
     "review describes preferential binding to M3 receptors in vitro and reduced stimulation of sweating.")]
