"""Build the offline human tissue extract from the two pinned HPA v24.1 ZIP files.

Download rna_tissue_consensus.tsv.zip and normal_ihc_data.tsv.zip from
https://v24.proteinatlas.org/humanproteome/tissue/data, then run
python3 Scripts/Anatomy/import-tissues.py RNA_ZIP IHC_ZIP.
The input checksums pin the reproducible, cited edition.
"""
import csv
import hashlib
import io
import json
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CONTENT = ROOT / "Content"
REGIONS = {
    "brain": "amygdala|basal ganglia|caudate|cerebellum|cerebral cortex|choroid plexus|dorsal raphe|hippocampal formation|hippocampus|hypothalamus|midbrain|spinal cord|substantia nigra",
    "eye": "eye|retina",
    "heart": "heart muscle",
    "lung": "bronchus|lung",
    "gut": "colon|duodenum|esophagus|oral mucosa|rectum|salivary gland|small intestine|stomach|tongue",
    "liver": "gallbladder|liver",
    "kidney": "kidney",
    "bladder": "urinary bladder",
    "muscle": "skeletal muscle",
    "skin": "hair|skin|sole of foot",
    "endocrine": "adrenal gland|pancreas|parathyroid gland|pituitary gland|thyroid gland",
    "blood": "appendix|bone marrow|lymph node|spleen|thymus|tonsil",
    "reproductive": "breast|cervix|endometrium|epididymis|fallopian tube|lactating breast|ovary|placenta|prostate|seminal vesicle|testis|vagina",
}
region_by_tissue = {
    tissue: region for region, tissues in REGIONS.items() for tissue in tissues.split("|")
}

def records(path, checksum):
    data = Path(path).read_bytes()
    if hashlib.sha256(data).hexdigest() != checksum:
        raise ValueError(f"Unexpected HPA version or damaged archive: {path}")
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        with io.TextIOWrapper(archive.open(archive.namelist()[0])) as stream:
            yield from csv.DictReader(stream, delimiter="\t")

def main(rna_zip, ihc_zip):
    edition = json.loads((CONTENT / "anatomy.json").read_text())
    genes = {g for entry in edition["targets"].values() for g in entry["genes"]}
    # One representative positive measurement per gene and organ keeps the map
    # readable. Prefer localized, supported protein staining over bulk RNA.
    # Lexical tie-breaking is deterministic and does not imply a biological rank.
    best = {}
    for r in records(rna_zip, "d815123757837c51e6aa7af1ca4299bfc11195c1199608dcc2c244367b61b42a"):
        gene, tissue = r["Gene name"], r["Tissue"].lower()
        if gene not in genes or tissue not in region_by_tissue or float(r["nTPM"]) < 1:
            continue
        key = (gene, region_by_tissue[tissue])
        score = (0, float(r["nTPM"]), tissue)
        row = dict(region=key[1], ensembl=r["Gene"], tissue=tissue, nTPM=float(r["nTPM"]))
        if key not in best or score > best[key][0]:
            best[key] = (score, row)
    for r in records(ihc_zip, "71dd993e032ad40f91dd2885dd65a59f522fad008fcfe6affb0862056ad818c6"):
        gene, tissue, cell = r["Gene name"], r["Tissue"].lower(), r["Cell type"]
        if gene not in genes or tissue not in region_by_tissue:
            continue
        if r["Reliability"] not in ("Enhanced", "Supported") or r["Level"] not in ("High", "Medium", "Low"):
            continue
        key = (gene, region_by_tissue[tissue])
        score = (1, r["Reliability"] == "Enhanced", ("Low","Medium","High").index(r["Level"]), tissue, cell)
        row = dict(region=key[1], ensembl=r["Gene"], tissue=r["IHC tissue name"].lower(),
                   cell=cell, level=r["Level"], reliability=r["Reliability"])
        if key not in best or score > best[key][0]:
            best[key] = (score, row)
    result = {gene: [] for gene in sorted(genes)}
    for (gene, region), (_, row) in sorted(best.items()):
        result[gene].append(row)
    if not all(result.values()):
        raise ValueError("Missing gene data for " + str([g for g, rows in result.items() if not rows]))
    (CONTENT / "human-tissues.json").write_text(json.dumps(result, indent=2, ensure_ascii=False)+"\n")

if __name__ == "__main__":
    main(*sys.argv[1:])
