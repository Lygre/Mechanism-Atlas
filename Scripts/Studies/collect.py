"""Gather candidate records into an unbundled review cache.

Run from the repository root with Python 3.11+ and curl. A cache hit means
that a search completed, not that its results are about the right substance.
Only separately reviewed findings enter the edition. Network errors are never
recorded as empty searches. Rerun to retry missed requests.
"""
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path
import argparse
import json
import subprocess
import time
from urllib.parse import urlencode

CACHE = Path(".build-artifacts/v2/research")
CONTENT = Path("Content")
IDENTITIES = Path("Scripts/Molecules/identities.json")
QUESTIONS = {
    "mechanism": '(receptor* OR transporter* OR enzyme* OR agonis* OR antagoni* OR inhibition OR mechanism* OR pharmacolog*)',
    "human": '(patient* OR human* OR volunteer* OR clinical OR trial OR intoxication OR case) AND (effect* OR response* OR adverse OR toxicity OR pharmacodynamic* OR safety OR efficacy)',
    "pk": '(pharmacokinetic* OR metabolism OR clearance OR "half-life" OR bioavailability OR "plasma concentration*")',
}


def load(path):
    return json.loads(path.read_text())


def roster():
    packs = [load(CONTENT / name) for name in load(CONTENT / "edition.json")["packs"]]
    listings = {k: v for p in packs for k, v in p.get("listings", {}).items()}
    return {d["id"]: list(dict.fromkeys([d["name"], *d["aliases"],
                                         *listings.get(d["id"], {}).get("aliases", [])]))
            for p in packs for d in p["drugs"]}


def terms(names):
    # Very short alternative names and acronyms can flood a search with
    # unrelated results. Keep short names when they are the primary ID.
    return [name.replace('"', '') for i, name in enumerate(names)
            if i == 0 or len(name) >= 4][:8]


def search_term(names, mode):
    names_query = " OR ".join(f'TITLE_ABS:"{v}"' for v in terms(names))
    return f'SRC:MED AND ({names_query}) AND ({QUESTIONS[mode]})'


def papers(data):
    keys = ("pmid", "doi", "pmcid", "pubYear", "title", "abstractText", "pubTypeList")
    return {"total": data["hitCount"],
            "records": [{k: row[k] for k in keys if k in row}
                        for row in data["resultList"]["result"]]}


def labels(data):
    keep = ("set_id", "effective_time", "version", "clinical_pharmacology", "pharmacodynamics",
            "pharmacokinetics", "mechanism_of_action", "adverse_reactions", "clinical_studies",
            "indications_and_usage", "description", "pharmacokinetics_table")
    return [{**{k: row[k] for k in keep if k in row},
             **{k: row["openfda"].get(k, []) for k in
                ("generic_name", "brand_name", "substance_name", "route", "unii", "product_type")}}
            for row in data["results"] if "openfda" in row]


def profile(data):
    record = data["Record"]
    refs = {r["ReferenceNumber"]: r for r in record.get("Reference", [])}
    rows = []
    headings = {"Pharmacodynamics", "Absorption, Distribution and Excretion", "Metabolism/Metabolites",
                "Biological Half-Life", "Protein Binding", "Mechanism of Action", "Drug Indication",
                "MeSH Pharmacological Classification", "Therapeutic Uses"}

    def visit(section):
        title = section.get("TOCHeading")
        if title in headings:
            for info in section.get("Information", []):
                source = refs.get(info.get("ReferenceNumber"), {})
                for part in info.get("Value", {}).get("StringWithMarkup", []):
                    rows.append([title, source.get("SourceName"), source.get("URL"),
                                 info.get("Reference"), part.get("String")])
        for child in section.get("Section", []):
            visit(child)
    visit(record)
    return {"cid": record["RecordNumber"], "name": record.get("RecordTitle"), "sections": rows}


def url_for(mode, names, cid):
    if mode == "pubchem":
        return f"https://pubchem.ncbi.nlm.nih.gov/rest/pug_view/data/compound/{cid}/JSON"
    if mode == "fda":
        # The label API rejects non-ASCII query strings. Transliterate chemical
        # notation and use the Latin-script aliases from the same identity.
        matchable = [v.translate(str.maketrans({"α": "alpha", "β": "beta", "″": "", "’": ""}))
                     for v in terms(names)]
        query = " OR ".join(f'openfda.substance_name:"{v}"' for v in matchable if v.isascii())
        if not query:
            raise ValueError("No ASCII identity in the label index")
        return "https://api.fda.gov/drug/label.json?" + urlencode({
            "search": f'({query}) AND openfda.product_type:"HUMAN" AND _exists_:clinical_pharmacology',
            "limit": 8, "sort": "effective_time:desc"})
    return "https://www.ebi.ac.uk/europepmc/webservices/rest/search?" + urlencode({
        "query": search_term(names, mode), "format": "json", "resultType": "core",
        "pageSize": 10})


def fetch(url, mode):
    request = subprocess.run(["/usr/bin/curl", "--silent", "--show-error", "--compressed",
                              "--connect-timeout", "8", "--max-time", "75",
                              "-w", "\n%{http_code}", url], capture_output=True, check=True)
    raw, status = request.stdout.rsplit(b"\n", 1)
    if status == b"404" and mode == "fda" and b"No matches found" in raw:
        return []
    if status != b"200":
        if status == b"429":
            time.sleep(45)
        raise ValueError((status, raw[:140]))
    parser = {"pubchem": profile, "fda": labels}.get(mode, papers)
    return parser(json.loads(raw))


def gather(mode, names_by_id, identities, limit, selection):
    folder = CACHE / mode
    folder.mkdir(parents=True, exist_ok=True)
    ok = failed = consecutive = 0
    for key in sorted(names_by_id):
        if selection and key not in selection:
            continue
        dest = folder / (key + ".json")
        cid = identities[key].get("cid")
        if dest.is_file() or (mode == "pubchem" and not cid):
            continue
        url = url_for(mode, names_by_id[key], cid)
        started = time.monotonic()
        try:
            result = fetch(url, mode)
            stamp = datetime.now(timezone.utc).date().isoformat()
            temp = dest.with_suffix(".part")
            temp.write_text(json.dumps(dict(url=url, date=stamp, result=result), ensure_ascii=False))
            temp.replace(dest)
            ok += 1
            consecutive = 0
        except (subprocess.CalledProcessError, KeyError, ValueError) as error:
            print(mode, key, str(error)[:230], flush=True)
            failed += 1
            consecutive += 1
            if consecutive >= 8:
                raise RuntimeError("Repeated query failures for " + mode) from error
        if ok % 50 == 0 or limit == ok:
            print(mode, ok, "searched,", failed, "need retry", flush=True)
        if limit and ok + failed >= limit:
            break
        time.sleep(max(0, (0.9 if mode in QUESTIONS else 0.55) - (time.monotonic() - started)))
    return mode, ok, failed


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mode", action="append", choices=[*QUESTIONS, "fda", "pubchem"])
    parser.add_argument("--limit", type=int)
    parser.add_argument("--drug", action="append")
    args = parser.parse_args()
    all_names = roster()
    ids = load(IDENTITIES)
    modes = args.mode or ["fda", "pubchem", *QUESTIONS]
    with ThreadPoolExecutor(max_workers=5) as pool:
        jobs = [pool.submit(gather, mode, all_names, ids, args.limit, args.drug) for mode in modes]
        results = [job.result() for job in jobs]
        print(results)
        if any(bad for _, _, bad in results):
            raise SystemExit("Review failed requests before publishing")
