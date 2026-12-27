// Coach cardio - FGA - v0. Démonstration animée de chaque mouvement.
import SwiftUI

struct Silhouette: View {
    let figure: String
    @Environment(\.accessibilityReduceMotion) private var sansMouvement
    // Points : tête, cou, hanche, genou 1, pied 1, genou 2, pied 2, coude 1, main 1, coude 2, main 2
    static let poses: [String: [[Double]]] = [
        "marche": [[152,46,150,72,150,118,186,132,180,170,150,158,150,197,132,95,150,112,168,92,186,78],[152,46,150,72,150,118,150,158,150,197,186,132,180,170,168,92,186,78,132,95,150,112]],
        "bras": [[150,46,150,72,150,118,138,158,134,197,162,158,166,197,120,72,92,72,180,72,208,72],[150,46,150,72,150,118,138,158,134,197,162,158,166,197,128,48,112,24,172,48,188,24]],
        "souffle": [[150,46,150,72,150,118,138,158,134,197,162,158,166,197,130,98,126,124,170,98,174,124],[150,46,150,72,150,118,138,158,134,197,162,158,166,197,122,58,108,34,178,58,192,34]],
        "assis": [[152,45,150,72,150,118,154,158,150,197,150,158,146,197,166,95,188,86,164,97,186,90],[152,86,142,111,118,150,158,158,150,197,154,158,146,197,166,111,196,108,164,114,194,112]],
        "mur": [[175,54,165,78,143,125,126,161,110,197,122,161,106,197,200,90,233,85,198,94,233,92],[209,70,195,92,161,134,136,165,110,197,132,165,106,197,205,118,233,85,203,120,233,92]],
        "pont": [[60,188,82,190,135,190,172,152,185,195,168,152,181,195,105,195,130,196,105,195,130,196],[60,188,84,188,132,160,172,150,185,195,168,150,181,195,105,195,130,196,105,195,130,196]],
        "oppose": [[78,134,100,140,170,142,170,193,210,196,166,193,206,196,100,168,100,197,104,168,104,197],[80,150,100,140,170,142,170,193,210,196,212,140,252,138,100,168,100,197,70,134,40,128]],
        "gainage": [[78,142,100,150,165,171,212,194,245,182,208,194,241,182,100,194,72,196,104,194,76,196],[78,140,100,148,165,168,212,194,245,182,208,194,241,182,100,194,72,196,104,194,76,196]],
        "mollets": [[176,56,165,80,150,125,120,160,88,197,178,155,165,197,200,90,233,82,198,94,233,90],[186,60,174,82,156,127,122,160,88,197,186,157,165,197,206,94,233,82,204,98,233,90]]
    ]
    var body: some View {
        TimelineView(.animation) { temps in
            Canvas { c, taille in dessiner(&c, taille, temps.date.timeIntervalSinceReferenceDate) }
        }
        .aspectRatio(300.0 / 214.0, contentMode: .fit)
        .accessibilityLabel("Démonstration du mouvement")
    }
    private func dessiner(_ c: inout GraphicsContext, _ taille: CGSize, _ t: Double) {
        guard let p = Silhouette.poses[figure], p.count == 2 else { return }
        let e = taille.width / 300
        let lent = figure == "souffle" || figure == "mollets"
        let k = sansMouvement ? 1.0 : (1 - cos(t / (figure == "marche" ? 0.35 : lent ? 1.5 : 0.9))) / 2
        func pt(_ i: Int) -> CGPoint {
            CGPoint(x: (p[0][2 * i] + (p[1][2 * i] - p[0][2 * i]) * k) * e, y: (p[0][2 * i + 1] + (p[1][2 * i + 1] - p[0][2 * i + 1]) * k) * e)
        }
        func trait(_ ids: [Int], _ couleur: Color, _ l: Double) {
            var ch = Path(); ch.addLines(ids.map(pt))
            c.stroke(ch, with: .color(couleur), style: StrokeStyle(lineWidth: l * e, lineCap: .round, lineJoin: .round))
        }
        c.fill(Path(CGRect(x: 0, y: 199 * e, width: 300 * e, height: 15 * e)), with: .color(.white.opacity(0.2)))
        if figure == "mur" || figure == "mollets" {
            c.fill(Path(CGRect(x: 237 * e, y: 0, width: 63 * e, height: 199 * e)), with: .color(.white.opacity(0.3)))
        }
        if figure == "assis" {
            var ch = Path()
            ch.move(to: CGPoint(x: 68 * e, y: 100 * e)); ch.addLine(to: CGPoint(x: 68 * e, y: 197 * e))
            ch.move(to: CGPoint(x: 68 * e, y: 160 * e)); ch.addLine(to: CGPoint(x: 112 * e, y: 160 * e)); ch.addLine(to: CGPoint(x: 112 * e, y: 197 * e))
            c.stroke(ch, with: .color(.white.opacity(0.55)), lineWidth: 6 * e)
        }
        let arriere = Color(red: 0.94, green: 0.73, blue: 0.66)
        trait([2, 5, 6], arriere, 13); trait([1, 9, 10], arriere, 9); trait([2, 3, 4], .white, 14)
        trait([1, 2], .yellow, 22); trait([1, 7, 8], .white, 10)
        let h = pt(0); c.fill(Path(ellipseIn: CGRect(x: h.x - 14 * e, y: h.y - 14 * e, width: 28 * e, height: 28 * e)), with: .color(.white))
    }
}
