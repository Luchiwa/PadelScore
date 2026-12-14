# PadelScore

Appli mobile pour noter ses sessions de padel entre amis (scores set par set) et en tirer des stats, un classement Elo et des ligues. Compte facultatif : sans compte, tout reste sur le téléphone. Publication visée sur l'App Store et Google Play en janvier 2027. Interface en français uniquement.

## Stack

- Flutter (Dart ^3.13), Material 3, thème sombre unique (`lib/theme.dart`).
- Supabase (`supabase_flutter`) pour le compte, la sauvegarde et les amis. Projet `afoyydxrrulnkzchdvtc`, région eu-west-1. Accessible via le MCP `supabase`.
- Photon (OpenStreetMap) pour l'autocomplétion des lieux (`lib/places.dart`).
- Aucune gestion d'état externe : `ChangeNotifier` + `ListenableBuilder`.

## Architecture

| Chemin | Rôle |
| --- | --- |
| `lib/main.dart` | Démarrage : charge le store, initialise Supabase, écran d'accueil puis 4 onglets |
| `lib/models.dart` | `Player`, `Session`, `PadelMatch`, `SetScore`, `League` et leur JSON |
| `lib/store.dart` | `AppStore` : état de l'appli, fichier `padelscore.json` local, suivi `dirty` / `tombstones` pour la synchro |
| `lib/cloud.dart` | `Cloud` : connexion (Google, Apple, lien e-mail), synchro, amis, invitations, rattachements |
| `lib/sharing.dart` | Logique pure de synchro : fusion local ↔ compte, traduction des joueurs d'un ami |
| `lib/stats.dart` | Logique pure : stats joueur, Elo, paires, ligues, badges |
| `lib/widgets.dart` | Widgets partagés (`AppCard`, `Num`, `Label`, `SessionCard`…) et formatage |
| `lib/screens/` | Un fichier par écran ; les morceaux d'un gros écran à part (`score_box.dart`, `place_field.dart`, `session_form_fields.dart`) |
| `supabase/migrations/` | Schéma de la base, règles d'accès et fonctions RPC |
| `test/` | Tests unitaires (stats, synchro) et tests de widgets (ligues, saisie des scores) |
| `assets/` | Polices Barlow et icône de l'appli |

Le téléphone est la référence : `AppStore` est la seule source pour l'interface, et `Cloud` le recopie vers Supabase ou depuis Supabase. Les sessions d'un ami (`store.shared`) sont en lecture seule. Leur id est `<uid de l'ami>:<id de la session>`, et elles ne vont jamais dans `ownSessions`.

Côté Supabase : tables `profiles`, `players`, `sessions` (contenu en JSON dans `data`), `leagues`, `friendships`, `invites`, `link_exclusions`. RLS active partout, et les actions sensibles passent par des fonctions RPC. Le schéma est versionné dans `supabase/migrations/` : toute modification de la base passe par un nouveau fichier, appliqué au projet avec la même version (MCP `apply_migration`, puis renommer le fichier selon `list_migrations`).

## Commandes

```sh
flutter pub get
flutter analyze          # doit rester sans erreur
flutter test
flutter run              # appareil ou simulateur connecté
```

## Conventions observées

- Code, commentaires, textes d'interface et messages de commit en français. Textes écrits en dur dans les widgets (pas de fichiers de traduction).
- Identifiants générés par `newId()` (horodatage + aléa). Ne jamais fusionner des joueurs par nom : un rattachement se fait sur `Player.id`.
- Toute modification passe par les méthodes d'`AppStore` (`saveSession`, `deletePlayer`…), qui marquent l'élément pour la synchro et enregistrent.
- Logique métier en Dart pur, hors des widgets (`stats.dart`, `sharing.dart`) : c'est elle qu'on teste en priorité.
- Couleurs et polices uniquement via les constantes de `theme.dart` (`kAccent`, `kLoss`…). Accent bleu, jamais jaune-vert.
- Pas de dépendance ajoutée sans raison forte.

## Livraison

Commit puis push directement sur `main`, sans PR. Avant chaque commit : `flutter analyze` et `flutter test` passent. Ajouter les fichiers par leur nom (pas de `git add -A`).
