"""Reconcile individual substances with the WHO Collaborating Centre ATC/DDD Index.

Source: WHO Collaborating Centre for Drug Statistics Methodology, Oslo, Norway,
ATC/DDD Index 2026, https://atcddd.fhi.no/atc_ddd_index/. Run from the repo
root. The working HTML cache stays outside the application. No DDD values,
guideline text or website documents are copied into the app.
"""
import concurrent.futures
from pathlib import Path
import collections
import html
import json
import re
import subprocess
import hashlib
import time

WORK = Path('.build-artifacts/v1.2')
CACHE = WORK / 'data' / 'atc-2026'
# Pin the sorted code/name list so an updated website or incomplete response
# cannot silently change a release. Review differences before advancing.
INDEX_SHA256 = '385a7e46c9cedf0a76fdf729ebabe275625e7dace8d473e4d56a13428656c405'
BASE = 'https://atcddd.fhi.no/atc_ddd_index/'
PREFIXES = """
N02A N01A N07B A07D A06AH R05DA V03AB N05B N05C N03AA N03AB N03AE N06A N06B A08AA R07AB N01BC N04BB N06D
A03A A03B A03F A02BX A03FA A05AA A06AD A07XA A16AX B02BC C01CA C02A C02B C02C C04A C07A C08CA D11AA D11AX G02CA G04BD G04BE G04CA M03A M03BX N04A N07A R01A R01BA R03A R03B R03C S01EA S01EB S01ED S01FA S01FB S01GA V03AN
N07XX R03DA R06AA R06AD C01CX N02CX N02BG N04BD A04AD C05AX M03BA
""".split()


def fetch(code):
    path = CACHE / (code + '.html')
    if not path.exists():
        for retry in range(4):
            url = f'{BASE}?code={code}&showdescription=no'
            page = subprocess.run(
                ['curl', '-fsSL', '--max-time', '18', url], capture_output=True
            )
            if not page.returncode and b'Last updated:' in page.stdout and b'2026-' in page.stdout:
                path.write_bytes(page.stdout)
                break
            time.sleep(retry + 1)
        else:
            raise RuntimeError(f'Could not read the 2026 ATC index for {code}')
    markup = path.read_text(encoding='iso-8859-1')
    pairs = re.findall(r'<a href="\./\?code=([A-Z0-9]+)&showdescription=(?:yes|no)">([^<]+)</a>', markup)
    return {k: html.unescape(v).strip() for k, v in pairs if k.startswith(code) and k != code}


def index(prefixes):
    CACHE.mkdir(parents=True, exist_ok=True)
    work = set(prefixes)
    queried = set()
    substances = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        while work:
            page_names = sorted(work)
            work.clear()
            queried.update(page_names)
            for entries in pool.map(fetch, page_names):
                for code, name in entries.items():
                    if len(code) == 7:
                        substances[code] = name
                    elif code not in queried:
                        work.add(code)
    snapshot = json.dumps(substances, ensure_ascii=False, sort_keys=True).encode()
    if hashlib.sha256(snapshot).hexdigest() != INDEX_SHA256:
        raise ValueError('The ATC index differs from the reviewed 2026 snapshot')
    return dict(sorted(substances.items()))


# Each prefix identifies a group considered in full. Mixed groups use
# ingredient-specific selections to avoid calling all nootropics stimulants,
# or all agents with a shared clinical indication pharmacologically equivalent.
OPIOIDS = 'Opioids'
SEDATIVES = 'Sedatives'
STIMULANTS = 'Stimulants'
ANTIDEPRESSANTS = 'Antidepressants'
DISSOCIATIVES = 'Dissociatives'
AUTONOMIC = 'Autonomic Drugs'
GROUPS = {
    OPIOIDS: {
        'Opioid analgesic': 'N02A',
        'Opioid-active analgesic comparator': 'N02BG05',
        'Opioid anesthetic': 'N01AH',
        'Intestinal opioid modulation': 'A07DA A06AH',
        'Cough suppressant with opioid activity': 'R05DA01 R05DA03 R05DA04 R05DA06 R05DA08 R05DA10 R05DA12',
        'Opioid substitution': 'N07BC01 N07BC02 N07BC03 N07BC05 N07BC06',
        'Opioid receptor modulation': 'V03AB02 V03AB15 N07BB04 N07BB05 N07BB06 A03AA05 N06AX14',
    },
    SEDATIVES: {
        'Benzodiazepine or related anxiolytic': 'N05BA N03AE M03BX07',
        'Benzodiazepine or related hypnotic': 'N05CD',
        'Other anxiolytic': 'N05BB N05BC N05BD N05BE N05BX',
        'Barbiturate and related sedative': 'N05CA N01AF N03AA N01AG',
        'Nonbenzodiazepine hypnotic': 'N05CF',
        'Melatonin pathway': 'N05CH',
        'Orexin pathway': 'N05CJ',
        'Other hypnotic or sedative': 'N05CC N05CE N05CM N06BX22',
        'General anesthetic': 'N01AA N01AB N01AX N02BG09',
        'Sedating H1 antihistamine': 'R06AA02 R06AA09 R06AD01 R06AD02',
        'Centrally acting muscle relaxant comparator': 'M03BA02',
        'Other sedative': 'N07XX04',
        'Benzodiazepine reversal': 'V03AB25',
    },
    STIMULANTS: {
        'Psychostimulant or wakefulness agent': 'N06BA N06BX14 N06BX15 N06BX17 N01BC N07BA01 C01CA26',
        'Xanthine': 'N06BC R03DA04 R03DA07',
        'Wakefulness agent': 'N07XX11',
        'Centrally acting appetite suppressant': 'A08AA01 A08AA03 A08AA05 A08AA06 A08AA07 A08AA08 A08AA09 A08AA10',
        'Respiratory stimulant': 'R07AB',
    },
    ANTIDEPRESSANTS: {
        'Tricyclic or related antidepressant': 'N06AA',
        'SSRI group': 'N06AB',
        'MAO inhibitor': 'N06AF N06AG N04BD01',
        'Other antidepressant': 'N06AX',
    },
    DISSOCIATIVES: {
        'Dissociative anesthetic': 'N01AX03 N01AX14 N06AX27',
        'NMDA receptor comparator': 'N01AX13 N01AX15 R05DA09 N04BB01 N06DX01 C04AX28',
    },
    AUTONOMIC: {
        'Antimuscarinic or related antispasmodic': 'A02BX03 A03AA A03AB A03AC A03BA A03BB A03AX14',
        'Sympathetic agonist or related cardiovascular agent': 'C01CA C04AA B02BC05 A03AX10 C01CX07 C05AX06',
        'Central or peripheral sympatholytic': 'C02AA C02AB C02AC C02CC M03BX02 N07BC04 N05CM18 N02CX02',
        'Ganglionic blocker': 'C02B',
        'Alpha adrenoceptor antagonist': 'C02CA C04AB C04AX02 C04AX10 C04AX30 G04BE04 G04BE06 G04CA V03AB36 C04AE02',
        'Beta blocker': 'C07A S01ED',
        'Sweat gland anticholinergic': 'D11AA',
        'Bladder antimuscarinic or beta agonist': 'G04BD',
        'Neuromuscular blocker': 'M03AA M03AB M03AC',
        'Central anticholinergic': 'N04A M03BX03',
        'Cholinesterase modulation': 'N06DA N07AA V03AB04 V03AB13 V03AB19 A03FA07 A03FA10',
        'Cholinergic agonist or modulator': 'N07AB N07AX N07BA',
        'Nasal or ocular sympathomimetic': 'R01AA R01BA S01GA S01FB D11AX21 D11AX27',
        'Airway anticholinergic': 'R03BB R01AX03',
        'Bronchodilator or uterine relaxant': 'G02CA R03AA R03AB R03AC R03CA R03CB R03CC',
        'Ocular adrenergic agent': 'S01EA',
        'Ocular cholinergic agent': 'S01EB',
        'Ocular antimuscarinic': 'S01FA A04AD01',
    },
}
EXCLUSIONS = {
    'A07DA02': 'Opium represents a mixture of alkaloids.',
    'N02AA02': 'Opium represents a mixture of alkaloids.',
    'N02AA10': 'Papaveretum represents a mixture of alkaloids.',
    'C02AA04': 'Whole-root preparation.',
    'R03BB03': 'Plant preparation.',
    'A03BA04': 'Total alkaloid fraction.',
    'N05CM09': 'Botanical preparation.',
    'N05CM11': 'A family of salts with no single chemical identity.',
    'N05BX05': 'Botanical oil.',
    'N06AX25': 'Botanical preparation.',
    'N05CC04': 'Molecular complex of chloral hydrate and antipyrine.',
    'N03AA04': 'Two pharmacologically active components.',
    'R07AB06': 'Two pharmacologically active components.',
    'N06BA09': 'Non-stimulant ADHD medicine.',
}
# Use a stable atlas identity across alternative INN / USAN spellings.
# Explicit stereoisomers and unresolved stereochemistry remain separate.
NAMES = {
    'amfetamine': 'amphetamine',
    'dexamfetamine': 'dextroamphetamine',
    'metamfetamine': 'methamphetamine',
    'salbutamol': 'albuterol',
    'isoprenaline': 'isoproterenol',
    'glycopyrronium bromide': 'glycopyrronium',
    'methyldopa (levorotatory)': 'methyldopa',
    'methyldopa (racemic)': 'racemic methyldopa',
    'orphenadrine (chloride)': 'orphenadrine',
    'potassium clorazepate': 'clorazepate',
    'ipratropium bromide': 'ipratropium',
    'methylnaltrexone bromide': 'methylnaltrexone',
    'iproniazide': 'iproniazid',
    'dicycloverine': 'dicyclomine',
    'pethidine': 'meperidine',
    'cytisinicline': 'cytisine',
    'methylphenobarbital': 'mephobarbital',
    'suxamethonium': 'succinylcholine',
    'amfepramone': 'diethylpropion',
    'oxitriptan': '5-hydroxytryptophan',
}
ALIASES = {
    'glycopyrronium': ['glycopyrrolate'],
    'butylscopolamine': ['hyoscine butylbromide', 'scopolamine butylbromide'],
    'methyldopa': ['L-methyldopa'],
    'racemic methyldopa': ['DL-methyldopa'],
    'oxedrine': ['synephrine'],
    'benzatropine': ['benztropine'],
    'tetryzoline': ['tetrahydrozoline'],
    'levacetylmethadol': ['LAAM', 'levomethadyl acetate'],
    'dosulepin': ['dothiepin'],
    'scopolamine': ['hyoscine'],
    'pentetrazol': ['pentylenetetrazol'],
    'orciprenaline': ['metaproterenol'],
    'profenamine': ['ethopropazine'],
    'ecothiopate': ['echothiophate'],
    'clomethiazole': ['chlormethiazole'],
    'bromisoval': ['bromovalerylurea'],
    'dimethyltubocurarine': ['dimethyltubocurarinium', 'metocurine'],
    'methantheline': ['methanthelinium'],
    'methylscopolamine': ['methscopolamine'],
    'alimemazine': ['trimeprazine'],
    'theobromine': ['3,7-dimethylxanthine'],
    '5-hydroxytryptophan': ['5-HTP', 'L-5-hydroxytryptophan'],
    'cathine': ['norpseudoephedrine'],
}


# ATC classification is organized by therapeutic use and does not prove that
# two substances share the same mechanism or the same effect in people.
COMPARATORS = {
    'tofisopam': 'Atypical anxiolytic comparator',
    'buspirone': 'Anxiolytic comparator',
    'fabomotizole': 'Anxiolytic comparator',
    'mebeverine': 'Gastrointestinal antispasmodic comparator',
    'tiropramide': 'Gastrointestinal antispasmodic comparator',
    'nicofetamide': 'Gastrointestinal antispasmodic comparator',
    'flavoxate': 'Bladder antispasmodic comparator',
    'meladrazine': 'Bladder antispasmodic comparator',
    'fenoldopam': 'Dopamine receptor agonist comparator',
    'etoperidone': 'Serotonergic antidepressant',
    'xenon': 'Inhaled anesthetic and NMDA receptor comparator',
    'ifenprodil': 'NMDA receptor comparator',
    'propentofylline': 'Xanthine comparator',
    'theobromine': 'Xanthine comparator',
    'tryptophan': 'Serotonin precursor',
    '5-hydroxytryptophan': 'Serotonin precursor',
    'choline-alfoscerate': 'Choline precursor',
    'sibutramine': 'Monoamine reuptake inhibitor comparator',
    'acetylglycinamide-chloral-hydrate': 'Chloral derivative',
}


def compile_roster(rows):
    selected = {}
    excluded = {}
    for code, raw in rows.items():
        groups = {}
        for collection, classes in GROUPS.items():
            for subclass, prefixes in classes.items():
                if code.startswith(tuple(prefixes.split())):
                    groups[collection] = subclass
        if not groups:
            continue
        name = NAMES.get(raw, raw)
        is_mixed = 'combination' in raw or ' and ' in raw or code[:5] in ('N02AG', 'N02AJ')
        if code in EXCLUSIONS or is_mixed:
            excluded[code] = EXCLUSIONS.get(code, 'Combination product')
            continue
        identifier = re.sub('[^a-z0-9]+', '-', name.lower()).strip('-')
        if identifier not in selected:
            selected[identifier] = {
                'id': identifier,
                'name': name[0].upper() + name[1:],
                'aliases': ALIASES.get(name, []).copy(),
                'collections': [],
                'atc': [],
                'subclass': COMPARATORS.get(identifier, next(iter(groups.values()))),
            }
        item = selected[identifier]
        if item['name'].lower() != name.lower():
            raise ValueError(f'Unreviewed ATC identity collision for {name}')
        if raw != name and raw not in item['aliases']:
            item['aliases'].append(raw)
        for group in groups:
            if group not in item['collections']:
                item['collections'].append(group)
        item['atc'].append(code)
    return sorted(selected.values(), key=lambda x: x['id']), excluded


if __name__ == '__main__':
    rows = index(PREFIXES)
    print('Inspected', len(rows), 'codes')
    roster, excluded = compile_roster(rows)
    print('Reconciled', len(roster), 'ingredients and excluded', len(excluded), 'codes')
    print(collections.Counter(c for r in roster for c in r['collections']))
    (WORK / 'atc.json').write_text(json.dumps(roster, indent=2, ensure_ascii=False) + '\n')
    (WORK / 'atc-exclusions.json').write_text(json.dumps(excluded, indent=2) + '\n')
