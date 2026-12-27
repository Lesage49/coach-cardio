// Coach cardio - FGA - v0 - 2026-12-27
// Moteur de séance : aucune dépendance Apple, donc testable partout.
import Foundation

struct Exercice {
    let id: String, nom: String, variantes: [String], conseil: String
    var figure: String { id == "actif" ? "marche" : id }
}

struct Zones: Equatable {
    let bas: Int, haut: Int, plafond: Int
    /// Estimation : maximum = 208 - 0,7 x âge, puis réserve cardiaque. nil = pas de pilotage au pouls.
    init?(age: Int, repos: Int, traitementCardiaque: Bool) {
        guard !traitementCardiaque, (18...90).contains(age), (35...110).contains(repos) else { return nil }
        let max = 208 - 0.7 * Double(age), r = Double(repos)
        func f(_ x: Double) -> Int { Int((r + (max - r) * x).rounded()) }
        bas = f(0.40); haut = f(0.60); plafond = f(0.75)
    }
}

final class Moteur {
    enum Phase { case attente, effort, repos, fini }
    enum Fin { case normale, pouls, douleur }
    struct Etape { let ex: Exercice; let duree: Double? }

    static let base: [String: Exercice] = Dictionary(uniqueKeysWithValues: [
        Exercice(id: "marche", nom: "Marche sur place", variantes: ["Marche tranquillement, bras souples.", "Marche en levant les genoux, bras actifs.", "Monte les genoux plus vite, en restant léger."], conseil: "Tu dois pouvoir parler en faisant une phrase. Sinon, ralentis."),
        Exercice(id: "bras", nom: "Bras en ouverture", variantes: ["Lève les bras sur les côtés, à une hauteur confortable.", "Bras sur les côtés, puis vers le haut, lentement.", "Même geste, plus ample, sans creuser le dos."], conseil: "Relâche les épaules, loin des oreilles."),
        Exercice(id: "assis", nom: "Assis-debout", variantes: ["Assieds-toi sur la chaise, puis relève-toi, en t'aidant des mains.", "Descends jusqu'à effleurer la chaise, puis remonte.", "Descends en trois secondes, effleure la chaise, puis remonte."], conseil: "Genoux dans l'axe des pieds, talons au sol. Souffle en montant."),
        Exercice(id: "mur", nom: "Pompes au mur", variantes: ["Pieds proches du mur, plie peu les coudes.", "Recule les pieds, corps droit, approche la poitrine du mur.", "Recule encore les pieds et descends en trois secondes."], conseil: "Corps gainé, de la tête aux talons. Souffle en poussant."),
        Exercice(id: "pont", nom: "Pont fessier", variantes: ["Sur le dos, genoux pliés, lève un peu les hanches.", "Sur le dos, lève les hanches, puis redescends doucement.", "Lève les hanches et tiens deux secondes en haut."], conseil: "Pousse dans les talons, serre les fessiers, sans cambrer."),
        Exercice(id: "oppose", nom: "Bras et jambe opposés", variantes: ["À quatre pattes, tends une jambe, puis l'autre.", "À quatre pattes, tends un bras et la jambe opposée, puis change.", "Même geste, tiens trois secondes de chaque côté."], conseil: "Dos plat, bassin immobile. Va lentement."),
        Exercice(id: "gainage", nom: "Gainage sur les genoux", variantes: ["Appuis sur les avant-bras et les genoux. Repose-toi quand tu veux.", "Avant-bras et genoux au sol, corps aligné, tiens la position.", "Même position. Si tu es stable, décolle les genoux quelques secondes."], conseil: "Continue de respirer. Si le bas du dos tire, pose-toi."),
        Exercice(id: "actif", nom: "Marche active", variantes: ["Marche à ton rythme pour récupérer.", "Marche d'un bon pas, balance les bras.", "Accélère, genoux hauts, sans sauter."], conseil: "Garde un rythme où tu peux encore parler."),
        Exercice(id: "mollets", nom: "Étirement des mollets", variantes: Array(repeating: "Mains au mur, une jambe derrière, talon au sol.", count: 3), conseil: "Change de jambe, sans à-coup."),
        Exercice(id: "souffle", nom: "Respiration", variantes: Array(repeating: "Inspire en levant les bras, souffle en les baissant.", count: 3), conseil: "Laisse le souffle ralentir.")
    ].map { ($0.id, $0) })

    static func plan(tours: Int) -> [Etape] {
        func e(_ id: String, _ d: Double?) -> Etape { Etape(ex: base[id]!, duree: d) }
        let tour = ["assis", "mur", "pont", "oppose", "gainage", "actif"].map { e($0, nil) }
        return [e("marche", 60), e("bras", 40)] + (0..<tours).flatMap { _ in tour } + [e("mollets", 50), e("souffle", 60)]
    }
    static let effort: [Double] = [30, 35, 40], repos: [Double] = [40, 30, 20], noms = ["doux", "normal", "soutenu"]

    let etapes: [Etape], zones: Zones?
    var parler: (String) -> Void = { _ in }, biper: (Bool) -> Void = { _ in }

    private(set) var i = 0, phase = Phase.attente, niveau = 0, enPause = false, fin = Fin.normale
    private(set) var affiche = 0, reposAuPouls = false, faits = 0, arretsHauts = 0
    private(set) var baisses: [Int] = [], releves: [(t: Double, bpm: Int)] = []
    private var bpm = 0, bpmA = -1e9, debut = 0.0, duree = 0.0, pauseA = 0.0, hautDepuis: Double?
    private var reference: Int?, precedentFait = false, conseilDit = false, dixDit = false, dernierBip = 0
    private var dernierMot = -1e9, dernierAvis = -1e9, dansZone = 0.0, enEffort = 0.0, dernierTick = 0.0

    init(tours: Int, zones: Zones?) { etapes = Moteur.plan(tours: tours); self.zones = zones }

    var etape: Etape { etapes[i] }
    var consigne: String { etape.ex.variantes[niveau] }
    func pouls(a t: Double) -> Int? { t - bpmA < 10 ? bpm : nil }

    func recevoir(_ valeur: Int, a t: Double) {
        guard (30...230).contains(valeur), t >= bpmA else { return }
        bpm = valeur; bpmA = t; releves.append((t, valeur))
    }
    private func dire(_ s: String, _ t: Double) { dernierMot = t; parler(s) }

    func demarrer(a t: Double) { dernierTick = t; reposer(t, avant: "") }

    private func reposer(_ t: Double, avant: String) {
        phase = .repos; debut = t; hautDepuis = nil; dernierBip = 0; reference = nil
        let retourAuCalme = i > 0 && etapes[i - 1].ex.id == "actif"
        duree = i == 0 || etape.duree != nil ? 12 : Moteur.repos[niveau]
        reposAuPouls = zones != nil && pouls(a: t) != nil && i > 0 && (etape.duree == nil || retourAuCalme)
        if reposAuPouls && retourAuCalme && precedentFait { reference = pouls(a: t) }
        let intro = reference != nil ? "Reste debout, immobile, une minute : je mesure ta récupération. Ensuite : " : i > 0 ? "Récupère. Ensuite : " : "On commence par : "
        dire(avant + intro + etape.ex.nom + ". " + consigne, t)
    }
    private func partir(_ t: Double) {
        phase = .effort; debut = t; duree = etape.duree ?? Moteur.effort[niveau]
        hautDepuis = nil; conseilDit = false; dixDit = false; dernierBip = 0; reposAuPouls = false
        biper(true); dire("C'est parti.", t)
    }
    private func avancer(_ t: Double, avant: String = "", fait: Bool) {
        precedentFait = fait
        if i + 1 >= etapes.count { return terminer(.normale, t) }
        i += 1; enPause = false; reposer(t, avant: avant)
    }
    private func terminer(_ f: Fin, _ t: Double) {
        fin = f; phase = .fini
        switch f {
        case .normale: dire("C'est fini, bien joué. Marche un peu et bois si tu as soif. Laisse un jour de repos avant la prochaine.", t)
        case .pouls: dire("Ton pouls reste trop haut aujourd'hui, on s'arrête là. Marche doucement jusqu'à ce qu'il redescende. Si tu te sens mal, appelle le 15 ou le 112.", t)
        case .douleur: dire("On arrête là. Assieds-toi et respire calmement. Si tu as une douleur dans la poitrine, du mal à respirer, ou un malaise, appelle le 15 ou le 112 maintenant.", t)
        }
    }

    func tick(a t: Double) {
        let dt = min(1, max(0, t - dernierTick)); dernierTick = t
        guard phase == .effort || phase == .repos, !enPause else { return }
        let ecoule = t - debut, p = pouls(a: t)
        if phase == .repos && reposAuPouls { return tickRepos(t, ecoule, p) }
        let reste = duree - ecoule, s = Int(reste.rounded(.up))
        if phase == .effort, tickEffort(t, dt, ecoule, reste, p) { return }
        if (1...3).contains(s), dernierBip != s { dernierBip = s; biper(false) }
        if reste <= 0 { if phase == .repos { partir(t) } else { faits += 1; avancer(t, fait: true) } } else { affiche = s }
    }
    private func tickRepos(_ t: Double, _ ecoule: Double, _ p: Int?) {
        affiche = Int(ecoule)
        guard let p, let z = zones else {
            reposAuPouls = false; reference = nil; debut = t; duree = max(5, Moteur.repos[niveau] - ecoule)
            return dire("Je ne reçois plus ton pouls. Je passe au minuteur.", t)
        }
        let mesure = i > 0 && etapes[i - 1].ex.id == "actif" && precedentFait
        if let r = reference, ecoule >= 60 {
            reference = nil; baisses.append(r - p)
            dire(r > p ? "En une minute, ton pouls a baissé de \(r - p) battements." : "Ton pouls n'a pas baissé en une minute. Continue de récupérer.", t)
        }
        if reference == nil, ecoule >= (mesure ? 66 : 20), p <= z.bas { return partir(t) }
        if ecoule >= 150 { if p > z.haut { return terminer(.pouls, t) }; niveau = max(0, niveau - 1); partir(t) }
    }
    /// Renvoie vrai si l'exercice a été interrompu.
    private func tickEffort(_ t: Double, _ dt: Double, _ ecoule: Double, _ reste: Double, _ p: Int?) -> Bool {
        enEffort += dt
        if let p, let z = zones {
            if (z.bas...z.haut).contains(p) { dansZone += dt }
            if p >= z.plafond {
                let d = hautDepuis ?? t; hautDepuis = d
                if t - d > 4 {
                    arretsHauts += 1; niveau = max(0, niveau - 1); biper(true)
                    if arretsHauts >= 3 { terminer(.pouls, t) } else { avancer(t, avant: "Ton pouls est trop haut. Arrête cet exercice. ", fait: false) }
                    return true
                }
            } else { hautDepuis = nil }
            if t - dernierAvis > 20, t - dernierMot > 5, reste > 12 {
                if p > z.haut { dernierAvis = t; dire("\(p) battements. Ralentis et souffle.", t) }
                else if p < z.bas, etape.ex.id == "actif", ecoule > 15 { dernierAvis = t; dire("\(p) battements. Tu peux accélérer un peu, si tu te sens bien.", t) }
            }
        }
        if !conseilDit, reste < duree * 0.6 { conseilDit = true; dire(etape.ex.conseil, t) }
        if !dixDit, reste <= 10 { dixDit = true; dire("Encore dix secondes.", t) }
        return false
    }

    func pause(_ oui: Bool, a t: Double) {
        guard oui != enPause else { return }
        enPause = oui
        if oui { pauseA = t } else { debut += t - pauseA; reference = nil; dire("On reprend.", t) }
    }
    func ressenti(_ d: Int, a t: Double) {
        let avant = niveau; niveau = min(2, max(0, niveau + d))
        if d < 0 { dire(avant == 0 ? "D'accord. Réduis l'amplitude, ralentis, ou arrête-toi avant la fin." : "D'accord, on allège. " + consigne, t) }
        else { dire(avant == 2 ? "Bien. Reste à ce niveau et soigne le mouvement." : "On monte d'un cran. " + consigne, t) }
    }
    func suivant(a t: Double) { enPause = false; if phase == .repos { partir(t) } else if phase == .effort { avancer(t, fait: false) } }
    func douleur(a t: Double) { enPause = false; terminer(.douleur, t) }

    var bilan: String {
        var s = "\(faits) exercices faits sur \(etapes.count), niveau final \(Moteur.noms[niveau])"
        if !releves.isEmpty {
            s += ". Pouls moyen \(releves.map(\.bpm).reduce(0, +) / releves.count), maximum \(releves.map(\.bpm).max()!)"
            if zones != nil, enEffort > 0 { s += ", \(Int(100 * dansZone / enEffort)) % de l'effort dans la zone" }
        }
        if !baisses.isEmpty { s += ". Baisse en une minute : " + baisses.map(String.init).joined(separator: ", ") }
        if arretsHauts > 0 { s += ". Arrêts pour pouls trop haut : \(arretsHauts)" }
        return s + "."
    }
}
