// Essai du moteur hors iPhone : pouls simulé, horloge accélérée.
import Foundation
func essai(_ nom: String, _ pouls: (Moteur, Double) -> Int?) -> Moteur {
    let m = Moteur(tours: 1, zones: Zones(age: 45, repos: 65, traitementCardiaque: false)); var t = 0.0
    print("==", nom); m.parler = { print(Int(t), $0.prefix(90)) }
    m.demarrer(a: 0)
    while m.phase != .fini && t < 3000 { if let p = pouls(m, t) { m.recevoir(p, a: t) }; m.tick(a: t); t += 0.2 }
    print("fin", Int(t), m.fin, m.bilan); return m
}
var v = 73.0
let a = essai("normal") { m, _ in v += ((m.phase == .effort ? 136 : 72) - v) * 0.2 / 32; return Int(v) }
precondition(a.fin == .normale && a.faits == 10 && a.baisses.count == 1 && a.baisses[0] > 0)
let b = essai("trop haut") { _, t in t < 20 ? 90 : 165 }
precondition(b.fin == .pouls)
let c = essai("signal perdu") { _, t in t < 180 ? 95 : nil }
precondition(c.fin == .normale)
let d = essai("sans pouls") { _, _ in nil }
precondition(d.fin == .normale && d.faits == 10)
precondition(Zones(age: 45, repos: 65, traitementCardiaque: true) == nil)
print("ESSAIS OK")
