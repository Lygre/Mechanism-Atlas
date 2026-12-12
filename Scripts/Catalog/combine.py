"""Reconcile reviewed source lists before resolving structures or assigning evidence.

Run from the project root after atc.py and the panel importers. Keep named
stereoisomers distinct. Merge aliases only after reviewing identity collisions.
"""
import json
from pathlib import Path
from supplementary_listings import ROWS

WORK = Path(".build-artifacts/v1.2")
CONTENT = Path("Content")
BASE_PACKS = ["opioids", "sedatives", "stimulants", "antidepressants", "dissociatives", "autonomic"]


def read(path):
    return json.loads(path.read_text())


def save(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")


def original():
    return {d["id"]: d for pack in BASE_PACKS for d in read(CONTENT / (pack + ".json"))["drugs"]}


def merge():
    existing = original()
    joined = {}
    for filename in ["atc", "dc-extra", "research", "supplementary_listings"]:
        path = WORK / (filename + ".json")
        rows = ROWS if filename == "supplementary_listings" else read(path)
        for entry in rows:
            key = entry["id"]
            record = joined.setdefault(key, {"id": key, "name": entry["name"], "collections": [],
                                             "aliases": [], "subclass": entry["subclass"], "atc": []})
            for field in ["collections", "aliases", "atc"]:
                record[field] = list(dict.fromkeys(record[field] + entry.get(field, [])))
            for field in ["cid", "smiles", "inchikey", "dcID", "reading"]:
                if entry.get(field):
                    record[field] = entry[field]
            if filename == "research":
                record.setdefault("studies", []).append(entry)
            if filename == "supplementary_listings" and key in existing:
                record["name"] = existing[key]["name"]
            if entry["name"].casefold() != record["name"].casefold() and entry["name"] not in record["aliases"]:
                record["aliases"].append(entry["name"])
    save(WORK / "roster.json", [r for key, r in sorted(joined.items()) if key not in existing])
    save(WORK / "overlap.json", [r for key, r in sorted(joined.items()) if key in existing])
    print(len(existing.keys() | joined.keys()), "identities,", len(joined.keys() - existing.keys()), "new")


if __name__ == "__main__":
    merge()
