"""Complete timed-out Europe PMC topic screens against PubMed directly.

This preserves the exact provider and query with each search. A search hit
is a candidate for review. It is never itself evidence for an effect.
"""
from datetime import datetime, timezone
import json
import re
import subprocess
import time
from urllib.parse import urlencode
from xml.etree import ElementTree as ET

from collect import CACHE, QUESTIONS, roster, terms


def query(names, mode):
    drugs = " OR ".join(f'"{n}"[tiab]' for n in terms(names))
    question = re.sub(r'"[^"]+"|[a-z][a-z*]*', r'\g<0>[tiab]', QUESTIONS[mode])
    term = f'({drugs}) AND ({question}) NOT retracted publication[pt]'
    return "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esearch.fcgi?" + urlencode(
        dict(db="pubmed", term=term, retmode="json", retmax=10, sort="relevance"))


def request(url):
    started = time.monotonic()
    try:
        return subprocess.run(["/usr/bin/curl", "--silent", "--show-error", "--compressed", "-f",
                               "--connect-timeout", "10", "--max-time", "60", url],
                              capture_output=True, check=True).stdout
    finally:
        # When the independent human trial search runs at 1.5 requests per
        # second, keep at most one request per second on this channel.
        delay = 1.18 if (CACHE / "clinical-screen-active").exists() else 0.40
        time.sleep(max(0, delay - (time.monotonic() - started)))


def complete(batch):
    # The cache is shared with the clinical screen, and stays outside Content.
    directory = CACHE / "ncats-abstracts"
    directory.mkdir(exist_ok=True)
    ids = sorted({pmid for _, _, result in batch for pmid in result["idlist"]
                  if not (directory / (pmid + ".xml")).is_file()})
    if ids:
        root = ET.fromstring(request(
            "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi?db=pubmed&retmode=xml&id=" + ",".join(ids)))
        for item in root.findall("PubmedArticle"):
            key = item.findtext("./MedlineCitation/PMID")
            assert key in ids
            (directory / (key + ".xml")).write_bytes(ET.tostring(item, encoding="utf-8"))
    for path, url, result in batch:
        records = []
        for pmid in result["idlist"]:
            file = directory / (pmid + ".xml")
            if not file.exists():
                # EFetch may omit a book record. Keep its identifier marked
                # unresolved rather than claiming to have read the abstract.
                records.append(dict(pmid=pmid))
                continue
            article = ET.parse(file)
            def field(name):
                return " ".join("".join(text.itertext()) for text in article.findall(".//" + name))
            records.append(dict(pmid=pmid, title=field("ArticleTitle"), abstractText=field("AbstractText"),
                                pubYear=field("PubDate/Year"), pubTypeList=field("PublicationType")))
        if path.exists():
            cached = json.loads(path.read_text())["result"]
            if cached["total"] == 0 or cached["records"]:
                continue
        stamp = datetime.now(timezone.utc).date().isoformat()
        tmp = path.with_suffix(".pubmed")
        tmp.write_text(json.dumps(dict(date=stamp, url=url, result=dict(total=int(result["count"]), records=records))))
        tmp.replace(path)


def main():
    batch = []
    roster_by_id = roster()
    # Work from the middle so either provider can resume interrupted searches.
    drugs = [k for _, k in sorted(enumerate(sorted(roster_by_id)),
                                 key=lambda entry: abs(entry[0] - len(roster_by_id) // 2))]
    jobs = [(key, mode) for key in drugs for mode in QUESTIONS]
    failures = consecutive = count = 0
    for key, mode in jobs:
        path = CACHE / mode / (key + ".json")
        if path.exists():
            cached = json.loads(path.read_text())["result"]
            if cached["total"] == 0 or cached["records"]:
                continue
        try:
            url = query(roster_by_id[key], mode)
            result = json.loads(request(url))["esearchresult"]
            if not result.get("count") or (int(result["count"]) and not result.get("idlist")):
                raise ValueError(result.get("errorlist"))
            batch.append((path, url, result))
            if len(batch) >= 7:
                ready, batch = batch, []
                complete(ready)
            count += 1
            consecutive = 0
            if count % 50 == 0:
                print(count, key, "failures", failures, flush=True)
        except (subprocess.CalledProcessError, ValueError, KeyError, ET.ParseError) as error:
            failures += 1
            consecutive += 1
            print(key, mode, str(getattr(error, "stderr", None) or error)[:130], flush=True)
            if consecutive >= 4:
                raise
            time.sleep(5)
    complete(batch)
    print(count, failures)


if __name__ == "__main__":
    main()
