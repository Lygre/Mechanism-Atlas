"""Build the source-attributed extension to the six existing collections.

Run combine.py first. The DrugCentral input is the drug.target.interaction.tsv.gz
release linked at https://drugcentral.org/download (2027 data directory).
The selected DrugCentral data and the SIDER label extract are adapted under
CC BY-SA 4.0. The input index is kept outside the app. No network at runtime.
"""
import collections
import csv
import gzip
import hashlib
import re

from combine import CONTENT, WORK, original, read, save
from pathways import PHYSIOLOGY
from experimental_studies import PATHWAY_EXAMPLES, PREPARATIONS, SCREENS
from studies import STUDIES
from additional_studies import STUDIES as ADDITIONAL
from label_studies import STUDIES as LABEL_STUDIES
from sedative_studies import STUDIES as SEDATIVES
from autonomic_studies import STUDIES as AUTONOMIC
from supplement import STUDIES as SUPPLEMENT

COMPOUND_STUDIES = (STUDIES, LABEL_STUDIES, ADDITIONAL, SUPPLEMENT, SEDATIVES, AUTONOMIC)

# Share biological identities across editions. Keep receptor families and assayed subtypes distinct.
ENDPOINT = dict(OPRM1="op-mor", OPRK1="op-kor", GRIN1="dis-nmda", SLC6A3="st-dat",
                SLC6A2="st-net", SLC6A4="ad-sert", HRH1="ad-h1", HTR1A="ad-1a", HTR2A="ad-2a",
                ADRA1A="aut-alpha1", ADRB1="aut-beta1", ADRB2="aut-beta2", ADRB3="aut-beta3",
                MAOB="ad-maob", HCRTR1="sed-ox1", HCRTR2="sed-ox2", MTNR1A="sed-mt1",
                MTNR1B="sed-mt2", GABBR1="sed-gabab", ADORA1="st-a1", ACHE="aut-ache")
NAMES = {
    "CYP2D6": "Cytochrome P450 2D6", "CYP1A2": "Cytochrome P450 1A2",
    "HSP90AA1": "Heat shock protein 90α",
    "CACNA2D1": "Calcium channel subunit α2δ-1", "SLC29A1": "Equilibrative nucleoside transporter 1",
    "SCN9A": "NaV1.7 · sodium channel family example",
    "KCNMA1": "BK calcium-activated potassium channel", "OPRL1": "Nociceptin receptor",
    "P2RX7": "P2X7 receptor", "GRIA1": "AMPA receptor · GluA1 subunit example",
    "GABRA1": "GABA-A receptor · α1 subunit example", "GABRB2": "GABA-A receptor · β2",
    "GABRA4": "GABA-A receptor · α4", "GABRG2": "GABA-A receptor · γ2",
    "GABRA3": "GABA-A receptor · α3", "GABRA2": "GABA-A receptor · α2",
    "GABRA5": "GABA-A receptor · α5", "GABRB3": "GABA-A receptor · β3",
    "OPRD1": "δ-opioid receptor", "GRIN2B": "GluN2B-containing NMDA receptor",
    "GRIN2A": "GluN2A-containing NMDA receptor", "ADRA1B": "α1B adrenoceptor",
    "ADRA1D": "α1D adrenoceptor", "ADRA2A": "α2A adrenoceptor",
    "ADRA2B": "α2B adrenoceptor", "ADRA2C": "α2C adrenoceptor",
    "GLRA1": "Glycine receptor · α1", "PDE4A": "Phosphodiesterase 4A",
    "PDE4D": "Phosphodiesterase 4D", "CHRNA1": "Muscle nicotinic receptor · α1",
    "CHRNA3": "Neuronal nicotinic receptor · α3", "CHRNA4": "Nicotinic receptor · α4",
    "CHRNA7": "Nicotinic receptor · α7", "CHRNB4": "Nicotinic receptor · β4",
    "CHRNB2": "Nicotinic receptor · β2", "ADORA2A": "Adenosine A2A receptor",
    "HRH3": "Histamine H3 receptor", "KCNK3": "TASK-1 potassium channel",
    "KCNK9": "TASK-3 potassium channel", "MAOA": "Monoamine oxidase A",
    "HTR2C": "Serotonin 5-HT2C receptor", "DDC": "Aromatic L-amino acid decarboxylase",
    "SLC18A2": "Vesicular monoamine transporter 2", "DRD1": "Dopamine D1 receptor",
    **{"CHRM" + str(i): f"Muscarinic M{i} receptor" for i in range(1, 6)}
}
ACTIONS = {
    "RECEPTOR BINDING": "binds to", "TRANSPORTER BINDING": "binds to",
    "ANTAGONISM": "antagonizes", "PARTIAL AGONISM": "partially activates",
    "PARTIAL AGONISM VIA PSILOCIN": "acts via psilocin at",
    "AGONIST": "activates", "INHIBITOR": "inhibits", "ANTAGONIST": "antagonizes",
    "PARTIAL AGONIST": "partially activates", "BLOCKER": "blocks",
    "POSITIVE ALLOSTERIC MODULATOR": "positively modulates", "POSITIVE MODULATOR": "potentiates",
    "NEGATIVE ALLOSTERIC MODULATOR": "negatively modulates", "ALLOSTERIC MODULATOR": "modulates",
    "ALLOSTERIC ANTAGONIST": "opposes activation of", "SUBSTRATE": "is a substrate of",
    "INVERSE AGONIST": "acts as an inverse agonist at", "ACTIVATOR": "promotes activity of",
    "RELEASING AGENT": "promotes release through", "OPENER": "promotes opening of",
    "MODULATOR": "modulates", "AGONISM": "activates", "UPTAKE INHIBITION": "inhibits uptake via",
    "RADIOLIGAND DISPLACEMENT": "displaces a tracer at", "POSITIVE ALLOSTERIC MODULATION": "potentiates"
}
PRODRUGS = {
    "clorazepate": "nordazepam", "prazepam": "active benzodiazepine metabolites",
    "dipivefrine": "epinephrine", "methyldopa": "α-methylnorepinephrine",
    "methyldopate": "α-methylnorepinephrine", "midodrine": "desglymidodrine",
    "droxidopa": "norepinephrine", "tilidine": "nortilidine", "fospropofol": "propofol",
    "bitolterol": "colterol", "fesoterodine": "5-hydroxymethyltolterodine",
    "bambuterol": "terbutaline", "etilefrine-pivalate": "etilefrine",
    "triclofos": "trichloroethanol", "lofepramine": "desipramine"
}
# Select target families relevant to the collection. A secondary interaction
# cannot establish a drug's primary mechanism. Several profiles intentionally
# include more than one target, for example dual monoamine reuptake inhibitors.
INTEREST = {
    "Opioids": ("OPRM", "OPRK", "OPRD"), "Dissociatives": ("GRIN",),
    "Stimulants": ("SLC6A3", "SLC6A2", "SLC6A4", "HRH3", "KCNK", "ADORA", "ADRB"),
    "Sedatives": ("GABR", "GABBR", "GLRA", "HRH1", "HCRTR", "MTNR", "HTR1A", "CHRM"),
    "Antidepressants": ("SLC6A4", "SLC6A2", "SLC6A3", "MAO", "HTR", "MTNR", "GABR", "OPRM", "HRH1"),
    "Autonomic Drugs": ("ADRA", "ADRB", "CHRM", "CHRNA", "CHRNB", "ACHE", "SLC6A2", "SLC18A2", "MAOA", "MAOB", "DRD1", "PDE4")
}


def reference(identifier):
    if identifier.startswith("NBK"):
        return "https://www.ncbi.nlm.nih.gov/books/" + identifier + "/"
    if identifier.startswith("PMC"):
        return "https://pmc.ncbi.nlm.nih.gov/articles/" + identifier + "/"
    if identifier.startswith("mesh/"):
        return "https://www.ncbi.nlm.nih.gov/" + identifier
    if identifier.startswith("https://"):
        return identifier
    return f"https://pubmed.ncbi.nlm.nih.gov/{identifier}/"


def source(title, url):
    key = "ext-" + hashlib.sha256(url.encode()).hexdigest()[:16]
    pack["sources"].setdefault(key, dict(title=title, url=url))
    return key


def evidence(ref, locator, system, measure, result, direct=False):
    return dict(source=ref, locator=locator, system=system, measure=measure, result=result,
                stance="Supports", directness="Direct" if direct else "Indirect")


def edge(uid, origin, end, predicate, stage, branch, scope, rationale, observations):
    return dict(id=uid, **{"from": origin}, to=end, predicate=predicate, stage=stage, branch=branch, scope=scope,
                rationale=rationale, strength="Limited", evidence=observations)


def make_node(uid, title, kind, detail):
    pack["nodes"].setdefault(uid, dict(name=title, kind=kind, definition=detail))


def target(gene, name=None):
    if gene in ENDPOINT:
        return ENDPOINT[gene]
    node = "ext-target-" + gene.lower()
    title = NAMES.get(gene, name)
    if not title:
        raise ValueError("Missing target identity for " + gene)
    detail = "Human tissue measurements are indexed by " + gene + "."
    if gene.startswith(("GABR", "GRI", "CHR", "GLR")) and not gene.startswith("CHRM"):
        detail += " Detection of a subunit alone cannot establish the presence of an assembled receptor."
    make_node(node, title, "Molecular target", detail)
    anatomy["targets"][node] = dict(genes=[gene], note=detail)
    return node


def shared_path(gene, node):
    """Link measured target to its own physiology, never to a fabricated response."""
    if gene not in PHYSIOLOGY:
        raise ValueError("Missing reference physiology for " + gene)
    citation, signal, mechanism, tissue, response = PHYSIOLOGY[gene]
    ref = source(f"{signal} · {citation}", reference(citation))
    links = []
    start = node
    for stage, title, finding in [("Signaling", signal, mechanism), ("Tissue response", tissue, response)]:
        uid = "ext-" + gene.lower() + "-" + stage.split()[0].lower()
        endpoint = uid + "-node"
        make_node(endpoint, title, stage, finding)
        if uid not in shared:
            observation = evidence(ref, citation + " · " + signal, "Target physiology", title, finding)
            shared[uid] = edge(uid, start, endpoint, "participates in", stage, "Target physiology",
                               "Reference physiology · " + finding,
                               "This connection describes the biological system. The response to a given drug depends on the type of interaction and exposure.", [observation])
        links.append(uid)
        start = endpoint
    return links


def dc_targets(drug):
    names = [drug["name"], *drug["aliases"]]
    names += [re.sub(" (bromide|chloride|iodide)$", "", name) for name in names]
    rows = next((dc[name.lower()] for name in names if name.lower() in dc), [])
    order = tuple(prefix for c in drug["collections"] for prefix in INTEREST[c])
    hits = {}
    for row in rows:
        # Exclude unquantified associations and isolated secondary screens unless
        # the source assigns a mechanism. MOA direction is kept separate from binding.
        if row["MOA"] != "1" and not (row["ACT_TYPE"] and row["ACT_VALUE"]):
            continue
        genes = row["GENE"].split("|")
        eligible = [g for g in genes if g in PHYSIOLOGY and g.startswith(order)]
        if not eligible:
            continue
        gene = min(eligible, key=lambda g: (next(i for i, p in enumerate(order) if g.startswith(p)), g))
        # Collapse channel subunits but preserve separate transporter identities.
        kind = next((p for p in ("GABR", "GABBR", "GRIN") if gene.startswith(p)), gene)
        rank = (row["MOA"] != "1", next(i for i, p in enumerate(order) if gene.startswith(p)), gene)
        if kind not in hits or rank < hits[kind][0]:
            hits[kind] = (rank, gene, row)
    ranked = sorted(hits.values(), key=lambda item: item[0])
    if not ranked:
        return []
    primary = [item for item in ranked if item[2]["MOA"] == "1"]
    return [(gene, row) for _, gene, row in (primary or ranked)[:3]]


def drugcentral_claim(drug, gene, row):
    url = "https://drugcentral.org/drugcard/" + row["STRUCT_ID"]
    ref = source("DrugCentral · " + row["DRUG_NAME"] + " · drug–target interactions", url)
    locator = "DrugCentral · structure " + row["STRUCT_ID"] + " · " + row["GENE"]
    activity = row["MOA"] == "1"
    action = ACTIONS.get(row["ACTION_TYPE"], "interacts with") if activity else "has an assay record for"
    system = "Human target annotation · " + row["TARGET_NAME"]
    if activity:
        result = f"DrugCentral lists {row['DRUG_NAME']} under {row['ACTION_TYPE'].lower()} activity at {row['TARGET_NAME']}."
        measure = "Curated mechanism assignment from " + (row["MOA_SOURCE"] or "DrugCentral")
    else:
        result = f"The database records a {row['ACT_TYPE']} measurement for {row['DRUG_NAME']} at {row['TARGET_NAME']}. Functional direction and clinical relevance remain unresolved here."
        measure = "Indexed activity record · " + row["ACT_SOURCE"]
    if drug["id"] in PRODRUGS:
        action = "is linked through metabolism to"
        result += " The active pathway involves " + PRODRUGS[drug["id"]] + ". The database associates the administered ingredient with this pathway."
    observations = [evidence(ref, locator, system, measure, result)]
    cited = row["MOA_SOURCE_URL"]
    if activity and cited.startswith("https://") and "|" not in cited and " " not in cited:
        link = source(row["MOA_SOURCE"] + " · " + row["DRUG_NAME"], cited)
        observations.append(evidence(link, locator + " · source link", system, measure, result))
    return gene, action, observations, result


def study_claim(study):
    ref = source(study["sourceTitle"], study["sourceURL"])
    observation = evidence(ref, study["locator"], study["system"], study["measure"], study["result"], study.get("direct", True))
    # These pharmacology panels measure a preparation. Human receptor origin
    # alone cannot turn the experiment into an observation in people.
    if study["system"].startswith(("CHO ", "HEK", "Recombinant ", "In vitro ")):
        observation["experiment"] = "assay"
    elif study["system"] == "Rat brain membrane preparation":
        observation["experiment"] = "animal"
    return study["gene"], ACTIONS.get(study["action"].upper(), study["action"]), [observation], study["summary"]


def add_preparations(drug, record):
    key = drug["id"]
    if key not in PREPARATIONS:
        return
    pmid, title, model, method, predicate, endpoint, finding = PREPARATIONS[key]
    ref = source(title, reference(pmid))
    observation = evidence(ref, "Abstract · results and interpretation", model, method, finding, True)
    observation["experiment"] = "animal"
    uid = "ext-" + key + "-experiment"
    make_node(uid + "-node", endpoint, "Tissue response", model)
    record["claims"].append(edge(uid, key, uid + "-node", predicate, "Tissue response",
                                     "Experimental pharmacology", model + " · " + finding,
                                     "An organ or tissue response can be measured before a molecular target has been identified.",
                                     [observation]))
    record["summary"] = model + " · " + finding


def add_target_experiments(key):
    if key in SCREENS:
        cid, gene, results = SCREENS[key]
        observations = []
        for aid, outcome, finding in results:
            ref = source(f"PubChem BioAssay · {gene} · AID {aid}", f"https://pubchem.ncbi.nlm.nih.gov/bioassay/{aid}")
            obs = evidence(ref, f"AID {aid} · CID {cid} · {outcome}", f"{gene} activity screen",
                           "Activity classification", finding, True)
            obs["experiment"] = "assay"
            if outcome != "Active":
                obs["stance"] = "Challenges"
            observations.append(obs)
        summary = ("The " + gene + (" screens gave mixed results." if len(results) > 1 else " screen gave an active result.")
                   + " This does not establish a clinical interaction or explain the intended drug effect.")
        return [(gene, "was screened against", observations, summary)]
    if key == "piperidolate":
        ref = source("BindingDB · Piperidolate (BDBM82378) · PDSP",
                         "https://bindingdb.org/rwd/bind/chemsearch/marvin/MolStructure.jsp?monomerid=82378")
        measurements = []
        for sub, concentration in [(1, "64.6"), (2, "141"), (3, "155")]:
            title = f"Rat muscarinic M{sub} receptor"
            finding = (f"BindingDB reports a Kᵢ of {concentration} nM for piperidolate at rat M{sub} receptors. "
                       "Binding alone does not identify the tissue response or establish a clinical effect.")
            obs = evidence(ref, f"Affinity data · rat M{sub} · PDSP", title, "Radioligand competition", finding)
            obs["experiment"] = "animal"
            measurements.append((f"CHRM{sub}", "binds in a rat assay to", [obs], finding))
        return measurements
    if key == "etamivan":
        ref = source("RCSB Protein Data Bank · 2XDL", "https://www.rcsb.org/structure/2XDL")
        finding = ("The crystal structure places etamivan in a human Hsp90α domain. The associated binding record "
                   "reports weak affinity (Kᴅ 790 µM). This result leaves its role in respiratory stimulation unresolved.")
        obs = evidence(ref, "Small molecules · 2DL and binding affinity", "Human Hsp90α domain",
                           "X-ray crystallography and reported binding affinity", finding)
        obs["experiment"] = "assay"
        return [("HSP90AA1", "binds weakly to", [obs], finding)]
    return []


def add_conversion(key, record, review):
    if key != "pinazepam":
        return
    # The receptor observation belongs to nordazepam. The parent trace
    # reaches that substance only through the separate plasma study.
    ref = source("Pinazepam pharmacokinetics in healthy volunteers", reference("6147314"))
    detail = ("After oral pinazepam, investigators detected nordazepam (N-desmethyldiazepam) in plasma. "
              "The receptor assay linked on the target map tested nordazepam separately.")
    obs = evidence(ref, "Abstract · metabolite analysis", "Six healthy men", "Gas chromatography of plasma",
                       detail, True)
    uid = "ext-pinazepam-conversion"
    record["claims"].append(edge(uid, key, "nordazepam", "is converted to", "Target",
                                     "Metabolism", detail,
                                     "The parent and its metabolite can differ in affinity and exposure.", [obs]))
    review["metaboliteTarget"] = dict(conversion=uid, action="ext-nordazepam-target-0")
    record.pop("targetGap")
    record["summary"] = detail


def compile_entry(drug, existing):
    key, name = drug["id"], drug["name"]
    codes = drug["atc"]
    sources = [source(f"WHO ATC/DDD Index · {code}", "https://atcddd.fhi.no/atc_ddd_index/?code=" + code)
               for code in codes]
    if drug.get("dcID"):
        sources.append(source("DrugCentral · " + name, "https://drugcentral.org/drugcard/" + str(drug["dcID"])))
    studies = drug.get("studies", [])
    if "reading" in drug:
        sources.append(source(name + " · " + drug["collections"][-1] + " reference", reference(drug["reading"])))
    for study in studies:
        sources.append(source(study["sourceTitle"], study["sourceURL"]))
    pack["listings"][key] = dict(subclass=drug["subclass"], atc=codes, aliases=drug["aliases"],
                                 collections=drug["collections"], sources=list(dict.fromkeys(sources)))
    if key in existing:
        return
    claims = []
    for gene, action, cite, title, description, *extra in (
            row for catalog in COMPOUND_STUDIES for row in catalog.get(key, [])):
        ref = source(title, reference(cite))
        obs = evidence(ref, title + " · pharmacology", "Published study or monograph", action, description)
        observations = [obs]
        if extra and extra[0]:
            second, title, finding = extra[0]
            supporting = source(title, reference(second))
            observations.append(evidence(supporting, title, "Active metabolite study", action, finding))
        claims.append((gene, action, observations, description))
    claims.extend(study_claim(s) for s in studies)
    claims.extend(add_target_experiments(key))
    if not claims and key != "methocarbamol":
        claims = [drugcentral_claim(drug, gene, row) for gene, row in dc_targets(drug)]
    # Retain both citations when independent references support the same
    # action. Do not display two identical pathway steps for one endpoint.
    distinct = {}
    for gene, action, observations, summary in claims:
        key_action = (gene, action)
        if key_action in distinct:
            distinct[key_action][2].extend(observations)
        else:
            distinct[key_action] = (gene, action, observations, summary)
    claims = list(distinct.values())
    # A reviewed listing establishes identity and classification. Do not invent
    # a molecular target, a tissue location or downstream steps to fill a gap.
    gap = f"The catalog identifies {name} as an ingredient. Its molecular target remains unresolved in this edition."
    if key == "methocarbamol":
        gap = "The product label describes possible central depression. The mechanism in humans remains unresolved."
    if key == "zolazepam":
        gap = "The veterinary label describes zolazepam together with tiletamine. The individual target remains unresolved in this edition."
    record = dict(id=key, name=name, role=drug["subclass"], aliases=[], collections=drug["collections"],
                  summary=claims[0][-1] if claims else gap, claims=[], sharedClaims=[])
    review = dict(targetClaims=[], effectClaims={})
    if not claims:
        record["targetGap"] = gap
    for i, (gene, action, observations, summary) in enumerate(claims):
        uid = "ext-" + key + "-target-" + str(i)
        node = target(gene, next((s["target"] for s in studies if s["gene"] == gene), None))
        branch = "Neural" if gene.startswith("SLC6") else "Receptor pharmacology"
        explanation = ("The observation applies to the named target and preparation. "
                       "It does not establish an effect in every tissue expressing the gene.")
        record["claims"].append(edge(uid, key, node, action, "Target", branch, summary, explanation, observations))
        if (key, node) in PATHWAY_EXAMPLES:
            record["claims"][-1]["pathwayExample"] = True
        review["targetClaims"].append(uid)
        if key in SCREENS:
            if any(e["stance"] == "Challenges" for e in observations):
                record["claims"][-1]["strength"] = "Uncertain"
            continue
        if gene == "HSP90AA1":
            # Fragment binding alone supplies no drug-specific downstream pathway.
            continue
        for shared_id in shared_path(gene, node):
            if shared_id not in record["sharedClaims"]:
                record["sharedClaims"].append(shared_id)
    add_conversion(key, record, review)
    add_preparations(drug, record)
    # A term in prescribing information belongs to the drug, not the
    # receptor. Keep its statement separate from the physiology branch.
    if key in labels:
        label = labels[key]
        finding = label["findings"][0]
        title = finding["title"]
        uid = "ext-observation-" + hashlib.sha256(title.casefold().encode()).hexdigest()[:14]
        make_node(uid, title, "Clinical observation", "Finding recorded in product information.")
        ref = source(label["source"]["title"], label["source"]["url"])
        scope = "This historical label mentions " + title + "." if key in indexed else "The product label reports " + title + "."
        obs = evidence(ref, finding.get("locator", label["locator"]), "Product information", title, finding["detail"])
        record["claims"].append(edge("ext-" + key + "-label", key, uid, "has a label report of",
                                     "Clinical observation", "Product information", scope,
                                     "The report alone cannot establish causation or frequency. See the body map for all indexed findings.", [obs]))
    anatomy["drugs"][key] = review
    pack["drugs"].append(record)


def build():
    existing = original()
    anatomy["drugs"] = {key: row for key, row in anatomy["drugs"].items() if key in existing}
    anatomy["targets"] = {key: row for key, row in anatomy["targets"].items() if not key.startswith("ext-")}
    for item in read(WORK / "overlap.json") + read(WORK / "roster.json"):
        compile_entry(item, existing)
    pack["shared"] = list(shared.values())
    save(CONTENT / "expanded.json", pack)
    save(CONTENT / "anatomy.json", anatomy)
    edition = read(CONTENT / "edition.json")
    edition.update(version="2.0", date="2026-12-12")
    if "expanded.json" not in edition["packs"]:
        edition["packs"].append("expanded.json")
    for group in edition["collections"]:
        ids = {key for key, row in existing.items() if group["name"] in row["collections"]}
        ids.update(key for key, row in pack["listings"].items() if group["name"] in row["collections"])
        group["required"] = sorted(ids)
        print(group["name"], len(ids))
    save(CONTENT / "edition.json", edition)
    gaps = [r["id"] for r in pack["drugs"] if "targetGap" in r]
    print("Unresolved targets", len(gaps), " ".join(gaps))


if __name__ == "__main__":
    anatomy = read(CONTENT / "anatomy.json")
    pack = dict(sources={}, nodes={}, listings={}, drugs=[])
    shared = {}
    dc = collections.defaultdict(list)
    with gzip.open(WORK / "data/drugcentral.gz", "rt") as stream:
        for row in csv.DictReader(stream, delimiter="\t"):
            if row["GENE"] and row["ORGANISM"] == "Homo sapiens":
                dc[row["DRUG_NAME"]].append(row)
    indexed = read(CONTENT / "sider-labels.json")
    labels = {**indexed, **read(CONTENT / "human-labels.json"), **read(CONTENT / "international-labels.json")}
    build()
