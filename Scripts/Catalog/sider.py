"""Build selected, traceable product-label findings for the v1.2 additions.

Adapted from Kuhn et al., SIDER 4.1, released October 21, 2015,
https://sideeffects.embl.de/download/ (https://doi.org/10.1093/nar/gkv1075).
The adapted findings in Content/sider-labels.json are distributed under
CC BY-SA 4.0, https://creativecommons.org/licenses/by-sa/4.0/. The organ
grouping, identity checks and selection of examples are atlas editorial work.

Run after combine.py. The two inputs in .build-artifacts/v1.2/data are
drug_names.tsv and meddra_all_label_se.tsv.gz from that release, saved as
sider_names.tsv and sider_labels.gz. STITCH IDs use the 2015 snapshot.
"""
from collections import defaultdict
from pathlib import Path
import csv
import gzip
import json
import re

WORK = Path('.build-artifacts/v1.2')
SOURCE = {
    'title': 'Kuhn et al. · SIDER 4.1 · label extracts (2015-10-21) · adapted under CC BY-SA 4.0',
    'url': 'https://sideeffects.embl.de/download/',
}

# These terms identify a reported symptom, observation or diagnosis. They
# locate the finding itself, without inferring the site of molecular action.
# Prefer unambiguous terms. Keep symptoms with several possible anatomical
# origins in whole-person findings.
TERMS = {
    'brain': ('Somnolence', 'Insomnia', 'Amnesia', 'Confusional state', 'Sedation',
              'Hallucination', 'Ataxia', 'Dysarthria', 'Convulsion'),
    'eye': ('Vision blurred', 'Mydriasis', 'Miosis', 'Diplopia', 'Dry eye',
            'Accommodation disorder', 'Intraocular pressure increased', 'Conjunctivitis'),
    'ear': ('Tinnitus', 'Vertigo', 'Hypoacusis', 'Deafness'),
    'heart': ('Bradycardia', 'Tachycardia', 'Palpitations', 'Arrhythmia',
              'Atrial fibrillation', 'Atrioventricular block', 'Sinus tachycardia'),
    'vessels': ('Orthostatic hypotension', 'Hypotension', 'Hypertension', 'Vasodilatation',
                'Vasoconstriction', 'Blood pressure increased', 'Blood pressure decreased'),
    'lung': ('Respiratory depression', 'Bronchospasm', 'Dyspnoea', 'Apnoea', 'Hypoventilation',
             'Cough', 'Bradypnoea', 'Tachypnoea'),
    'gut': ('Constipation', 'Diarrhoea', 'Nausea', 'Vomiting', 'Dyspepsia', 'Dry mouth',
            'Abdominal pain', 'Flatulence', 'Dysphagia', 'Gastritis'),
    'liver': ('Hepatitis', 'Cholestasis', 'Alanine aminotransferase increased',
              'Hepatic enzyme increased', 'Hepatic function abnormal', 'Hepatotoxicity'),
    'kidney': ('Renal impairment', 'Acute kidney injury', 'Renal failure',
               'Nephritis', 'Renal failure acute', 'Nephrotic syndrome'),
    'bladder': ('Urinary retention', 'Urinary incontinence', 'Pollakiuria',
                'Bladder spasm', 'Urinary urgency', 'Dysuria'),
    'muscle': ('Myalgia', 'Muscular weakness', 'Muscle spasms', 'Muscle rigidity',
               'Muscle twitching', 'Myopathy'),
    'skin': ('Rash', 'Pruritus', 'Hyperhidrosis', 'Dry skin', 'Urticaria', 'Erythema',
             'Dermatitis', 'Alopecia'),
    'endocrine': ('Hyperprolactinaemia', 'Blood prolactin increased',
                  'Inappropriate antidiuretic hormone secretion', 'Hypothyroidism',
                  'Hyperthyroidism', 'Adrenal insufficiency'),
    'blood': ('Thrombocytopenia', 'Leukopenia', 'Anaemia', 'Neutropenia', 'Eosinophilia',
              'Agranulocytosis', 'Pancytopenia'),
    'reproductive': ('Erectile dysfunction', 'Ejaculation disorder', 'Amenorrhoea',
                     'Ejaculation delayed', 'Gynaecomastia', 'Galactorrhoea',
                     'Retrograde ejaculation', 'Menstrual disorder'),
    'peripheralNerves': ('Neuropathy peripheral', 'Peripheral sensory neuropathy',
                         'Peripheral motor neuropathy', 'Polyneuropathy', 'Peripheral neuritis'),
    'systemic': ('Fatigue', 'Dizziness', 'Asthenia', 'Headache', 'Syncope', 'Tremor',
                 'Malaise', 'Hypersensitivity', 'Pyrexia', 'Hypoglycaemia'),
}

# STITCH flat structures may merge enantiomers. These reviewed stereo IDs
# disambiguate the historical records. Omit unresolved assignments rather
# than transfer observations between a racemate and a single isomer.
STEREO = {
    'cisatracurium': 62886,
    'citalopram': 2771,
    'doxepin': 3158,
    'ephedrine': 9294,
    'pseudoephedrine': 7028,
    'formoterol': 3410,
    'arformoterol': 3083544,
    'homatropine': 3623,
    'methylscopolamine': 49800046,
    'levomilnacipran': 6917778,
    'scopolamine': 5184,
    'tolterodine': 443878,
    'trospium': 5596,
    'zopiclone': 5735,
}
# Matching is ingredient-specific. For the named alternatives, confirm
# SIDER's historical identity before accepting the corresponding label.
OTHER_NAMES = {
    'butylscopolamine': 'Buscopan',
    'dextropropoxyphene': 'propoxyphene',
    'dipivefrine': 'dipivefrin',
    'mepenzolate': 'Cantril',
    'methylscopolamine': 'N-methylscopolamine',
    'selegiline': 'deprenyl',
    'arformoterol': 'formoterol',
    'pseudoephedrine': 'ephedrine',
    'levomilnacipran': 'milnacipran',
}
# The archival flat match is affected by duplicated or inconsistent isomer
# assignments, and cannot anchor a substance-specific monograph.
AMBIGUOUS = {'phenylpropanolamine', 'milnacipran'}


def normalized(name):
    return re.sub(r' (bromide|chloride|iodide|metilsulfate)$', '', name.casefold())


def match_drugs(roster, drug_names):
    index = defaultdict(list)
    selected = {}
    for flat, name in drug_names.items():
        index[normalized(name)].append(flat)
    for drug in roster:
        key = drug['id']
        if key in AMBIGUOUS or not (drug.get('atc') or drug.get('dcID')):
            continue
        names = [drug['name'], *drug['aliases']]
        if key in OTHER_NAMES:
            names.append(OTHER_NAMES[key])
        flat_ids = {flat for name in names for flat in index[normalized(name)]}
        # Two compounds share the generated name 'propoxyphene'. The
        # dextropropoxyphene record in this snapshot has ATC N02AC04.
        if key == 'dextropropoxyphene':
            flat_ids.intersection_update({'CID100010100'})
        if len(flat_ids) > 1:
            raise ValueError(f'Review multiple SIDER structures for {key}: {flat_ids}')
        if flat_ids:
            selected[key] = flat_ids.pop()
    return selected


def extract(input_file, matches):
    terms = {term for examples in TERMS.values() for term in examples}
    included = set(matches.values())
    observations = defaultdict(lambda: defaultdict(lambda: defaultdict(set)))
    with gzip.open(input_file, 'rt') as file:
        for line in file:
            label, flat, stereo, original, kind, mapped, term = line.rstrip('\n').split('\t')
            if flat not in included:
                continue
            by_term = observations[flat][stereo]
            # A PT created by mapping a different concept is less specific.
            # Accept only preferred terms with the same concept on the label.
            if kind == 'PT' and original == mapped and term in terms:
                by_term[term].add((label, original))
    return observations


def find_examples(flat, stereo, by_term):
    findings = []
    for region, terms in TERMS.items():
        present = [term for term in terms if term in by_term]
        if not present:
            continue
        # Use one traceable example per region. Repeated labels help select
        # representative terms but cannot estimate the likelihood of an event.
        term = max(present, key=lambda name: len(by_term[name]))
        label, concept = sorted(by_term[term])[0]
        findings.append({
            'region': region,
            'title': term,
            'detail': 'SIDER identified this term in historical product information. '
                      'The map groups it by the reported finding. This extraction cannot '
                      'establish causality, frequency or a site of drug action.',
            'locator': f'{label} · STITCH {flat} / {stereo} · PT {concept}',
        })
    return findings


def main():
    # Only clinical-source names take part in matching. A research panel may
    # add aliases to a joined record without identifying a labeled product.
    active = {d['id'] for d in json.loads((WORK / 'roster.json').read_text())}
    roster = [
        d for filename in ('atc.json', 'dc-extra.json')
        for d in json.loads((WORK / filename).read_text())
        if d['id'] in active
    ]
    with (WORK / 'data/sider_names.tsv').open() as handle:
        drug_names = dict(csv.reader(handle, delimiter='\t'))
    matches = match_drugs(roster, drug_names)
    evidence = extract(WORK / 'data/sider_labels.gz', matches)
    reports = {}
    assigned = set()
    for key, flat in sorted(matches.items()):
        stereo_ids = evidence[flat]
        if key in STEREO:
            stereo = f'CID{STEREO[key]:09d}'
        elif len(stereo_ids) == 1:
            stereo = next(iter(stereo_ids))
        else:
            raise ValueError(f'Unreviewed stereochemistry for {key}: {list(stereo_ids)}')
        if stereo not in stereo_ids or stereo in assigned:
            raise ValueError(f'Missing or duplicated SIDER stereo assignment for {key}')
        assigned.add(stereo)
        findings = find_examples(flat, stereo, stereo_ids[stereo])
        if findings:
            reports[key] = {'source': SOURCE, 'locator': 'meddra_all_label_se.tsv.gz', 'findings': findings}
    path = Path('Content/sider-labels.json')
    path.write_text(json.dumps(reports, indent=2, ensure_ascii=False) + '\n')
    print('SIDER 4.1:', len(reports), 'ingredients,',
          sum(len(report['findings']) for report in reports.values()), 'mapped label terms')


if __name__ == '__main__':
    main()
