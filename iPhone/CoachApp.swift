// Coach cardio - FGA - v0. Écrans de l'iPhone.
import SwiftUI

@main struct CoachApp: App {
    @StateObject private var coach = Coach()
    var body: some Scene { WindowGroup {
        Racine().environmentObject(coach)
            #if targetEnvironment(simulator)
            .onAppear { if CommandLine.arguments.contains("-essai") { coach.demarrer(tours: 1, zones: Zones(age: 45, repos: 65, traitementCardiaque: false)) } }
            #endif
    } }
}
let piste = Color(red: 0.73, green: 0.23, blue: 0.12)

struct Racine: View {
    @EnvironmentObject var coach: Coach
    var body: some View {
        if let m = coach.moteur { if m.phase == .fini { EcranFin(m: m) } else { EcranSeance(m: m) } } else { EcranAccueil() }
    }
}

struct EcranAccueil: View {
    @EnvironmentObject var coach: Coach
    @AppStorage("age") private var age = 0
    @AppStorage("repos") private var repos = 70
    @AppStorage("traitement") private var traitement = false
    @State private var tours = 1
    @State private var concerne: Bool?
    private var zones: Zones? { Zones(age: age, repos: repos, traitementCardiaque: traitement) }
    var body: some View {
        NavigationStack {
            Form {
                Section("Durée") { Picker("Durée", selection: $tours) { Text("11 min").tag(1); Text("18 min").tag(2); Text("25 min").tag(3) }.pickerStyle(.segmented) }
                Section("Avant de commencer") {
                    Text("Es-tu concerné par l'un de ces points : douleur ou gêne dans la poitrine, essoufflement anormal, malaise ou vertiges, maladie du cœur, des poumons ou des reins, diabète, blessure ou opération récente ?")
                    Picker("Réponse", selection: $concerne) { Text("Non, aucun").tag(Bool?.some(false)); Text("Oui").tag(Bool?.some(true)) }.pickerStyle(.segmented)
                    if concerne == true { Text("Demande d'abord l'avis de ton médecin. En cas de douleur dans la poitrine ou de malaise en ce moment, appelle le 15 ou le 112.").bold() }
                }
                if concerne == false {
                    Section("Tes repères") {
                        LabeledContent("Âge") { TextField("Âge", value: $age, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing) }
                        LabeledContent("Pouls au repos") { TextField("70", value: $repos, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing) }
                        Toggle("Traitement qui agit sur le cœur, ou pacemaker", isOn: $traitement)
                        if let z = zones { Text("Zone d'effort : \(z.bas) à \(z.haut). Arrêt à \(z.plafond). Estimations : ton ressenti passe avant.").font(.footnote) }
                        else { Text("Sans zone cible, les pauses seront minutées.").font(.footnote) }
                    }
                    Section("Montre") {
                        Button("Recevoir mon pouls") { coach.preparer() }
                        Text(coach.dernier.map { "\($0.bpm) battements. \(coach.source)" } ?? coach.source).font(.footnote)
                    }
                    Section { Button("Démarrer la séance") { coach.demarrer(tours: tours, zones: zones) }.bold(); Button("Tester la voix") { coach.testerVoix() } }
                }
            }
            .navigationTitle("Coach cardio").tint(piste).scrollDismissesKeyboard(.interactively)
        }
    }
}

struct EcranSeance: View {
    @EnvironmentObject var coach: Coach
    let m: Moteur
    private var etat: String {
        if m.enPause { return "En pause" }
        return m.phase == .repos ? "Récupère, ensuite :" : "Niveau \(Moteur.noms[m.niveau])"
    }
    private var zone: String {
        guard let p = m.pouls(a: coach.maintenant) else { return "pas de pouls récent" }
        guard let z = m.zones else { return coach.source }
        if m.phase == .repos { return p <= z.bas ? "récupéré" : "reprise sous \(z.bas)" }
        return p > z.haut ? "trop haut" : p < z.bas ? "sous la zone" : "dans la zone"
    }
    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading) { Text(etat); Text(m.etape.ex.nom).font(.title).bold() }
                    Spacer()
                    Text("\(m.affiche)").font(.system(size: 68, weight: .bold)).monospacedDigit().foregroundStyle(.yellow)
                }
                Silhouette(figure: m.etape.ex.figure)
                HStack(alignment: .firstTextBaseline) {
                    Text(m.pouls(a: coach.maintenant).map(String.init) ?? "--").font(.system(size: 52, weight: .bold)).monospacedDigit()
                    Text(zone)
                }
            }.padding().foregroundStyle(.white).background(piste.ignoresSafeArea())
            VStack(spacing: 10) {
                Text(coach.phrase).font(.title3).frame(maxWidth: .infinity, minHeight: 80, alignment: .topLeading)
                HStack {
                    bouton("Trop facile") { $0.ressenti(1, a: $1) }
                    bouton("Trop dur") { $0.ressenti(-1, a: $1) }
                }
                HStack {
                    bouton(m.enPause ? "Reprendre" : "Pause") { $0.pause(!$0.enPause, a: $1) }
                    bouton("Suivant") { $0.suivant(a: $1) }
                }
                Button(role: .destructive) { coach.action { $0.douleur(a: $1) } } label: { Text("Stop, j'ai mal ou je me sens mal").frame(maxWidth: .infinity, minHeight: 40) }.buttonStyle(.borderedProminent)
            }.padding()
            Spacer(minLength: 0)
        }
    }
    private func bouton(_ t: String, _ f: @escaping (Moteur, Double) -> Void) -> some View {
        Button { coach.action(f) } label: { Text(t).frame(maxWidth: .infinity, minHeight: 40) }.buttonStyle(.bordered)
    }
}

struct EcranFin: View {
    @EnvironmentObject var coach: Coach
    let m: Moteur
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(m.fin == .normale ? "Séance terminée" : "Séance arrêtée").font(.largeTitle).bold()
            Text(coach.phrase).font(.title3)
            Text(m.bilan)
            ShareLink("Partager le bilan", item: "Bilan de séance : " + m.bilan)
            Button("Retour à l'accueil") { coach.fermer() }.buttonStyle(.borderedProminent)
            Spacer()
        }.padding().frame(maxWidth: .infinity, alignment: .leading).tint(piste)
    }
}
