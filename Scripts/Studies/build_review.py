"""Reconcile each screen with the chemical identity and the released evidence.

Run collect.py, ../HumanStudies/collect.py and, if necessary, medline.py
before this script. Results of searches are candidates only. No passage or
finding is copied into the evidence graph by the screening process.
"""
import argparse
from collections import Counter
import json
from pathlib import Path
import re
import sys
import unicodedata
from xml.etree import ElementTree as ET

from collect import CACHE, CONTENT, IDENTITIES, QUESTIONS, load, roster, terms, url_for
from medline import query
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from HumanStudies.collect import endpoint, subjects

OUTPUT = CONTENT / "research.json"


def normalized(text):
    text = unicodedata.normalize("NFKC", text).casefold()
    return " " + re.sub(r"[\W_]+", " ", text).strip() + " "


def screen_names(aliases, title, body):
    # Boundaries avoid e.g. assigning a methylated derivative to its parent.
    # Even an exact name can be a control arm. Never promote a hit to a claim.
    names = [normalized(name) for name in aliases if len(name) >= 3]
    title, body = normalized(title), normalized(body)
    if any(name in title for name in names):
        return "title"
    if any(name in body for name in names):
        return "abstract"
    return "unresolved"


def screen(key, mode, names, cid, clinical_names):
    path = CACHE / mode / (key + ".json")
    row = load(path)
    result = row["result"]
    if mode == "clinical-pubmed":
        permitted = [endpoint(clinical_names)]
    else:
        permitted = [url_for(mode, names, cid)]
        if mode in QUESTIONS:
            permitted.append(query(names, mode))
    if row["url"] not in permitted:
        raise ValueError(f"{key} has a stale or mismatched {mode} query")
    candidates = []
    if mode == "fda":
        total = len(result)
        for item in result:
            ingredients = " ".join(item["substance_name"])
            match = screen_names(terms(names), ingredients, "")
            if match == "title" and len(item["substance_name"]) != 1:
                match = "mixture"
            if match == "title":
                match = "ingredient"
            candidates.append(dict(id=item["set_id"], match=match))
    elif mode == "pubchem":
        if str(cid) != str(result["cid"]):
            raise ValueError("PubChem CID mismatch for " + key)
        total = len(result["sections"])
    else:
        total = result["total"]
        if mode == "clinical-pubmed":
            records = []
            for pmid in result["ids"]:
                xml = ET.parse(CACHE / "ncats-abstracts" / (pmid + ".xml"))
                if xml.findtext("./MedlineCitation/PMID") != pmid:
                    raise ValueError("Incorrect clinical paper for " + key)
                records.append(dict(pmid=pmid, title=" ".join(
                    "".join(t.itertext()) for t in xml.findall(".//ArticleTitle"))))
        else:
            records = result["records"]
        if total > 0 and not records:
            pending = f"{key} in {mode}"
            raise ValueError("No article identifiers returned for a non-empty search: " + pending)
        for item in records:
            if not item.get("pmid", "").isdigit():
                raise ValueError("Missing article identifier for " + key)
            status = screen_names(terms(names), item.get("title", ""), item.get("abstractText", ""))
            if "retracted publication" in str(item.get("pubTypeList", "")).lower():
                status = "retracted"
            candidates.append(dict(id=item["pmid"], match=status))
    return dict(kind="clinical" if mode == "clinical-pubmed" else mode,
                date=row["date"], url=row["url"], total=total, candidates=candidates)


def build():
    titles = roster()
    clinical_names = dict(subjects())
    identities = load(IDENTITIES)
    anatomy = load(CONTENT / "anatomy.json")["drugs"]
    kinetic = load(CONTENT / "kinetics.json")
    studies = load(CONTENT / "human-studies.json")
    if set(titles) != set(identities) or set(titles) != set(anatomy) or set(titles) != set(clinical_names):
        raise ValueError("Unreconciled drug roster")
    output = {}
    pending = Counter()
    matches = Counter()
    for key, names in sorted(titles.items()):
        cid = identities[key].get("cid")
        searches = []
        for mode in [*QUESTIONS, "clinical-pubmed", "fda", "pubchem"]:
            if mode == "pubchem" and not cid:
                continue
            if not (CACHE / mode / (key + ".json")).is_file():
                pending[mode] += 1
                continue
            result = screen(key, mode, names, cid, clinical_names[key])
            searches.append(result)
            matches.update(item["match"] for item in result["candidates"])
        targets = list(anatomy[key]["targetClaims"])
        if conversion := anatomy[key].get("metaboliteTarget"):
            targets.append(conversion["conversion"])
        output[key] = dict(name=names[0], key=identities[key]["key"], cid=cid,
                           targetClaims=sorted(set(targets)), searches=searches,
                           humanSources=sorted(set(x["source"]["url"] for x in studies.get(key, []))),
                           profiles=sorted(x["id"] for x in kinetic if x["drugID"] == key))
    print(len(output), "substances", sum(len(x["searches"]) for x in output.values()), "queries")
    print("Sampled candidate matches", dict(matches))
    if pending:
        raise SystemExit("Incomplete searches, no output written. Remaining " + str(dict(pending)))
    return json.dumps(output, ensure_ascii=False, separators=(",", ":"), sort_keys=True) + "\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    value = build()
    if args.check:
        if OUTPUT.read_text() != value:
            raise SystemExit("The bundled research ledger differs from its sources")
    else:
        OUTPUT.write_text(value)
