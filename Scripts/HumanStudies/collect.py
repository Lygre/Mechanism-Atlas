"""Find candidate clinical studies for editorial review.

Run with --ncats to retrieve citations discovered in the NCATS FRDB v1.5
public data from December 2024 (https://drugs.ncats.io/downloads-public).
Run without options for a separate title search across the complete roster.
Use --cited to fetch abstracts for the published findings, including papers
identified by supplementary searches. Cache abstracts and metadata under
.build-artifacts/v2/research. Never distribute them with the app. The edition
contains only separately selected, attributed findings in human-studies.json.

A title hit for a molecule can mean an unconfirmed exposure, a comparison
arm or an ex vivo experiment. None is promoted to a human effect by code.
"""
import argparse
import csv
import datetime as dt
import json
import re
import subprocess
import sys
import time
from pathlib import Path
from urllib.parse import urlencode
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[2]
CONTENT = ROOT / "Content"
RESEARCH = ROOT / ".build-artifacts" / "v2" / "research"
OUTPUT = RESEARCH / "clinical-pubmed"
NCATS = RESEARCH / "kinetics" / "frdb"
ABSTRACTS = RESEARCH / "ncats-abstracts"


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def subjects():
    packs = [load(CONTENT / f) for f in load(CONTENT / "edition.json")["packs"]]
    listings = {key: item for pack in packs for key, item in pack.get("listings", {}).items()}
    for pack in packs:
        for drug in pack["drugs"]:
            aliases = [drug["name"], *drug["aliases"], *listings.get(drug["id"], {}).get("aliases", [])]
            names = [name.casefold().replace('"', "") for i, name in enumerate(aliases) if i == 0 or len(name) >= 4]
            yield drug["id"], list(dict.fromkeys(names))[:8]


def endpoint(names):
    title = " OR ".join(f'"{name}"[Title]' for name in names)
    # PubMed expects the binary NOT operator on its own. Check the parsed
    # expression because ignoring NOT reverses the retraction filter.
    query = f"({title}) AND Humans[MeSH Terms] AND hasabstract[filter] NOT retracted publication[pt]"
    params = {"db": "pubmed", "term": query, "retmode": "json", "retmax": 8, "sort": "relevance"}
    return "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esearch.fcgi?" + urlencode(params)


def search(names):
    url = endpoint(names)
    response = subprocess.run(
        ["/usr/bin/curl", "--compressed", "--silent", "--show-error", "--fail",
         "--connect-timeout", "10", "--max-time", "25", "--retry", "2", url],
        check=True, capture_output=True)
    result = json.loads(response.stdout)["esearchresult"]
    # For unknown titles, PubMed returns the original untranslated query.
    translation = result.get("querytranslation", "")
    if int(result["count"]) > 0 and not result.get("idlist"):
        raise ValueError("PubMed returned a hit count without citation IDs")
    if ' NOT "retracted publication"' not in translation and not (
        result["count"] == "0" and translation.endswith(" NOT retracted publication[pt]")
    ):
        raise ValueError("Unexpected PubMed query translation")
    return dict(date=dt.datetime.now(dt.timezone.utc).date().isoformat(), url=url,
                result=dict(total=int(result["count"]), ids=result["idlist"]))


def rows(name):
    with (NCATS / f"frdb-{name}.tsv").open(encoding="utf-8-sig") as file:
        yield from csv.DictReader(file, delimiter="\t")


def studies():
    names = {alias for _, group in subjects() for alias in group}
    drugs = {i["compound_id"] for i in rows("drugs") if i["compound_name"].casefold() in names}
    ids = set()
    for source in ["toxicity", "pk"]:
        for row in rows(source):
            if row["compound_id"] not in drugs:
                continue
            key = row[source + "_source_uri"].strip()
            match = re.search(r"(?:pubmed.ncbi.nlm.nih.gov|ncbi.nlm.nih.gov/pubmed)/(\d+)", key)
            if match:
                ids.add(match[1])
    return sorted(ids)


def fetch_abstracts(pmids):
    """Cache the original citation for each PMID. A citation alone is never a finding."""
    ABSTRACTS.mkdir(parents=True, exist_ok=True)
    ids = [key for key in pmids if not (ABSTRACTS / (key + ".xml")).exists()]
    for start in range(0, len(ids), 70):
        batch = ids[start:start + 70]
        url = "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi?db=pubmed&retmode=xml&id=" + ",".join(batch)
        request = subprocess.run(
            ["/usr/bin/curl", "--compressed", "--silent", "--show-error", "--fail",
             "--connect-timeout", "12", "--max-time", "80", "--retry", "2", url],
            check=True, capture_output=True)
        records = ElementTree.fromstring(request.stdout)
        for article in records.findall(".//PubmedArticle"):
            key = article.findtext("./MedlineCitation/PMID")
            if key not in batch:
                raise ValueError("Unexpected PMID")
            temp = ABSTRACTS / (key + ".part")
            temp.write_bytes(ElementTree.tostring(article, encoding="utf-8"))
            temp.replace(ABSTRACTS / (key + ".xml"))
        print(f"Received {len(records)} of {len(batch)} articles", flush=True)
        time.sleep(0.6)


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    retrieval = parser.add_mutually_exclusive_group()
    retrieval.add_argument("--ncats", action="store_true", help="Retrieve citations for FRDB records only")
    retrieval.add_argument("--cited", action="store_true", help="Retrieve the edition's cited PubMed records")
    parser.add_argument("--drug", action="append", help="Limit to specific catalog IDs")
    parser.add_argument("--limit", type=int)
    args = parser.parse_args()
    if args.cited:
        records = load(CONTENT / "human-studies.json")
        ids = {row["source"]["url"].split("/")[-2]
               for rows in records.values() for row in rows if row["kind"] != "labelPharmacology"}
        if not all(i.isdecimal() for i in ids):
            raise ValueError("Invalid PubMed URL. Run validate.py to identify the record.")
        fetch_abstracts(sorted(ids))
        return 0
    if args.ncats:
        fetch_abstracts(studies())
        return 0
    entries = dict(subjects())
    attempted = failures = consecutive = 0
    OUTPUT.mkdir(parents=True, exist_ok=True)
    pending = set()
    for key in args.drug or sorted(entries, reverse=True):
        file = OUTPUT / (key + ".json")
        if file.exists():
            record = load(file)
            if record["url"] == endpoint(entries[key]):
                pending.update(i for i in record["result"]["ids"] if not (ABSTRACTS / (i + ".xml")).exists())
                continue
        start = time.monotonic()
        try:
            paper = search(entries[key])
            temp = file.with_suffix(".part")
            temp.write_text(json.dumps(paper, ensure_ascii=False))
            temp.replace(file)
            consecutive = 0
            pending.update(paper["result"]["ids"])
            if len(pending) >= 65:
                time.sleep(0.55)
                fetch_abstracts(sorted(pending))
                pending.clear()
        except (subprocess.CalledProcessError, KeyError, ValueError, ElementTree.ParseError) as error:
            failures += 1
            consecutive += 1
            print(key, error, flush=True)
            if consecutive >= 4:
                raise
            time.sleep(15)
        attempted += 1
        if attempted % 50 == 0:
            print(attempted, "queries,", failures, "errors", flush=True)
        if args.limit and attempted >= args.limit:
            break
        time.sleep(max(0, 0.65 - (time.monotonic() - start)))
    fetch_abstracts(sorted(pending))
    print(attempted, "queries,", failures, "errors")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(run())
