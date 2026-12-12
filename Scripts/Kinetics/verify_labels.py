"""Audit the identity and provenance of kinetic label profiles offline.

Run after populating .build-artifacts/v2/research/fda with the edition's
openFDA human product label responses. Each snapshot must have the set ID,
date and version in the cited profile. A newer label needs editorial review.

This checks ingredient, route and source metadata, not semantic accuracy of
the manually selected observations. Clinical section references and study
conditions must be inspected when adding a record. Do not ship raw labels.
"""

import argparse
import json
from pathlib import Path
from urllib.parse import parse_qs, urlparse

ROOT = Path(__file__).resolve().parents[2]
ALIASES = {
    # FDA preferred substance names with identical active ingredient InChIKeys.
    # https://precision.fda.gov/uniisearch/srs/unii/EDN2NBH5SS
    "levosalbutamol": ("LEVALBUTEROL", "NDAUXUAQIAJITI-LBPRGKRZSA-N"),
    # https://precision.fda.gov/uniisearch/srs/unii/VDR09VTQ8U
    "methylscopolamine": ("METHSCOPOLAMINE", "LZCOQTDXKCNBEE-IKIFYQGPSA-N"),
}
# Limit the candidate name to the active compound and a known form in this
# edition. In particular, "amphetamine" must never match "methamphetamine".
FORMS = {
    "", "ACETATE", "ANHYDROUS", "BESYLATE", "BITARTRATE", "BROMIDE", "CHLORIDE",
    "CITRATE", "DIMESYLATE", "DIPOTASSIUM", "FUMARATE", "HYDROBROMIDE",
    "HYDROCHLORIDE", "HYDROCHLORIDE HEMIHYDRATE", "MALEATE", "MESYLATE",
    "METHYLSULFATE", "OXALATE", "SODIUM", "SUCCINATE", "SULFATE", "TARTRATE", "TOSYLATE",
}


def verify(profile, folder, identities):
    drug = profile["drugID"]
    snapshot = json.loads((folder / f"{drug}.json").read_text())
    if urlparse(snapshot["url"]).hostname != "api.fda.gov":
        raise ValueError(f"Expected an openFDA product snapshot for {drug}")
    citation = profile["source"]
    set_id, = parse_qs(urlparse(citation["url"]).query)["setid"]
    product, = [row for row in snapshot["result"] if row["set_id"] == set_id]
    date = product["effective_time"]
    edition = f"{date[:4]}-{date[4:6]}-{date[6:]} · v{product['version']}"
    if not citation["title"].endswith(edition):
        raise ValueError(f"Label changed for {drug}")
    name = drug.upper().replace("-", " ")
    if drug in ALIASES:
        name, key = ALIASES[drug]
        if identities[drug]["key"] != key:
            raise ValueError(f"Unverified alias for {drug}")
    ingredient, = product["substance_name"]
    if ingredient not in {f"{name} {form}".rstrip() for form in FORMS}:
        raise ValueError(f"Incorrect ingredient {ingredient} for {drug}")
    route = profile["route"]
    if route == "Inhalation" and set_id == "763388a5-cc89-4c25-8562-521df679b7e8":
        # The umeclidinium record codes oral inhalation as ORAL. Inspect the
        # product description explicitly to avoid treating this as a tablet.
        if drug != "umeclidinium-bromide" or "inhalation powder" not in " ".join(product["description"]).lower():
            raise ValueError("Unconfirmed umeclidinium formulation")
    elif ("RESPIRATORY (INHALATION)" if route == "Inhalation" else route.upper()) not in product["route"]:
        raise ValueError(f"Unconfirmed route {route} for {drug}")
    section = product.get("pharmacokinetics") or product.get("clinical_pharmacology")
    if not section:
        raise ValueError(f"No clinical pharmacology text for {drug}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--snapshot", type=Path, default=ROOT / ".build-artifacts/v2/research/fda")
    args = parser.parse_args()
    identities = json.loads((ROOT / "Scripts/Molecules/identities.json").read_text())
    missing = [drug for drug in identities if not (args.snapshot / f"{drug}.json").exists()]
    if missing:
        raise SystemExit(f"Missing {len(missing)} product searches, including {missing[0]}.")
    profiles = json.loads((ROOT / "Content/kinetics.json").read_text())
    labels = [p for p in profiles if p["kind"] == "label"]
    for label in labels:
        verify(label, args.snapshot, identities)
    print(f"Matched {len(labels)} label profiles against the {len(identities)}-substance search snapshot.")
