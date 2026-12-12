"""Build the separately licensed IUPHAR/BPS Guide to PHARMACOLOGY subset.

Place the unmodified 2026.4 TSVs obtained through the official Downloads page
in .build-artifacts/v2/research/guide/. No login information enters the build.
Matches require the entire InChIKey AND the PubChem CID. A labelled tracer
can share the parent compound's identifiers, so also reject all tracer flags.
"""
from collections import defaultdict
import csv
import hashlib
import html
import json
from pathlib import Path
import re

CACHE = Path(".build-artifacts/v2/research/guide")
OUTPUT = Path("Content/guide-interactions.json")
VERSION = "2026.4"


def unpack(name):
    path = CACHE / (name + ".tsv")
    with path.open(encoding="utf-8-sig", newline="") as stream:
        if "Version: " + VERSION + " " not in next(stream):
            raise ValueError("Unexpected GtoPdb release for " + name)
        return list(csv.DictReader(stream, delimiter="\t"))


def plain(value):
    return html.unescape(re.sub("<[^>]*>", "", value)).strip()


def main():
    chemicals = json.loads(Path("Scripts/Molecules/identities.json").read_text())
    index = {(row["key"], str(row.get("cid"))): key for key, row in chemicals.items() if row.get("cid")}
    mappings = {row["Ligand id"]: row for row in unpack("ligand_id_mapping")}
    matches = {}
    for ligand in unpack("ligands"):
        key = index.get((ligand["InChIKey"], ligand["PubChem CID"]))
        if not key or ligand["Labelled"] or ligand["Radioactive"]:
            continue
        gid = ligand["Ligand ID"]
        if mappings[gid]["PubChem CID"] != ligand["PubChem CID"] or key in matches.values():
            raise ValueError("Ambiguous ligand " + gid)
        matches[gid] = key

    rows = defaultdict(list)
    for line, row in enumerate(unpack("interactions"), 3):
        key = matches.get(row["Ligand ID"])
        if not key or row["Target Species"] == "None" or row["Type"] == "None":
            continue
        # PMID 17125255 describes an analogue of topiramate. Without
        # independent confirmation, withhold the methocarbamol assignment.
        if key == "methocarbamol" and row["PubMed ID"] == "17125255":
            continue
        papers = [p for p in row["PubMed ID"].split("|") if p.isdigit()]
        if not papers or not row["Target ID"].isdigit():
            continue
        # Avoid reversing a bound when switching between concentration and
        # negative log units. Only keep measurements explicitly given as equal.
        metric = row["Affinity Units"]
        result = None
        if metric != "-" and row["Original Affinity Relation"] == "=":
            if row["Affinity Median"]:
                result = f'{float(row["Affinity Median"]):.2f}'
            elif row["Affinity High"] and row["Affinity Low"]:
                result = f'{float(row["Affinity Low"]):.2f}–{float(row["Affinity High"]):.2f}'
        action = row["Action"]
        if action == "None" or action == row["Type"]:
            action = row["Type"]
        elif row["Type"] in ("Allosteric modulator", "Channel blocker", "Activator"):
            action = row["Type"] + " · " + action.lower()
        rows[key].append(dict(id=line, key=chemicals[key]["key"], target=plain(row["Target"]),
                              targetID=row["Target ID"], ligandID=row["Ligand ID"],
                              species=row["Target Species"], action=plain(action), references=papers,
                              site=plain(row["Receptor Site"]) or None,
                              note=plain(row["Action comment"]) or None,
                              assay=plain(row["Assay Description"]) or None,
                              genes=[n for n in row["Target Gene Symbol"].split("|") if n],
                              metric=metric if result else None, result=result))

    payload = dict(version=VERSION, source="IUPHAR/BPS Guide to PHARMACOLOGY",
                   license="CC BY-SA 4.0 · database ODbL 1.0", data=rows,
                   matches=sorted(matches.values()),
                   sha256={path.name: hashlib.sha256(path.read_bytes()).hexdigest()
                           for path in sorted(CACHE.glob("*.tsv"))})
    OUTPUT.write_text(json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n")
    print(len(matches), "matched,", len(rows), "with", sum(map(len, rows.values())), "interactions")


if __name__ == "__main__":
    main()
