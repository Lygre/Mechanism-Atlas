"""Additional studies and cross-class readings outside the initial ATC sweep.

Comparators are deliberately labeled, e.g. atomoxetine remains a nonstimulant
even though it is useful alongside stimulants in a transporter comparison.
"""

ROWS = []


def include(key, collection, category, code=None, aliases=(), paper=None):
    row = dict(id=key, name=key.capitalize() if key != "3-ho-pcp" else "3-HO-PCP",
               collections=[collection], subclass=category, atc=[code] if code else [], aliases=list(aliases))
    if paper:
        row["reading"] = paper
    ROWS.append(row)


include("carfentanil", "Opioids", "Opioid agonist", aliases=["Carfentanyl"], paper="37005796")
include("ethanol", "Sedatives", "Central depressant", "V03AB16", ["Ethyl alcohol"])
include("baclofen", "Sedatives", "Centrally acting muscle relaxant comparator", "M03BX01")
include("methocarbamol", "Sedatives", "Centrally acting muscle relaxant comparator", "M03BA03", paper="https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=05b287d3-5004-4d8b-9ebe-a96caa2b8d89")
include("gabapentin", "Sedatives", "Gabapentinoid comparator", "N02BF01")
include("pregabalin", "Sedatives", "Gabapentinoid comparator", "N02BF02")
include("gaboxadol", "Sedatives", "Investigational hypnotic", aliases=["THIP"], paper="17005728")
include("atomoxetine", "Stimulants", "Nonstimulant ADHD comparator", "N06BA09", ["Strattera"])
include("chlorpheniramine", "Sedatives", "Sedating H1 antihistamine", "R06AB04", ["Chlorphenamine"])
include("dexchlorpheniramine", "Sedatives", "Sedating H1 antihistamine", "R06AB02", ["Dexchlorphenamine"])
include("tiletamine", "Dissociatives", "Veterinary dissociative anesthetic", paper="1847186")
include("zolazepam", "Sedatives", "Veterinary benzodiazepine", paper="https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=8339b394-4339-422a-b1c9-23bc6b41ba69")
include("3-ho-pcp", "Dissociatives", "NMDA receptor research ligands", aliases=["3-Hydroxyphencyclidine", "3-OH-PCP"], paper="7620917")
include("norketamine", "Dissociatives", "Ketamine metabolite", paper="29945718")
include("ibogaine", "Dissociatives", "NMDA receptor comparator", paper="8793904")
include("ketamine", "Antidepressants", "Depression research", paper="42812942")
include("dextromethorphan", "Antidepressants", "Combination with bupropion in depression studies", paper="43085430")
include("doxepin", "Sedatives", "Sleep maintenance studies", paper="27998379")
include("trazodone", "Sedatives", "Insomnia research comparator", paper="27998379")
include("xylazine", "Sedatives", "Veterinary sedative", paper="37606142")
