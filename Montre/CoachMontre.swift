// Coach cardio - FGA - v0. La montre mesure le pouls pendant une séance et l'envoie à l'iPhone.
import SwiftUI
import HealthKit
import WatchKit
import WatchConnectivity

@main struct CoachMontreApp: App {
    @WKApplicationDelegateAdaptor(Delegue.self) var delegue
    var body: some Scene { WindowGroup { EcranMontre().environmentObject(Seance.partagee) } }
}

/// L'iPhone peut ouvrir l'app de la montre et lancer la mesure.
final class Delegue: NSObject, WKApplicationDelegate {
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) { DispatchQueue.main.async { Seance.partagee.demarrer() } }
}

final class Seance: NSObject, ObservableObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate, WCSessionDelegate {
    static let partagee = Seance()
    @Published var bpm = 0
    @Published var active = false
    @Published var message = "Prête"
    private let sante = HKHealthStore()
    private var session: HKWorkoutSession?
    private var collecteur: HKLiveWorkoutBuilder?
    private let typePouls = HKQuantityType(.heartRate)

    override init() {
        super.init()
        if WCSession.isSupported() { WCSession.default.delegate = self; WCSession.default.activate() }
    }

    func demarrer() {
        guard !active else { return }
        active = true; message = "Autorisation…"
        sante.requestAuthorization(toShare: [HKQuantityType.workoutType()], read: [typePouls]) { ok, erreur in
            DispatchQueue.main.async { ok ? self.lancer() : self.echec(erreur) }
        }
    }
    private func echec(_ e: Error?) { active = false; message = e?.localizedDescription ?? "Autorisation refusée" }

    private func lancer() {
        let c = HKWorkoutConfiguration(); c.activityType = .functionalStrengthTraining; c.locationType = .indoor
        do {
            let s = try HKWorkoutSession(healthStore: sante, configuration: c), b = s.associatedWorkoutBuilder()
            b.dataSource = HKLiveWorkoutDataSource(healthStore: sante, workoutConfiguration: c)
            s.delegate = self; b.delegate = self; session = s; collecteur = b
            let d = Date(); s.startActivity(with: d); b.beginCollection(withStart: d) { _, _ in }
            message = "Mesure en cours"
        } catch { echec(error) }
    }
    func arreter() { session?.end() }

    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        guard collectedTypes.contains(typePouls), let s = workoutBuilder.statistics(for: typePouls), let q = s.mostRecentQuantity() else { return }
        let v = Int(q.doubleValue(for: HKUnit.count().unitDivided(by: .minute())).rounded())
        let quand = s.mostRecentQuantityDateInterval()?.end ?? Date()
        DispatchQueue.main.async { self.bpm = v }
        let w = WCSession.default
        if w.activationState == .activated, w.isReachable {
            w.sendMessage(["bpm": v, "t": quand.timeIntervalSince1970], replyHandler: nil, errorHandler: nil)
        }
    }
    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        guard toState == .ended else { return }
        collecteur?.endCollection(withEnd: date) { _, _ in
            self.collecteur?.finishWorkout { _, _ in
                DispatchQueue.main.async { self.active = false; self.bpm = 0; self.message = "Séance enregistrée"; self.session = nil; self.collecteur = nil }
            }
        }
    }
    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) { DispatchQueue.main.async { self.echec(error) } }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let ordre = message["ordre"] as? String else { return }
        DispatchQueue.main.async { ordre == "stop" ? self.arreter() : self.demarrer() }
    }
}

struct EcranMontre: View {
    @EnvironmentObject var s: Seance
    var body: some View {
        VStack(spacing: 6) {
            Text(s.bpm > 0 ? "\(s.bpm)" : "--").font(.system(size: 60, weight: .bold, design: .rounded)).foregroundStyle(.yellow)
            Text(s.message).font(.footnote)
            Button(s.active ? "Terminer" : "Mesurer") { s.active ? s.arreter() : s.demarrer() }.tint(s.active ? .red : .orange)
        }
    }
}
