#!/usr/bin/env python3
"""Refresh candidate wwPDB coordinates: python review_experimental.py CACHE --download.

Review the resulting pins before replacing experimental-sources.json. Give this tool a
fresh cache to check a newer dictionary edition. Building the app never runs this step.
"""
import argparse
import hashlib
import json
import re
from collections import defaultdict
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import quote

from rdkit import Chem, RDLogger

from experimental import cached_text, deposited_structure

HERE = Path(__file__).resolve().parent
INDEX = 'https://files.wwpdb.org/pub/pdb/data/monomers/Components-inchikey.ich'


def search_entries(ccd, cache, online):
    query = {'query': {'type': 'terminal', 'service': 'text', 'parameters': {
        'attribute': 'rcsb_nonpolymer_entity_container_identifiers.nonpolymer_comp_id',
        'operator': 'exact_match', 'value': ccd}}, 'return_type': 'entry',
        'request_options': {'paginate': {'start': 0, 'rows': 25}, 'sort': [
            {'sort_by': 'rcsb_entry_info.resolution_combined', 'direction': 'asc'}]}}
    url = 'https://search.rcsb.org/rcsbsearch/v2/query?json=' + quote(json.dumps(query))
    result = cached_text(cache, f'{ccd}-ranked.json', url, online)
    return [r['identifier'] for r in json.loads(result)['result_set']] if result else []


def instances(ccd, cache, online):
    """Try the CCD deposit first, then deposited instances in resolution order."""
    cif = cached_text(cache, ccd + '.cif', f'https://files.rcsb.org/ligands/download/{ccd}.cif', online)
    match = re.search(r'^_chem_comp.pdbx_model_coordinates_db_code\s+([0-9][A-Za-z0-9]{3})\b', cif, re.M)
    def entries():
        if match:
            yield match[1].upper()
        # Query the ranked list only if the CCD's reference deposit was unusable.
        yield from search_entries(ccd, cache, online)

    visited = set()
    for entry in entries():
        if entry in visited:
            continue
        visited.add(entry)
        url = 'https://www.ebi.ac.uk/pdbe/api/pdb/entry/ligand_monomers/' + entry.lower()
        try:
            data = cached_text(cache, entry + '-monomers.json', url, online)
        except HTTPError as error:
            if error.code == 404:
                continue
            raise
        rows = json.loads(data).get(entry.lower(), [])
        for asym in sorted({r['struct_asym_id'] for r in rows if r['chem_comp_id'] == ccd}):
            yield entry, asym


def candidate_pins(drug_id, expected_key, spec, by_connectivity, cache, online):
    if drug_id == 'damgo':
        yield {'entry': '6DDE', 'asym': 'D', 'peptide': ['TYR', 'DAL', 'GLY', 'MEA', 'ETA'],
               'key': expected_key}
        return

    # For an explicitly unspecified center, the full geometry check below must
    # still reproduce every specified center, charge, formula and chemical bond.
    unspecified = 'unspecified' in spec.get('form', '')
    matches = [(key, ccd) for key, ccd in by_connectivity[expected_key[:14]]
               if key == expected_key or (unspecified and key[-1] == expected_key[-1])]
    for key, ccd in sorted(matches, key=lambda pair: (pair[0] != expected_key, pair[1])):
        for entry, asym in instances(ccd, cache, online):
            yield {'entry': entry, 'asym': asym, 'ccd': ccd, 'key': key}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache', type=Path)
    parser.add_argument('--download', action='store_true')
    args = parser.parse_args()
    cache = args.cache
    cache.mkdir(parents=True, exist_ok=True)
    # ModelServer V2000 files may omit the 3D header flag. RDKit reads the
    # nonzero coordinates, and deposited_structure checks each spatial identity.
    RDLogger.DisableLog('rdApp.warning')
    index = cached_text(cache, 'index', INDEX, args.download)
    by_connectivity = defaultdict(list)
    for line in index.splitlines():
        key, ccd, *_ = line.split('\t')
        by_connectivity[key[:14]].append((key, ccd.strip()))
    specs = json.loads((HERE / 'identities.json').read_text())
    pins = {}
    for did, spec in sorted(specs.items()):
        if did in ('nitrous-oxide', 'xenon'):
            # NIST gas-phase geometry is pinned independently. A single Xe atom
            # has no internal coordinates to obtain from a particular deposit.
            continue
        model = Chem.MolFromSmiles(spec.get('modelSMILES', spec['smiles']))
        expected_key = Chem.MolToInchiKey(model)
        for pin in candidate_pins(did, expected_key, spec, by_connectivity, cache, args.download):
            try:
                _, digest = deposited_structure(pin, model, cache, args.download)
            except (ValueError, RuntimeError) as error:
                print(did, str(error), flush=True)
                continue
            except HTTPError as error:
                if error.code == 404:
                    continue
                raise
            pins[did] = dict(pin, sha256=digest)
            print(did, pin['entry'], pin['asym'], flush=True)
            break
    review = {'indexURL': INDEX, 'indexSHA256': hashlib.sha256(index.encode()).hexdigest(),
              'rosterCount': len(specs), 'models': pins}
    (cache / 'experimental-sources.json').write_text(json.dumps(review, ensure_ascii=False, indent=2) + '\n')
    print('Pinned', len(pins), 'experimental coordinate sets.')


if __name__ == '__main__':
    main()
