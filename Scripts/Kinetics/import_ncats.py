"""Refresh only secondary half-life estimates in Content/kinetics.json.

Run from the checkout with Python 3.9+ and the original ZIP, without extracting it.

    python3 Scripts/Kinetics/import_ncats.py frdb-v2024-12-30.zip --check

Source: Rancho BioSciences for NIH NCATS, Fast Response Database v1.5.
https://drugs.ncats.io/downloads-public/frdb-v2024-12-30.zip

ncats-rows.json fixes the candidate IDs considered per Atlas substance. The
selection favors single-ingredient adult studies and omits suspected route,
isomer, unit or analyte mismatches. This is secondary curation. A PubMed link
identifies FRDB's reference and does not imply independent full-text review.
An existing product label or primary study takes priority on the same route.
Do not derive time-series points from Cmax, AUC, or the half-life.
"""

import argparse
import csv
import hashlib
import io
import json
import re
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CONTENT = ROOT / "Content/kinetics.json"
SHA256 = "647b80d9cdac4a0517ce649570517dc1aff40545bdc84617ec9f1a56405f9c7a"

# Normalize only forms explicitly documented in the index or its reference.
# The annotated_form column often contains a compound name alone.
FORM = {
    944: "Infusion", 2012: "Tablet", 2016: "Long-acting injection",
    2641: "Capsule", 3922: "Tablet", 4087: "Tablet", 4089: "Capsule",
    4772: "Transdermal patch", 4803: "Slow-release preparation", 6131: "Injection",
    1134: "Sugar-coated tablet",
}
GROUP = {
    987: "CYP2C19 extensive metabolizers", 1702: "Mixed health status",
    1763: "Younger adults", 2068: "Half-life sample of 26", 3203: "Younger adults",
    3776: "Half-life sample of 15", 4631: "Cirrhosis", 4737: "Older patients",
    4738: "Younger adults", 4765: "Includes six smokers", 4798: "Younger adults",
    5162: "Poor metabolizers", 5360: "Surgery", 5884: "Older adults",
    5915: "Older women", 5925: "Older adults", 5933: "Younger adults",
    5980: "Maintenance hemodialysis", 6029: "Older patients", 6030: "Older patients",
    6045: "Younger adults", 6739: "General surgery", 7795: "Mass balance study",
    8182: "Surgery", 8183: "Chronic opioid treatment", 8184: "Chronic opioid treatment",
    8786: "CYP2D6 extensive metabolizers", 11559: "Smokers",
}


def population(row):
    key = int(row["id"])
    parts = [
        {"ADULT": "Adults", "CHILD": "Children", "NEWBORN": "Neonates",
         "ADOLESCENT": "Adolescents"}.get(row["pk_age_group"], "Human participants"),
        {"HEALTHY": "Healthy volunteers", "UNHEALTHY": "Patients"}.get(row["pk_health_status"])
        if key != 1702 else None,
        {"FEMALE / MALE": "Both sexes", "MALE": "Male", "FEMALE": "Female"}.get(row["pk_sex"]),
        GROUP.get(key),
        {"FASTED": "Fasted", "FED": "Fed", "HIGH-FAT": "High-fat meal"}.get(row["pk_food_status"]),
    ]
    if row["pk_population_size"] and key not in {2068, 3776}:
        parts.append("n = " + row["pk_population_size"])
    return " · ".join(filter(None, parts))


def profile(drug, route, row):
    key = int(row["id"])
    # Some cells contain several references separated by a vertical bar.
    # Link the first citation, with the full set available at the row locator.
    url = row["pk_source_uri"].split("|", 1)[0].strip()
    if " " in url or not url.startswith("https://"):
        raise ValueError(f"Invalid reference in row {key}")
    match = re.search(r"(?:pubmed\.ncbi\.nlm\.nih\.gov/|/pubmed/)(\d+)", url)
    if match:
        url = f"https://pubmed.ncbi.nlm.nih.gov/{match[1]}/"
    ref = {"EXPERIMENT": "Study", "REVIEW": "Review", "DRUG LABEL": "Product label",
           "OTHER GOV'T": "Agency document", "OTHER": "Reference"}[row["pk_source_type"]]
    reference = f"{ref} cited by NCATS" + (f" · PMID {match[1]}" if match else "")
    experiment = {
        "SINGLE": "Single administration", "MULTIPLE": "Repeated administration",
        "STEADY-STATE": "Steady state", "OTHER": "Infusion", "UNKNOWN": "Schedule unspecified"
    }[row["pk_experiment_type"]]
    return {
        "id": f"{drug}/frdb-{key}", "drugID": drug, "route": route,
        "formulation": FORM.get(key, "Formulation unspecified in this record"),
        "kind": "index", "population": population(row),
        "context": "Secondary estimate from the NCATS Fast Response Database. "
                   "The index may omit study conditions or the phase of decline. "
                   "The cited reference has not been independently checked in full.",
        "source": {"title": reference, "url": url},
        "findings": [{
            "phase": "halfLife",
            "time": row["pk_thalf_value"] + " " + row["pk_thalf_units"],
            "detail": f"{experiment} · {row['pk_analyte_pt'].lower()} in {row['pk_analyte_tissue'].lower()}.",
            "locator": f"FRDB v1.5 · frdb-pk.tsv · ID {key} · pk_thalf_value",
        }],
    }


def build(archive):
    if hashlib.sha256(archive.read_bytes()).hexdigest() != SHA256:
        raise ValueError("FRDB snapshot changed. Reconcile row IDs before updating.")
    identities = json.loads((ROOT / "Scripts/Molecules/identities.json").read_text())
    selected = json.loads(Path(__file__).with_name("ncats-rows.json").read_text())
    with zipfile.ZipFile(archive) as data:
        def rows(name):
            with data.open("frdb/frdb-" + name + ".tsv") as stream:
                yield from csv.DictReader(io.TextIOWrapper(stream, encoding="utf-8"), delimiter="\t")
        compounds = {t["compound_id"]: t["compound_unii"] for t in rows("drugs")}
        measurements = {int(t["id"]): t for t in rows("pk")}

    profiles = [t for t in json.loads(CONTENT.read_text()) if t["kind"] != "index"]
    profiles.sort(key=lambda t: (t["drugID"], t["kind"] != "study"))
    authored = {(t["drugID"], t["route"]) for t in profiles}
    for drug, keys in selected.items():
        for key in keys:
            t = measurements[key]
            cid = str(identities[drug]["cid"])
            route = "Inhalation" if t["pk_routes"] == "Respiratory" else t["pk_routes"]
            if not (
                t["pk_species"] == "Homo sapiens" and t["pkappcombo"] == "false"
                and t["pk_analyte_cid"] == cid and t["pk_application_cid"] in ("", cid)
                and t["pk_analyte_unii"] and t["pk_analyte_unii"] == compounds[t["compound_id"]]
                and t["pk_analyte_tissue"] in {"PLASMA", "SERUM", "BLOOD"}
                and route not in {"", "UNKNOWN"} and t["pk_source_uri"].startswith("https://")
                and t["pk_thalf_units"] in {"h", "min", "day", "s"} and float(t["pk_thalf_value"]) > 0
            ):
                raise ValueError(f"Ambiguous measurement for {drug} in row {key}")
            if (drug, route) not in authored:
                profiles.append(profile(drug, route, t))
    return json.dumps(profiles, indent=2, ensure_ascii=False) + "\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    result = build(args.archive)
    if args.check:
        if result != CONTENT.read_text():
            raise SystemExit("The bundled kinetic profiles differ from the pinned source.")
    else:
        CONTENT.write_text(result)
