"""Validate deposited ligand coordinates against the atlas's stereochemical reference."""
import hashlib
import time
import urllib.request
from pathlib import Path
from urllib.error import HTTPError

from rdkit import Chem
from rdkit.Chem import AllChem, rdMolDescriptors


def cached_text(cache, name, url, download):
    path = Path(cache) / name
    missing = path.with_name(path.name + '.404')
    if not path.exists() and missing.exists():
        raise HTTPError(url, 404, 'Absent in this source snapshot', {}, None)
    if not path.exists() and download:
        path.parent.mkdir(parents=True, exist_ok=True)
        for attempt in range(3):
            try:
                with urllib.request.urlopen(url, timeout=35) as response:
                    data = response.read()
                path.write_bytes(data)
                break
            except OSError as error:
                # A missing ligand instance is a meaningful part of the search
                # snapshot. Preserve it so an offline review makes the same choice.
                if isinstance(error, HTTPError) and error.code == 404:
                    missing.touch()
                    raise
                if attempt == 2:
                    raise
                time.sleep(attempt + 1)
    return path.read_text()


def deposited_structure(pin, model_graph, cache, download):
    """Use a single experimental instance; never substitute CCD idealized coordinates.

    SDF bonds come from the wwPDB component dictionary. For a peptide deposition,
    apply bond orders from the independently verified PubChem graph. In both cases
    the measured atom positions must regenerate the expected stereo-sensitive key.
    """
    entry, chain = pin['entry'], pin['asym']
    if pin.get('peptide'):
        url = f'https://files.rcsb.org/download/{entry}.pdb'
        pdb = cached_text(cache, f'{entry}.pdb', url, download)
        # 6DDE has one coordinate model; chain D is the complete five-residue DAMGO.
        lines = [line for line in pdb.splitlines() if line.startswith(('ATOM  ', 'HETATM'))
                 and line[21] == chain and line[16] == ' ']
        residues = list(dict.fromkeys((line[22:27], line[17:20]) for line in lines))
        if [name.strip() for _, name in residues] != pin['peptide']:
            raise ValueError(f'Unexpected peptide identity in {entry}, chain {chain}')
        block = '\n'.join(lines)
        observed = Chem.MolFromPDBBlock(block, sanitize=False, removeHs=False)
        if observed is None:
            raise ValueError('Could not read peptide coordinates')
        mol = AllChem.AssignBondOrdersFromTemplate(model_graph, observed)
    else:
        url = f'https://models.rcsb.org/v1/{entry.lower()}/ligand?label_asym_id={chain}&encoding=sdf'
        sdf = cached_text(cache, f'{entry}-{chain}.sdf', url, download)
        lines = sdf.splitlines()
        if not lines or lines[0].strip() != pin['ccd'] or sdf.count('$$$$') != 1:
            raise ValueError(f'Unexpected ligand identity or multiple records in {entry}, chain {chain}')
        # ModelServer appends query timing to the SDF. Only atom positions,
        # bonds and chemical annotations belong to the checked model.
        block = '\n'.join(lines[3:lines.index('M  END') + 1])
        mol = Chem.MolFromMolBlock(sdf)
    if mol is None or not mol.GetConformer().Is3D():
        raise ValueError('The deposited coordinate file has no usable 3D geometry')
    digest = hashlib.sha256(block.encode()).hexdigest()
    if 'sha256' in pin and digest != pin['sha256']:
        raise ValueError(f'Coordinates for {entry} {chain} changed; review the deposition')

    # Stereo assignments must follow the actual atom positions. A component name,
    # a wedged bond, or an InChI match based on connectivity alone is insufficient.
    Chem.AssignStereochemistryFrom3D(mol, replaceExistingTags=True)
    key = Chem.MolToInchiKey(mol)
    if (key != pin['key'] or mol.GetNumAtoms() != model_graph.GetNumAtoms()
            or mol.GetNumBonds() != model_graph.GetNumBonds()
            or rdMolDescriptors.CalcMolFormula(mol) != rdMolDescriptors.CalcMolFormula(model_graph)
            or not mol.HasSubstructMatch(model_graph, useChirality=True)):
        raise ValueError(f'Experimental coordinates do not reproduce the reviewed identity: {entry} {chain}')
    conf = mol.GetConformer()
    for bond in mol.GetBonds():
        a = conf.GetAtomPosition(bond.GetBeginAtomIdx())
        b = conf.GetAtomPosition(bond.GetEndAtomIdx())
        if not 0.7 <= (a-b).Length() <= 3:
            raise ValueError(f'Implausible bond length in {entry} {chain}')
    return mol, digest
