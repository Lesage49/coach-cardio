// Coach cardio - FGA - v0. Voix, réception du pouls et état de l'app iPhone.
import SwiftUI
import AVFoundation
import AudioToolbox
import HealthKit
import WatchConnectivity

final class Voix {
    private let synthese = AVSpeechSynthesizer()
    init() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers]); try? s.setActive(true)
    }
    func dire(_ t: String) {
        synthese.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: t); u.voice = AVSpeechSynthesisVoice(language: "fr-FR"); synthese.speak(u)
    }
    func bip(_ fort: Bool) { AudioServicesPlaySystemSound(fort ? 1113 : 1057) }
}

final class Coach: NSObject, ObservableObject, WCSessionDelegate {
    @Published var moteur: Moteur?
    @Published var phrase = ""
    @Published var source = "Aucun pouls reçu"
    private let voix = Voix(), sante = HKHealthStore()
    private var horloge: Timer?, requete: HKAnchoredObjectQuery?, dernierDirect = 0.0
    private(set) var dernier: (bpm: Int, t: Double)?
    var maintenant: Double { Date().timeIntervalSince1970 }

    override init() {
        super.init()
        if WCSession.isSupported() { WCSession.default.delegate = self; WCSession.default.activate() }
    }

    /// Prépare le pouls : app de la montre si elle est installée, sinon app Santé (avec retard).
    func preparer() {
        guard HKHealthStore.isHealthDataAvailable() else { source = "Santé indisponible"; return }
        sante.requestAuthorization(toShare: [HKQuantityType.workoutType()], read: [HKQuantityType(.heartRate)]) { _, _ in
            DispatchQueue.main.async { self.ouvrirMontre(); self.lireSante() }
        }
    }
    private func ouvrirMontre() {
        guard WCSession.default.isWatchAppInstalled else { return }
        let c = HKWorkoutConfiguration(); c.activityType = .functionalStrengthTraining; c.locationType = .indoor
        sante.startWatchApp(with: c) { ok, _ in DispatchQueue.main.async { if !ok { self.source = "Ouvre Coach sur la montre" } } }
    }
    private func lireSante() {
        if let r = requete { sante.stop(r) }
        let depuis = HKQuery.predicateForSamples(withStart: Date().addingTimeInterval(-60), end: nil)
        let traiter: (HKAnchoredObjectQuery, [HKSample]?, [HKDeletedObject]?, HKQueryAnchor?, Error?) -> Void = { _, ech, _, _, _ in
            guard let e = (ech as? [HKQuantitySample])?.max(by: { $0.endDate < $1.endDate }) else { return }
            let v = Int(e.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute())).rounded())
            DispatchQueue.main.async { self.recevoir(v, e.endDate.timeIntervalSince1970, direct: false) }
        }
        let r = HKAnchoredObjectQuery(type: HKQuantityType(.heartRate), predicate: depuis, anchor: nil, limit: HKObjectQueryNoLimit, resultsHandler: traiter)
        r.updateHandler = traiter; requete = r; sante.execute(r)
    }
    private func recevoir(_ v: Int, _ t: Double, direct: Bool) {
        if direct { dernierDirect = maintenant } else if maintenant - dernierDirect < 15 { return }
        if let d = dernier, t < d.t { return }
        dernier = (v, t); source = direct ? "Montre en direct" : "Via Santé, retard \(Int(maintenant - t)) s"
        moteur?.recevoir(v, a: t)
    }

    func demarrer(tours: Int, zones: Zones?) {
        let m = Moteur(tours: tours, zones: zones)
        m.parler = { [weak self] t in self?.phrase = t; self?.voix.dire(t) }
        m.biper = { [weak self] f in self?.voix.bip(f) }
        if let d = dernier { m.recevoir(d.bpm, a: d.t) }
        moteur = m; UIApplication.shared.isIdleTimerDisabled = true; m.demarrer(a: maintenant)
        horloge?.invalidate()
        horloge = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self, let m = self.moteur else { return }
            m.tick(a: self.maintenant); self.objectWillChange.send()
            if m.phase == .fini { self.arreterMesure() }
        }
    }
    private func arreterMesure() {
        horloge?.invalidate(); horloge = nil; UIApplication.shared.isIdleTimerDisabled = false
        if WCSession.default.isReachable { WCSession.default.sendMessage(["ordre": "stop"], replyHandler: nil, errorHandler: nil) }
        if let r = requete { sante.stop(r); requete = nil }
    }
    func action(_ f: (Moteur, Double) -> Void) {
        guard let m = moteur else { return }
        f(m, maintenant); if m.phase == .fini { arreterMesure() }; objectWillChange.send()
    }
    func fermer() { arreterMesure(); moteur = nil; phrase = "" }
    func testerVoix() { voix.dire("Bonjour, je suis ton coach. Si tu m'entends bien, on peut y aller.") }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let v = message["bpm"] as? Int, let t = message["t"] as? Double else { return }
        DispatchQueue.main.async { self.recevoir(v, t, direct: true) }
    }
}
