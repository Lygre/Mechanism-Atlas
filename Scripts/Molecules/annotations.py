"""Map the reference drawing onto the *deposited* atom order, before Kekulé rendering.

Patterns match overlapping structural features. They describe the displayed chemical
graph, including its formal charge, and cannot establish biological activity. Reference
materials: RDKit Book, Aromaticity and SMARTS support, IUPAC Gold Book P04554,
OpenStax Organic Chemistry, chapters 3, 4, 15, 17–22, 24 and 26. Drug-specific
notes have separate source pins.
"""
import hashlib
import json
from pathlib import Path

from rdkit import Chem


def correspondence(reference, spatial):
    """Return reference -> model indices. Symmetric atoms need one consistent map.
    The direction matters: a source with incomplete stereo may have a single-isomer
    model. A specified source stereocenter must survive the match.
    """
    mapping = spatial.GetSubstructMatch(reference, useChirality=True)
    if (len(mapping) != reference.GetNumAtoms() or set(mapping) != set(range(spatial.GetNumAtoms()))
            or reference.GetNumBonds() != spatial.GetNumBonds()):
        raise ValueError("Expected a bijective match of the reference and spatial graphs.")
    for atom in reference.GetAtoms():
        partner = spatial.GetAtomWithIdx(mapping[atom.GetIdx()])
        if (atom.GetAtomicNum(), atom.GetFormalCharge(), atom.GetIsotope()) != (
                partner.GetAtomicNum(), partner.GetFormalCharge(), partner.GetIsotope()):
            raise ValueError("Mapped element, charge or isotope differs.")
    for bond in reference.GetBonds():
        other = spatial.GetBondBetweenAtoms(mapping[bond.GetBeginAtomIdx()], mapping[bond.GetEndAtomIdx()])
        if other is None or other.GetBondType() != bond.GetBondType():
            raise ValueError("Mapped bond differs.")
    return mapping


# A glossary is shared by all 990 models. Explicit query bonds determine the highlight.
# Recursive SMARTS conditions (inside $()) test context without adding extra atoms.
GLOSSARY = {}
PATTERNS = []


def define(key, kind, title, explanation):
    definition = dict(kind=kind, title=title, explanation=explanation)
    if GLOSSARY.setdefault(key, definition) != definition:
        raise ValueError("Inconsistent glossary entry " + key)
    return key


def pattern(key, smarts, title, explanation, kind="function"):
    query = Chem.MolFromSmarts(smarts)
    if query is None:
        raise ValueError("Invalid SMARTS: " + smarts)
    define(key, kind, title, explanation)
    PATTERNS.append((key, query))


def scaffold(key, smarts, title, explanation):
    pattern(key, smarts, title, explanation, "scaffold")


pattern("alcohol", "[C;X4]-[O;H1;+0]", "Alcohol",
        "The hydroxyl group sits on a saturated carbon. Its O–H bond can donate a hydrogen bond and the oxygen has lone pairs.")
pattern("enol", "[OH]-C=C", "Enol",
        "The hydroxyl group sits on one end of a carbon–carbon double bond. A lone pair on oxygen can donate electron density into the π system.")
pattern("phenol", "c-[O;H1;+0]", "Phenol",
        "The hydroxyl group sits directly on an aromatic carbon. The ring can stabilize the negative charge formed on loss of a proton.")
pattern("ether", "[#6;!$([#6]=[O,S,N])]-[O;X2;H0;+0]-[#6;!$([#6]=[O,S,N])]", "Ether",
        "Oxygen links two carbon groups. Its lone pairs can accept hydrogen bonds. An ether lacks the O–H bond of an alcohol.")
pattern("methoxy", "[#6;!$([#6]=[O,S,N])]-O-[CH3]", "Methoxy group",
        "One side of this ether is a methyl group. Cleavage of the O–methyl bond can uncover a hydroxyl group.")
pattern("carbonyl", "[#6]=[O]", "Carbonyl",
        "Oxygen pulls electron density away from carbon in the C=O bond. The neighboring atoms determine how this carbonyl reacts.")
pattern("ketone", "[#6]-[C](=[O])-[#6]", "Ketone",
        "Two carbons flank the carbonyl carbon. The polar C=O bond can accept hydrogen bonds at oxygen.")
pattern("aldehyde", "[#6]-[CH]=[O]", "Aldehyde",
        "A hydrogen and a carbon group are attached to this carbonyl carbon. Aldehydes can undergo oxidation to carboxylic acids.")
pattern("acid", "[C;$(C-[#6]),$(C[H]),H1](=O)-[OH]", "Carboxylic acid",
        "The hydroxyl and carbonyl share a carbon. After loss of a proton the resulting carboxylate spreads its charge over both oxygens.")
pattern("carboxylate", "[C;$(C-[#6]),H1](=O)-[O-]", "Carboxylate",
        "The two oxygens share negative charge by resonance. A single drawing places the formal charge on one oxygen.")
pattern("ester", "[C;$(C-[#6]),H1](=O)-[O;H0]-[#6;!$([#6]=O)]", "Carboxylic ester",
        "An oxygen connects an acyl group to a carbon substituent. Hydrolysis can produce an acid and an alcohol or phenol.")
pattern("methylEster", "[C;$(C-[#6]),H1](=O)-O-[CH3]", "Methyl ester",
        "The ester oxygen carries a methyl group. Hydrolysis can release methanol and expose a carboxylic acid.")
pattern("propanoate", "[C;$(C-CCN)](=O)-O-[CH3]", "Side-chain methyl ester",
        "This methyl ester belongs to a side chain. Two saturated carbons connect its carbonyl carbon to a nitrogen.")
pattern("xanthineN3", "[CH3]-[n;$(n1c(=O)nc(=O)c2c1ncn2)]", "Xanthine N3 methyl",
        "N3 is the ring nitrogen between the carbonyl at C2 and the ring junction at C4. The number refers to standard purine numbering.")
pattern("amide", "[C;$(C-[#6]),H1](=O)-[N;X3]", "Amide",
        "The nitrogen lone pair can delocalize toward the carbonyl. This restricts rotation about C–N and reduces the basicity of nitrogen.")
pattern("peptide", "[C;X4;$(C-N)]-C(=O)-[N;X3]-[C;X4;$(C-C=O),$(C-[CH2]-[OH])]", "Peptide-like amide",
        "This segment has the Cα–C(=O)–N–Cα connectivity of a peptide bond. Partial double-bond character favors a planar amide.")
pattern("carbamate", "[N;X3]-C(=O)-[O;H0]-[#6]", "Carbamate",
        "A nitrogen and an ester oxygen share one carbonyl carbon. Both can participate in resonance with that carbonyl.")
pattern("urea", "[N;X3]-C(=O)-[N;X3]", "Urea unit",
        "Two nitrogens flank one carbonyl. Delocalization of their lone pairs into the carbonyl influences rotation and basicity.")
pattern("imide", "[#6](=O)-[#7]-[#6](=O)", "Imide unit",
        "A nitrogen lies between two carbonyl groups. Both carbonyls can stabilize charge after loss of a proton from an N–H group.")
pattern("imine", "[C]=[N;X2]", "Imine",
        "The C=N double bond restricts rotation. Nitrogen has a lone pair available for protonation in a neutral imine.")
pattern("nitrile", "[C]#[N]", "Nitrile",
        "A carbon–nitrogen triple bond forms a narrow, strongly polar group with a linear carbon center.")
pattern("amidine", "[C](=[N])-[N]", "Amidine unit",
        "Two nitrogens share a carbon center. Delocalization can stabilize positive charge when this unit gains a proton.")
pattern("guanidine", "[N]-[C](=[N])-[N]", "Guanidine unit",
        "Three nitrogens surround the same carbon. A protonated guanidinium group spreads positive charge over the nitrogens.")
pattern("nitro", "[N+;$([N+]-[#6])](=O)-[O-]", "Nitro group",
        "The charge-separated drawing represents resonance between the two N–O bonds. This group withdraws electron density.")
pattern("nitrate", "[O;X2]-[N+](=O)-[O-]", "Nitrate ester",
        "An oxygen links an organic group to the nitrate unit. Nitrogen is formally positive and the terminal oxygens share negative charge.")
pattern("nitrousOxide", "[N-]=[N+]=O", "Linear N₂O",
        "The three atoms form one linear molecule. The formal charges and bond orders here represent one resonance contributor.")

# Exclude acylated and sulfonylated nitrogens from ordinary amine classes.
for count, qualifier, hydrogens in [(1, "primary", 2), (2, "secondary", 1), (3, "tertiary", 0)]:
    branches = "(-[#6])" * count
    definition = f"This neutral nitrogen has {count} carbon " + ("neighbor" if count == 1 else "neighbors")
    definition += " and a lone pair. Its surroundings influence how readily it accepts a proton."
    pattern(qualifier + "Amine", f"[N;X3;H{hydrogens};+0;!$(N-[#6,S,P]=[O,S,N])]{branches}",
            qualifier.capitalize() + " amine", definition)
pattern("ammonium", "[N+;X4;H0](-[#6])(-[#6])(-[#6])-[#6]", "Quaternary ammonium",
        "Four organic groups surround this nitrogen. The formal positive charge stays on the nitrogen without an N–H proton to lose.")
pattern("protonated", "[N+;X4;!H0]", "Protonated nitrogen",
        "This tetravalent nitrogen bears a formal positive charge and at least one hydrogen. Protonation can change with the surroundings.")
pattern("aniline", "c-[N;X3;+0;!$(N-[#6,S,P]=[O,S,N])]", "Arylamine",
        "Nitrogen attaches directly to an aromatic carbon. The lone pair can delocalize into the ring, affecting basicity.")
pattern("hydrazine", "[N;X3]-[N;X3]", "Hydrazine unit",
        "Two trivalent nitrogens share a single bond. Substituents on each nitrogen affect the availability of the two lone pairs.")
pattern("alkene", "C=C", "Carbon–carbon double bond",
        "The π bond restricts rotation. Each alkene carbon has a locally planar arrangement of bonds.")
pattern("alkyne", "C#C", "Carbon–carbon triple bond",
        "Two π bonds and one σ bond join the carbons. Each triple-bonded carbon has a linear arrangement of bonds.")
pattern("halogen", "[#6]-[F,Cl,Br,I]", "Carbon–halogen bond",
        "A halogen is bonded directly to carbon. The element and the carbon’s bonding environment both influence polarity and reactivity.")
pattern("trifluoromethyl", "[#6]-[C](F)(F)F", "Trifluoromethyl group",
        "Three fluorines pull electron density through the bonds of this –CF₃ substituent.")
pattern("thioether", "[#6;!$([#6]=O)]-[S;X2]-[#6;!$([#6]=O)]", "Thioether",
        "Sulfur links two carbon groups. Oxidation at this sulfur can produce a sulfoxide and then a sulfone.")
pattern("thiocarbonyl", "[#6]=S", "Thiocarbonyl",
        "A C=S double bond replaces the oxygen of a carbonyl with a larger, more polarizable sulfur atom.")
pattern("sulfoxide", "[#6]-S(=O)-[#6]", "Sulfoxide",
        "Sulfur carries oxygen and two carbon substituents. Different carbon substituents can make the pyramidal sulfur stereogenic.")
pattern("sulfone", "[#6]-S(=O)(=O)-[#6]", "Sulfone",
        "Two oxygens and two carbon substituents surround sulfur. The sulfonyl unit is strongly polar.")
pattern("sulfonamide", "N-S(=O)(=O)-[#6]", "Sulfonamide",
        "Nitrogen attaches directly to a sulfonyl group. The electron-withdrawing group lowers nitrogen basicity.")
pattern("sulfate", "O-S(=O)(=O)-O", "Sulfate unit",
        "Four oxygen atoms surround sulfur. Substitution and protonation determine the formal charge on this unit.")
pattern("methylSulfate", "[CH3]-O-S(=O)(=O)-O", "Methyl sulfate unit",
        "A methyl group attaches through oxygen to sulfate. This C–O–S linkage distinguishes it from a sulfonate with a direct C–S bond.")
pattern("phosphoryl", "P=O", "Phosphoryl unit",
        "The phosphorus–oxygen bond shown as P=O is highly polarized. Inspect the other bonds to identify the phosphorus derivative.")
pattern("phosphinicAcid", "[#6]-P(=O)(-[OH])-[#6]", "Phosphinic acid",
        "Two carbon substituents bind directly to phosphorus. The hydroxyl group can lose a proton to give a phosphinate ion.")
pattern("phosphate", "O-P(=O)(-O)-O", "Phosphate unit",
        "Four oxygen atoms surround phosphorus. Unesterified oxygen sites can carry negative charge depending on protonation.")
pattern("counterion", "[Na+,Cl-,Br-,I-;D0]", "Counterion",
        "This ion is a separate component of the depicted salt. Its position relative to the organic component is schematic.")

pattern("hydrochloride", "[Cl;H1;D0]", "Hydrogen chloride component",
        "The drawing represents this hydrochloride component separately as HCl. The geometry does not specify where a proton resides in solution.")
pattern("hydroxylamine", "[N;X3]-[OH]", "N–OH group",
        "The hydroxyl group is attached directly to nitrogen. Its local environment differs from an alcohol on a carbon chain.")
pattern("amineOxide", "[N+;X4]-[O-]", "Amine oxide",
        "Nitrogen and oxygen carry opposite formal charges in this strongly polar N–O bond.")
pattern("nitrone", "[C]=[N+]-[O-]", "Imine N-oxide",
        "A charge-separated N–O bond is conjugated with a C=N bond. Resonance distributes charge over the unit.")
pattern("oxime", "[C]=[N]-[O]", "Oxime skeleton",
        "A C=N bond connects to oxygen through nitrogen. Oxygen can carry hydrogen in an oxime or carbon in an oxime ether.")
pattern("azo", "[N]=[N]", "Nitrogen–nitrogen double bond",
        "A double bond joins two nitrogens. The π component restricts rotation between the two ends.")
pattern("hydrazone", "[C]=[N]-[N]", "Hydrazone skeleton",
        "The C=N–N unit permits delocalization of electron density across the linked nitrogens.")
pattern("imidate", "[N]=C(-O-[#6])", "Imidate unit",
        "Carbon forms a double bond to nitrogen and a single bond to an ether oxygen in this unit.")
pattern("sulfamide", "N-S(=O)(=O)-N", "Sulfamide unit",
        "Two nitrogen atoms are directly attached to one electron-withdrawing sulfonyl group.")
pattern("phosphorus", "[P](=O)(-[O,S])(-[O,S])-[F,O,S,#6]", "Organophosphorus unit",
        "The central phosphorus bonds to several heteroatoms. Inspect each neighbor to distinguish the substituents and their bond orders.")
pattern("disulfide", "S-S", "Disulfide",
        "Two sulfur atoms share a single bond. Reduction of a disulfide can yield two thiol groups.")
pattern("methyl", "[CH3]-[#6]", "Methyl substituent",
        "This carbon has three hydrogens and a single bond to another carbon. It forms a small, largely nonpolar end group.", "substituent")
pattern("nMethyl", "[CH3]-[#7]", "N-methyl group",
        "A methyl carbon is attached directly to nitrogen. This substituent occupies a position that could otherwise carry hydrogen.", "substituent")
pattern("tertButyl", "[C;X4](-[CH3])(-[CH3])(-[CH3])", "tert-Butyl group",
        "Three methyl groups branch from a single carbon, creating a bulky substituent.", "substituent")

scaffold("phenethylamine", "c1ccccc1-[C;X4;R0]-[C;X4;R0]-[N;X3,X4;!$(N-C=O)]", "Phenethylamine skeleton",
         "A two-carbon saturated segment connects a benzene ring to nitrogen. Additional groups may modify the side chain or the nitrogen.")
scaffold("amphetamine", "c1ccccc1-[CH2]-[CH]([CH3])-[N;X3,X4]", "α-Methylphenethylamine skeleton",
         "A methyl substituent branches from the side-chain carbon next to nitrogen. That carbon is a stereocenter in this skeleton.")
scaffold("arylethanolamine", "c1ccccc1-[C;X4]([OH])-[C;X4]-[N;X3,X4]", "Phenylethanolamine skeleton",
         "The carbon bearing the hydroxyl group sits next to the aromatic ring. A second carbon links that center to nitrogen.")
scaffold("aryloxypropanolamine", "c1ccccc1-O-[CH2]-[CH]([OH])-[CH2]-[N;X3,X4]", "Aryloxypropanolamine",
         "An aryl ether joins a three-carbon chain. Its middle carbon bears a hydroxyl group and the terminal carbon binds nitrogen.")
scaffold("saligenin", "[OH]-c1ccccc1-[CH2]-[OH]", "Saligenin skeleton",
         "A phenolic hydroxyl and a hydroxymethyl substituent sit at adjacent positions on a benzene ring.")
scaffold("catechol", "[OH]-c1ccccc1-[OH]", "Catechol",
         "Adjacent phenolic hydroxyl groups form this aromatic diol. Both sites participate in hydrogen bonding.")
scaffold("arylcyclohexylamine", "c1ccccc1-[C;X4]2([N;X3,X4])~[#6]~[#6]~[#6]~[#6]~[#6]~2",
         "Arylcyclohexylamine skeleton",
         "A carbon of the six-membered ring bears both an aromatic group and nitrogen. The ring can also carry other functional groups.")
scaffold("morphinan", "N1CCC23c4c(cccc4)CC1C2~C~C~C~C~3", "Morphinan skeleton",
         "Four connected rings include an aromatic ring and a nitrogen-containing bridge. Extra substituents and bridges distinguish derivatives.")
scaffold("anilidopiperidine", "c1ccccc1-N(C(=O)-[#6])-C2CCNCC2", "4-Anilidopiperidine",
         "An amide nitrogen carries a phenyl ring and binds the carbon opposite the nitrogen of a piperidine ring.")
scaffold("tropane", "N1C2CCC1CCC2", "Tropane skeleton",
         "A nitrogen bridge joins two positions of a seven-carbon ring, producing a rigid bicyclic framework.")
scaffold("benzodiazepine", "c1ccc2c(c1)~[#7]~[#6]~[#6]~[#7]~[#6]~2", "1,4-Benzodiazepine",
         "A benzene ring shares a bond with a seven-membered ring containing two nitrogens in a 1,4 arrangement.")
scaffold("barbiturate", "O=C1NC(=O)NC(=O)C1", "Barbituric acid skeleton",
         "This six-membered ring contains two nitrogens and three carbonyl groups. Substituents can attach at the remaining carbon.")
scaffold("xanthine", "n1c(=O)c2c(ncn2)nc1=O", "Xanthine skeleton",
         "A five-membered ring and a six-membered ring share a bond. Four ring nitrogens and two carbonyl groups characterize this purine derivative.")
scaffold("indole", "c1ccc2[nH0,nH]ccc2c1", "Indole",
         "A benzene ring shares a bond with a pyrrole ring. The pyrrole nitrogen contributes a lone pair to the aromatic system.")
scaffold("naphthalene", "c1ccc2ccccc2c1", "Naphthalene",
         "Two fused six-membered rings share ten aromatic carbons. The π electrons extend across the shared edge.")
scaffold("benzodioxole", "c1ccc2OCOc2c1", "Benzodioxole",
         "An O–CH₂–O bridge joins adjacent aromatic carbons, creating a fused five-membered ring.")
scaffold("quinoline", "c1ccc2ncccc2c1", "Quinoline",
         "A benzene ring shares an edge with a pyridine ring. The pyridine-like nitrogen has a lone pair outside the aromatic π system.")
scaffold("isoquinoline", "c1ccc2cnccc2c1", "Isoquinoline",
         "The nitrogen sits one carbon away from a fusion point in this benzene–pyridine framework.")
scaffold("phenothiazine", "c1ccc2Nc3ccccc3Sc2c1", "Phenothiazine",
         "Two benzene rings fuse to a central six-membered ring with sulfur opposite nitrogen.")


# These names describe the ring skeleton, including when it carries substituents.
# Match both orientations at every start atom, accounting for adjacent heteroatoms.
def cycle_code(sequence):
    return min(s[i:] + s[:i] for s in (sequence, sequence[::-1]) for i in range(len(s)))


RINGS = {}


def ring_name(key, skeleton, title, explanation):
    RINGS[cycle_code(skeleton)] = define(key, "ring", title, explanation)


ring_name("benzene", "cccccc", "Benzene ring",
          "Six aromatic carbon atoms share a delocalized π system. Alternating single and double bonds are one way to draw it.")
ring_name("pyridine", "nccccc", "Pyridine ring",
          "One nitrogen replaces a carbon in an aromatic six-membered ring. A neutral pyridine nitrogen has a lone pair outside the π system.")
ring_name("pyrimidine", "ncnccc", "Pyrimidine ring",
          "Two nitrogen atoms occupy the 1 and 3 positions of this six-membered aromatic skeleton.")
ring_name("pyridazine", "nncccc", "Pyridazine ring",
          "Two nitrogen atoms sit next to one another in a six-membered aromatic ring.")
ring_name("pyrazine", "nccncc", "Pyrazine ring",
          "Two nitrogen atoms sit opposite one another in a six-membered aromatic ring.")
ring_name("pyrrole", "ncccc", "Pyrrole ring",
          "One nitrogen and four carbons form a five-membered aromatic ring. Pyrrole nitrogen contributes two π electrons.")
ring_name("imidazole", "ncncc", "Imidazole ring",
          "A five-membered aromatic ring has nitrogen atoms in positions 1 and 3. Substitution and protonation affect their hydrogen bonding.")
ring_name("pyrazole", "nnccc", "Pyrazole ring",
          "Two nitrogen atoms are neighbors in this five-membered aromatic ring.")
ring_name("triazole124", "nncnc", "1,2,4-Triazole ring",
          "Three nitrogens share a five-membered aromatic ring. Two are directly bonded to one another.")
ring_name("triazole123", "nnncc", "1,2,3-Triazole ring",
          "Three adjacent nitrogen atoms form part of this five-membered aromatic ring.")
ring_name("furan", "occcc", "Furan ring",
          "One oxygen lone pair contributes two electrons to the aromatic π system of this five-membered ring.")
ring_name("thiophene", "scccc", "Thiophene ring",
          "One sulfur lone pair participates in the aromatic π system of this five-membered ring.")
ring_name("thiazole", "scncc", "Thiazole ring",
          "Sulfur and nitrogen share this five-membered aromatic ring, separated by one carbon.")
ring_name("oxazole", "ocncc", "Oxazole ring",
          "Oxygen and nitrogen share this five-membered aromatic ring, separated by one carbon.")
ring_name("isoxazole", "onccc", "Isoxazole ring",
          "Oxygen and nitrogen occupy adjacent positions in this five-membered aromatic ring.")
ring_name("piperidine", "NCCCCC", "Piperidine ring",
          "One nitrogen and five carbons make up this six-membered skeleton. A chair-like shape can reduce torsional strain.")
ring_name("pyrrolidine", "NCCCC", "Pyrrolidine ring",
          "One nitrogen and four carbons form this five-membered skeleton. The ring can pucker to reduce eclipsing interactions.")
ring_name("morpholine", "OCCNCC", "Morpholine ring",
          "Oxygen and nitrogen occupy opposite positions in a six-membered ring. Both heteroatoms affect its polarity.")
ring_name("piperazine", "NCCNCC", "Piperazine ring",
          "Two nitrogen atoms lie opposite each other in a six-membered ring. Substituents influence their individual basicity.")
ring_name("epoxide", "OCC", "Epoxide",
          "An oxygen and two carbons form a three-membered ring. Small bond angles create ring strain.")
ring_name("oxolane", "OCCCC", "Tetrahydrofuran ring",
          "An oxygen and four carbon atoms form a five-membered cyclic ether skeleton.")
ring_name("cyclopropane", "CCC", "Cyclopropane ring",
          "The three carbon atoms must fit unusually small bond angles. This geometry creates substantial ring strain.")
ring_name("cyclobutane", "CCCC", "Cyclobutane ring",
          "This four-carbon ring can pucker to reduce eclipsing interactions while retaining angle strain.")
ring_name("cyclopentane", "CCCCC", "Cyclopentane ring",
          "This five-carbon skeleton can adopt puckered shapes that reduce torsional strain.")
ring_name("cyclohexane", "CCCCCC", "Cyclohexane ring",
          "The six carbons of a saturated ring can form a chair with approximately tetrahedral bond angles.")


def ring_key(mol, path, bonds):
    atoms = [mol.GetAtomWithIdx(i) for i in path]
    aromatic = all(b.GetIsAromatic() for b in bonds)
    saturated = all(atom.GetHybridization() == Chem.HybridizationType.SP3 for atom in atoms)
    if aromatic or saturated:
        code = "".join(atom.GetSymbol() for atom in atoms)
        key = RINGS.get(cycle_code(code.lower() if aromatic else code))
        if key:
            return key
    nature = "aromatic" if aromatic else "nonaromatic"
    skeleton = "heterocycle" if any(atom.GetAtomicNum() != 6 for atom in atoms) else "carbocycle"
    size = len(path)
    detail = ("Its atoms participate in a delocalized π system." if aromatic else
              "Closing a chain into a ring restricts bond rotations and the shapes available to it.")
    detail += (" At least one ring atom is an element other than carbon." if skeleton == "heterocycle"
               else " Every atom of this ring is carbon.")
    return define(f"{nature}-{skeleton}-{size}", "ring", f"{size}-membered {nature} {skeleton}", detail)


define("fused", "system", "Fused ring system",
       "Adjacent rings share an edge. The atoms along the common edge belong to more than one ring.")
define("bridged", "system", "Bridged ring system",
       "Rings share a path containing more than one bond. Multiple paths between bridgeheads constrain this three-dimensional framework.")
define("spiro", "system", "Spiro ring system",
       "Two rings meet at one shared atom. They share no bond at the spiro junction.")


def feature(key, atoms, bonds):
    return dict(key=key, atoms=sorted(atoms), bonds=sorted(b.GetIdx() for b in bonds))


def join_rings(rings, spiro=False):
    # First collapse each fused or bridged block. Otherwise non-adjacent rings
    # in the same polycycle can appear to form a spiro junction (e.g. morphine).
    remaining = set(range(len(rings)))
    while remaining:
        cluster = {min(remaining)}
        remaining -= cluster
        bridged = False
        while True:
            neighbors = set()
            for i in cluster:
                for j in remaining:
                    common = set(rings[i]["atoms"]) & set(rings[j]["atoms"])
                    linked = len(common) == 1 if spiro else len(common) >= 2
                    if linked:
                        neighbors.add(j)
                        bridged |= len(common) > 2
            if not neighbors:
                break
            remaining -= neighbors
            cluster.update(neighbors)
        if len(cluster) == 1:
            yield rings[next(iter(cluster))]
        else:
            key = "spiro" if spiro else "bridged" if bridged else "fused"
            yield dict(key=key,
                       atoms=sorted({a for i in cluster for a in rings[i]["atoms"]}),
                       bonds=sorted({b for i in cluster for b in rings[i]["bonds"]}))


define("methylene", "fragment", "Methylene unit",
       "This –CH₂– unit has two hydrogens and joins two other atoms by single bonds. Its four bonds point in approximately tetrahedral directions.")
define("methine", "fragment", "Methine unit",
       "This saturated carbon bears one hydrogen and connects three other atoms. Follow the three bonds to see how the chain branches.")
define("quaternaryCarbon", "fragment", "Quaternary carbon",
       "This carbon bonds to four other carbons, leaving no attached hydrogen. It forms a branching point in the carbon skeleton.")


def classify(mol):
    groups = []
    for key, query in PATTERNS:
        for match in mol.GetSubstructMatches(query):
            bonds = [mol.GetBondBetweenAtoms(match[b.GetBeginAtomIdx()], match[b.GetEndAtomIdx()])
                     for b in query.GetBonds()]
            groups.append(feature(key, match, bonds))

    rings = []
    for ring in Chem.GetSymmSSSR(mol):
        path = list(ring)
        bonds = [mol.GetBondBetweenAtoms(a, b) for a, b in zip(path, path[1:] + path[:1])]
        rings.append(feature(ring_key(mol, path, bonds), path, bonds))
    groups.extend(rings)

    blocks = list(join_rings(rings))
    groups.extend(block for block in blocks if block["key"] in ("fused", "bridged"))
    groups.extend(block for block in join_rings(blocks, spiro=True) if block["key"] == "spiro")
    # Give unassigned saturated linkers their local chemical context. Suppress
    # these fallback labels wherever a more specific structure is available.
    assigned = {i for group in groups for i in group["atoms"]}
    for atom in mol.GetAtoms():
        if (atom.GetIdx() in assigned or atom.GetAtomicNum() != 6
                or atom.GetHybridization() != Chem.HybridizationType.SP3 or atom.GetFormalCharge()):
            continue
        key = {2: "methylene", 1: "methine"}.get(atom.GetTotalNumHs())
        if atom.GetDegree() == 4 and all(n.GetAtomicNum() == 6 for n in atom.GetNeighbors()):
            key = "quaternaryCarbon"
        if key:
            groups.append(feature(key, [atom.GetIdx()], []))
    return groups


NOTES = json.loads(Path(__file__).with_name("relevance.json").read_text())


def notes_for(did, groups):
    """A named feature needs one unambiguous occurrence and its own citation."""
    notes = []
    for pin in NOTES.get(did, []):
        indices = [i for i, row in enumerate(groups) if row["key"] == pin["feature"]]
        if len(indices) != 1:
            raise ValueError(f"Recheck {did} note against the molecular graph: {pin['feature']}.")
        notes.append(dict(group=indices[0], text=pin["text"], title=pin["title"],
                          locator=pin["locator"], url=pin["url"]))
    return notes


def annotation(did, key, reference, spatial, points, model_data, png):
    mapping = correspondence(reference, spatial)
    positions = [None] * len(mapping)
    for source, dest in enumerate(mapping):
        atom = spatial.GetAtomWithIdx(dest)
        x, y = points[source]
        if not (0 <= x <= 1 and 0 <= y <= 1):
            raise ValueError("Drawing position outside the depiction.")
        positions[dest] = dict(drawingIndex=source, x=round(x, 7), y=round(y, 7),
                               hydrogens=atom.GetTotalNumHs(), aromatic=atom.GetIsAromatic())
    groups = classify(spatial)
    return dict(drugID=did, inchiKey=key, modelSHA256=hashlib.sha256(model_data).hexdigest(),
                imageSHA256=hashlib.sha256(png).hexdigest(), positions=positions,
                groups=groups, notes=notes_for(did, groups))
