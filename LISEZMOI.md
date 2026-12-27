# Coach cardio (FGA, v0, 2026-12-27)

Coach vocal pour iPhone, piloté par le pouls de l'Apple Watch. Aucun abonnement, aucune app tierce, aucune donnée envoyée sur Internet.

- `Commun/Moteur.swift` : déroulé de la séance, zones, pauses, récupération.
- `iPhone/` : écrans, voix française, réception du pouls (montre en direct, sinon app Santé avec retard).
- `Montre/` : mesure continue du pouls pendant une séance et envoi à l'iPhone.
- `Essais/` : quatre séances simulées (normale, pouls trop haut, signal perdu, sans pouls).
- `.github/workflows/compiler.yml` : compilation gratuite sur un Mac de GitHub (dépôt public). Le fichier `CoachCardio.ipa` apparaît dans l'onglet Actions.

État : code relu et syntaxe contrôlée, compilé par GitHub, **jamais essayé sur un vrai iPhone ni une vraie montre**.

Avec un Mac : `brew install xcodegen`, `xcodegen generate`, ouvrir le projet dans Xcode, choisir son équipe personnelle pour les deux cibles (et changer `fr.fga.coachcardio` partout si l'identifiant est déjà pris), brancher l'iPhone, Exécuter. Avec un compte Apple gratuit, réinstaller tous les 7 jours.

Ce n'est pas un dispositif médical : zones estimées d'après l'âge.
