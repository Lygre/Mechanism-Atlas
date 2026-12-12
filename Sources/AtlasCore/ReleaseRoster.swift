import Foundation
import CryptoKit

/// The release specification is independent of the content being checked. This catches
/// accidental deletions even when the corresponding collection or catalog row also vanished.
public enum ReleaseRoster {
    private static let teachingRosters = [
        "Opioids": "morphine codeine diamorphine hydromorphone oxycodone fentanyl remifentanil methadone buprenorphine tramadol tapentadol loperamide naloxone naltrexone damgo",
        "Sedatives": "diazepam midazolam lorazepam temazepam zolpidem eszopiclone phenobarbital propofol etomidate dexmedetomidine sodium-oxybate suvorexant ramelteon flumazenil",
        "Stimulants": "amphetamine dextroamphetamine lisdexamfetamine methamphetamine methylphenidate dexmethylphenidate cocaine modafinil armodafinil solriamfetol caffeine nicotine cathinone methcathinone",
        "Antidepressants": "fluoxetine sertraline escitalopram paroxetine venlafaxine duloxetine bupropion mirtazapine trazodone amitriptyline nortriptyline phenelzine tranylcypromine vortioxetine esketamine",
        "Dissociatives": "ketamine esketamine arketamine phencyclidine dextromethorphan dextrorphan nitrous-oxide methoxetamine diphenidine methoxphenidine 3-meo-pcp dizocilpine",
        "Autonomic Drugs": "metoprolol propranolol epinephrine norepinephrine isoproterenol phenylephrine albuterol clonidine dexmedetomidine prazosin phenoxybenzamine atropine ipratropium pilocarpine bethanechol neostigmine nicotine ici-118551"
    ]
    private static let clinicalBetaBlockers = "acebutolol alprenolol amosulalol arotinolol atenolol befunolol betaxolol bevantolol bisoprolol bopindolol bucumolol bufetolol bufuralol bunitrolol bunolol bupranolol butidrine butofilolol carazolol carteolol carvedilol celiprolol cloranolol dilevalol epanolol esmolol indenolol labetalol landiolol levobetaxolol levobunolol levomoprolol mepindolol metipranolol metoprolol nadolol nebivolol nifenalol nipradilol oxprenolol penbutolol pindolol practolol pronethalol propranolol proxodolol s-atenolol s-metoprolol sotalol talinolol tertatolol tilisolol timolol toliprolol"

    public static func verify(atlas: Atlas, audit: CatalogAudit) throws {
        guard Set(atlas.edition.collections.map(\.name)) == Set(teachingRosters.keys) else {
            throw AtlasError("The atlas requires all six teaching collections.")
        }
        for (collection, roster) in teachingRosters {
            let expected = Set(roster.split(separator: " ").map(String.init))
            let actual = Set(atlas.search("", in: collection).map(\.id))
            let missing = expected.subtracting(actual)
            guard missing.isEmpty else {
                throw AtlasError("Missing from \(collection): \(missing.sorted().joined(separator: ", "))")
            }
        }
        let included = Set(audit.candidates.filter { $0.disposition == .included }.map(\.id))
        let missing = Set(clinicalBetaBlockers.split(separator: " ").map(String.init)).subtracting(included)
        guard missing.isEmpty else {
            throw AtlasError("Missing reviewed beta-blocker decisions: \(missing.sorted().joined(separator: ", "))")
        }
        // Independently pin every class membership and each ATC-to-ingredient
        // assignment. Counts alone cannot detect a swapped or mismerged molecule.
        if atlas.edition.version == "1.2" {
            let rows = atlas.drugs.values.flatMap { drug in
                (drug.collections + (drug.listing?.atc ?? [])).map { $0 + "/" + drug.id }
            }
            let payload = Data(rows.sorted().joined(separator: "\n").utf8)
            let digest = SHA256.hash(data: payload).map { String(format: "%02x", $0) }.joined()
            guard digest == "916046696bfe265d69ea104140f848e4835e5630cd2127f6f961dcfe004a2af6",
                  atlas.edition.collections.allSatisfy({ group in
                      group.required == atlas.search("", in: group.name).map(\.id).sorted()
                  }) else {
                throw AtlasError("The reviewed 1.2 class roster or ingredient codes have changed.")
            }
        }
    }
}
