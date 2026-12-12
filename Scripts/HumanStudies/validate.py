"""Check the hand-edited findings without using a network connection.

By default this only needs the repository. Add --sources to require the
review cache too, including the exact SPL version or a non-retracted
PubMed abstract. These checks establish that the citation resolves in the
cache. They cannot establish that the findings are clinically accurate.
"""
import argparse
import re
from collections import Counter
from xml.etree import ElementTree

from collect import ABSTRACTS, CONTENT, OUTPUT, RESEARCH, endpoint, load, subjects

REGIONS = {
    "brain", "eye", "ear", "heart", "vessels", "lung", "gut", "liver",
    "kidney", "bladder", "muscle", "skin", "endocrine", "blood",
    "reproductive", "peripheralNerves", "systemic",
}
OUTCOMES = {"therapeutic", "adverse", "physiological", "uncertain"}
KEYS = {"region", "outcome", "kind", "title", "detail", "source", "locator"}
PMID = re.compile(r"https://pubmed\.ncbi\.nlm\.nih\.gov/([1-9][0-9]*)/")
SPL = re.compile(r"https://dailymed\.nlm\.nih\.gov/dailymed/drugInfo\.cfm\?setid=([a-fA-F0-9-]{36})")


def check(condition, reason):
    if not condition:
        raise ValueError(reason)


def check_abstract(drug, pmid):
    path = ABSTRACTS / (pmid + ".xml")
    if path.exists():
        record = ElementTree.parse(path)
        check(record.findtext("./MedlineCitation/PMID") == pmid, "Wrong cached PMID")
        check(record.findall(".//AbstractText"), "No abstract")
        check(all(item.text != "Retracted Publication" for item in record.findall(".//PublicationType")),
              "Retracted article")
        return
    # Some articles were originally located via Europe PMC.
    for mode in ("human", "pk", "mechanism", "human-studies"):
        search = RESEARCH / mode / (drug + ".json")
        if search.exists():
            for item in load(search)["result"]["records"]:
                if item.get("pmid") == pmid and item.get("abstractText"):
                    check("retracted publication" not in str(item.get("pubTypeList")).casefold(),
                          "Retracted article")
                    return
    raise ValueError(f"No cached abstract for PMID {pmid}")


def check_source(drug, row, use_cache):
    source = row["source"]
    check(set(source) == {"title", "url"}, "Missing or unexpected source field")
    label, url = source["title"], source["url"]
    check(label.strip(), "No source label")
    if row["kind"] in ("clinicalStudy", "caseReport"):
        match = PMID.fullmatch(url)
        check(match and match[1] in label, "Missing or inconsistent PMID")
        if use_cache:
            check_abstract(drug, match[1])
    else:
        check(row["kind"] == "labelPharmacology", "Unknown study type")
        match = SPL.fullmatch(url)
        check(match and "SPL v" in label, "Missing DailyMed listing or version")
        if use_cache:
            records = load(RESEARCH / "fda" / (drug + ".json"))["result"]
            check(any(x["set_id"] == match[1] and label.endswith("SPL v" + str(x["version"]))
                      for x in records), "No matching FDA label version")


def check_screen():
    """Verify search coverage separately from the strength of the findings."""
    roster = dict(subjects())
    citations = set()
    with_hits = 0
    for drug, names in roster.items():
        search = load(OUTPUT / (drug + ".json"))
        check(search["url"] == endpoint(names), f"Stale title search for {drug}")
        response = search["result"]
        check(len(response["ids"]) == min(response["total"], 8), f"Incomplete search for {drug}")
        with_hits += int(response["total"] > 0)
        citations.update(response["ids"])
    missing = [i for i in citations if not (ABSTRACTS / (i + ".xml")).exists()]
    check(not missing, f"Missing citation records for {missing[:8]}")
    print(f"{len(roster)} searches, {with_hits} with hits, {len(citations)} distinct candidate citations")


def validate(use_cache=False):
    records = load(CONTENT / "human-studies.json")
    check(records and not set(records) - dict(subjects()).keys(), "Unknown or missing drug IDs")
    counts = Counter()
    for drug, entries in records.items():
        seen = set()
        try:
            check(isinstance(entries, list) and entries, "No findings")
            for row in entries:
                check(set(row) == KEYS, "Missing or unexpected field")
                check(row["region"] in REGIONS, "Unknown body region")
                check(row["outcome"] in OUTCOMES, "Unknown outcome")
                for field in ("title", "detail", "locator"):
                    value = row[field]
                    check(value and value == value.strip() and "<" not in value, f"Bad {field}")
                check(row["title"] not in seen, "Duplicate title")
                seen.add(row["title"])
                check_source(drug, row, use_cache)
                counts[row["kind"]] += 1
        except ValueError as error:
            raise ValueError(f"{drug} — {error}") from error
    print(f"{len(records)} drugs, {sum(counts.values())} findings", dict(counts))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sources", action="store_true", help="Require the local source cache")
    parser.add_argument("--screen", action="store_true", help="Check the full title search cache")
    options = parser.parse_args()
    validate(options.sources)
    if options.screen:
        check_screen()
