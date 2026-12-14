# PadelScore

Appli mobile pour suivre ses sessions de padel entre amis et en tirer des statistiques. Écrite en Flutter : Android d'abord, build iOS possible.

## Fonctionnalités

- **Saisie d'une session** : date et heure, lieu avec autocomplétion, 2 à 4 joueurs, format de set (6 jeux, 9 jeux ou personnalisé), un ou plusieurs matchs avec équipes au choix et score set par set. Simple et double.
- **Joueurs mémorisés** : les partenaires sont réutilisés d'une session à l'autre.
- **Statistiques** : % de matchs, sets et jeux gagnés, par période et par joueur ; bilan avec chaque partenaire, contre chaque adversaire et par lieu ; série en cours, record, plus large victoire, bête noire, badges.
- **Classement** : Elo du groupe (calculé par équipe, adapté aux partenaires tournants) et meilleure paire.
- **Ligues** : un classement et des stats par groupe de joueurs (collègues, amis…), en plus du classement global. Un match compte dans une ligue quand tous ses joueurs en font partie.
- **Compte (facultatif)** : sauvegarde des données, amis par code d'invitation, et rattachement d'un ami à un joueur déjà saisi. L'ami valide les sessions concernées, qui comptent alors dans ses stats (en lecture seule pour lui).
- **Partage** : récap d'une session en image, à envoyer par n'importe quelle appli.

## Lancer le projet

Prérequis : [Flutter](https://docs.flutter.dev/get-started/install) 3.47 ou plus récent.

```sh
flutter pub get
flutter run              # sur un appareil ou émulateur connecté
flutter test             # tests du calcul des stats et de l'Elo
flutter build apk --release
flutter build ios        # nécessite un Mac, Xcode et une équipe de signature
```

## Organisation du code

| Fichier | Rôle |
| --- | --- |
| `lib/models.dart` | Joueur, session, match, set ; sérialisation JSON |
| `lib/store.dart` | État de l'appli et sauvegarde locale |
| `lib/cloud.dart` | Compte Supabase : connexion, synchronisation, amis, rattachements |
| `lib/sharing.dart` | Fusion téléphone ↔ compte et traduction des joueurs d'un ami (pur Dart, testé) |
| `lib/stats.dart` | Calcul des statistiques, de l'Elo et des badges (pur Dart, testé) |
| `lib/places.dart` | Recherche de lieux |
| `lib/theme.dart` | Couleurs et thème (`kAccent` pour la couleur d'accent) |
| `lib/screens/` | Écrans : accueil, sessions, saisie, stats, classement, joueurs, partage |

## Données et vie privée

- Sans compte, tout reste **sur le téléphone**, dans un fichier JSON du dossier de l'appli. Désinstaller l'appli efface alors les données.
- Avec un compte, joueurs, sessions et ligues sont copiés sur [Supabase](https://supabase.com) (hébergé en Europe). Le téléphone reste la référence et l'appli fonctionne hors ligne.
- À la première connexion, les données déjà saisies sur le téléphone montent sur le compte. Se déconnecter les retire du téléphone (elles restent sur le compte) ; l'appli prévient si des modifications n'ont pas encore pu être envoyées.
- Un ami rattaché à l'un de tes joueurs voit les sessions où ce joueur apparaît, ainsi que les noms de tes joueurs. Il ne voit ni tes autres sessions ni tes ligues, et ne peut rien modifier.
- La recherche de lieux envoie le texte saisi au service [Photon](https://photon.komoot.io) (données OpenStreetMap). Hors ligne, le lieu reste saisissable librement.

## Règles de calcul

- Un match est gagné aux sets, puis aux jeux en cas d'égalité de sets ; sinon c'est un nul.
- Elo : départ à 1000, K = 32. La force d'une équipe est la moyenne de ses joueurs, et chaque joueur reçoit la même variation.
- Le format de set est enregistré avec la session mais ne limite pas la saisie (7-5, 9-7… restent possibles).

## Pistes

Ligues partagées entre amis, export/import des données, score en direct, tournois Americano.

## Crédits

Polices [Barlow](https://github.com/jpt/barlow) (licence SIL Open Font). Lieux © contributeurs OpenStreetMap, via Photon.
