"""Reconcile additional clinically relevant DrugCentral mechanism records.

Requires the activity archive (drugcentral.gz) in .build-artifacts/v1.2/data.
Use the curated primary MOA flag to avoid assigning every molecule with a
screened off-target to a drug class. Secondary therapeutic uses for which
the official ATC group differs are handled separately in atc.py.
"""
from pathlib import Path
import csv
import gzip
import json
import re

from atc import ANTIDEPRESSANTS, AUTONOMIC, OPIOIDS, SEDATIVES, STIMULANTS


# Reconciliation after matching the six collections by ATC, names and
# aliases. Pharmacologically related comparators are identified explicitly.
ADDITIONS = {
    OPIOIDS: {
        'Opioid agonist or modulator': ['acetylmethadol', 'ciramadol', 'levorphanol', 'nalfurafine', 'propiram'],
        'Opioid receptor antagonist': ['levallorphan'],
    },
    SEDATIVES: {
        'Barbiturate': ['butalbital', 'secbutabarbital', 'thiamylal'],
        'Anxiolytic comparator': ['alpidem'],
        'Anesthetic prodrug': ['fospropofol'],
        'Orexin receptor antagonist': ['vornorexant'],
    },
    ANTIDEPRESSANTS: {
        'MAO inhibitor': ['mebanazine', 'pheniprazine', 'pirlindole'],
    },
    AUTONOMIC: {
        'Muscarinic agonist': ['aclatonium', 'methacholine'],
        'Muscarinic antagonist': ['clidinium', 'cycrimine', 'diphenidol', 'octatropine methylbromide'],
        'Alpha adrenoceptor antagonist': ['bunazosin', 'dapiprazole', 'naftopidil'],
        'Adrenergic agonist': ['corbadrine', 'denopamine', 'etilefrine pivalate', 'levdobutamine'],
        'Beta-2 adrenergic agonist': ['arformoterol', 'levosalbutamol', 'protokylol', 'vilanterol'],
        'Ganglion blocker': ['pentolonium'],
        'Neuromuscular blocker': ['decamethonium', 'rapacuronium'],
        'Cholinesterase inhibitor': ['edrophonium'],
        'Sympathetic neuron modulation': ['bretylium', 'guanabenz', 'guanadrel', 'methyldopate', 'pargyline'],
        'Indirect sympathomimetic': ['hydroxyamfetamine', 'levmetamfetamine', 'tyramine'],
        'Antiarrhythmic comparator with beta receptor activity': ['propafenone'],
    },
    STIMULANTS: {
        'Sympathomimetic appetite suppressant': ['benzphetamine', 'phendimetrazine', 'phenmetrazine'],
    },
}
ALIASES = {
    'pentolonium': ['pentolinium'],
    'levosalbutamol': ['levalbuterol'],
    'levmetamfetamine': ['levomethamphetamine', 'levomethamfetamine', 'L-methamphetamine'],
    'hydroxyamfetamine': ['hydroxyamphetamine'],
    'secbutabarbital': ['butabarbital'],
    'corbadrine': ['levonordefrin'],
    'octatropine methylbromide': ['anisotropine methylbromide'],
}


def build(directory):
    database = directory / 'data' / 'drugcentral.gz'
    with gzip.open(database, 'rt') as stream:
        table = csv.DictReader(stream, delimiter='\t')
        ids = {row['DRUG_NAME']: int(row['STRUCT_ID']) for row in table if row['MOA'] == '1'}
    roster = []
    for collection, groups in ADDITIONS.items():
        for subclass, ingredients in groups.items():
            for name in ingredients:
                roster.append({
                    'id': re.sub('[^a-z0-9]+', '-', name),
                    'name': name.capitalize(),
                    'collections': [collection],
                    'aliases': ALIASES.get(name, []),
                    'subclass': subclass,
                    'dcID': ids[name],
                    'atc': [],
                })
    assert len({row['dcID'] for row in roster}) == len(roster)
    output = directory / 'dc-extra.json'
    output.write_text(json.dumps(sorted(roster, key=lambda x: x['id']), indent=2) + '\n')
    print('Additional clinically relevant mechanism records:', len(roster))


if __name__ == '__main__':
    build(Path('.build-artifacts/v1.2'))
