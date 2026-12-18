# Calestracker

Application de suivi de **calisthenics** pensée pour un programme précis (2027) : valider ses reps en un appui, suivre sa discipline, garder sa série, progresser figure par figure. 100 % **hors ligne** : aucune base de données, aucun compte, tes données restent sur ton appareil.

> Projet portfolio — Flutter / Dart, une seule base de code pour Android, iOS et le Web.

## Fonctionnalités

| Écran | Ce qu'il fait |
|---|---|
| **Today** | Progression globale du jour, boutons **+1 / +5 / +10** (sans clavier, utilisables à une main), cases de discipline quotidienne, bandeau « Weekly Review » le vendredi. |
| **Timer** | Repos (30 à 180 s) avec anneau de progression et **double bip discret** à la fin, mode **Hold** (Front Lever / Handstand) avec record du jour, écran maintenu allumé. |
| **Skills** | Arbre de progression des 3 figures : étape actuelle, prérequis, validation / annulation, **graphique d'évolution** (reps par semaine sur 8 semaines). |
| **Stats** | Streak actuel et meilleur streak, **heatmap 2027** façon GitHub (appui sur une case = résumé du jour), **Weekly Review** navigable semaine par semaine. |
| **Plus** | **Carte à partager** (jour ou semaine, format story 1080 × 1920 en PNG), **export / import JSON** de toutes les données. |

### Le programme pré-chargé

- **Muscle Up / 1-Arm Pull-Up** : 50 pull-ups/jour + 10 négatives 1-arm.
- **1-Arm Handstand / HSPU** : 20 HSPU/jour + 5 négatives no-wall.
- **Front Lever** : 50 leg raises/jour + 10 Front Lever raises + 10 front négatives.
- **Discipline** : alimentation respectée, sommeil fixe 8 h, zéro distraction.

Règles de calcul :

- **Progression du jour** : chaque exercice (plafonné à son objectif) et chaque case de discipline pèsent autant. Avec 7 exercices et 3 cases, un élément terminé vaut 10 %.
- **Jour validé** : tous les exercices ont atteint leur objectif. Le streak compte les jours validés consécutifs et ne retombe pas à 0 tant que la journée en cours n'est pas terminée.

## Stack

- **Flutter 3.35 / Dart 3.9**, Material 3, thème sombre `#09090b`.
- **Riverpod** (état, sans génération de code) et **go_router** (navigation, barre basse avec état conservé par onglet).
- **Hive** (stockage local, IndexedDB sur le Web), données sérialisées en JSON.
- **fl_chart** (graphiques), **audioplayers** (bip), **wakelock_plus** (écran allumé), **file_picker** (export / import / PNG), **google_fonts** (Inter, **embarquée** : aucun appel réseau).
- Heatmap dessinée à la main (`CustomPaint`), carte story exportée via `RepaintBoundary`.

## Architecture (feature-first)

```
lib/
├─ main.dart, app.dart
├─ core/            thème, routeur, shell de navigation, stockage Hive, utilitaires
└─ features/
   ├─ program/      modèles (Skill, Exercise, ProgressionStep…) + programme par défaut
   ├─ today/        journal du jour (DayLog), dashboard
   ├─ timer/        chrono basé sur l'horloge, alerte sonore
   ├─ skills/       arbre de progression, graphique d'évolution
   ├─ stats/        streaks, heatmap, weekly review
   ├─ share/        carte story + export PNG
   ├─ backup/       export / import JSON validé
   └─ more/         écran « Plus »
```

Chaque feature sépare `domain/` (modèles et calculs purs, testés), `data/` (accès Hive) et `presentation/` (écrans). Le stockage passe par de petites interfaces (`DayStore`, `ProgramStore`, `SkillProgressStore`) pour pouvoir tester sans disque.

## Données et sauvegarde

- Un jour = une entrée Hive `day:YYYY-MM-DD` (JSON). Le programme et la progression des figures sont stockés à part.
- Un `schemaVersion` est écrit au premier lancement ; les champs ajoutés au fil des versions ont toujours une valeur par défaut, donc les anciennes données restent lisibles.
- **Export** : un seul fichier JSON (version, programme, progression des figures, tous les jours).
- **Import** : le fichier est entièrement validé (JSON, application, version, programme, dates, doublons) **avant** toute écriture. S'il est invalide, rien n'est modifié.

## Lancer en local

Prérequis : [Flutter](https://docs.flutter.dev/get-started/install) **3.35 ou plus récent** (`flutter --version`, sinon `flutter upgrade`).

```bash
flutter pub get
flutter run -d chrome          # dans Chrome
flutter devices                # liste les appareils (téléphone branché, émulateur)
flutter run -d <id_appareil>   # sur un téléphone ou un émulateur
```

Tester sur un téléphone via le Web, sans câble (PC et téléphone sur le même Wi-Fi) :

```bash
flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8080
```

puis ouvrir `http://<IP_DU_PC>:8080` sur le téléphone (Windows : `ipconfig`, ligne « Adresse IPv4 »).

## Qualité

```bash
flutter analyze        # analyse statique, zéro avertissement attendu
flutter test           # tests unitaires et de widgets
flutter build web --release
```

Les tests couvrent : calcul de progression, streaks, résumé hebdomadaire, géométrie de la heatmap, export / import et validation, timer (horloge simulée), arbre de progression, export PNG 1080 × 1920 et parcours principaux de l'interface.

## Déploiement Web sur Vercel

Flutter n'est pas installé sur les serveurs de build de Vercel. Le build est donc fait par **GitHub Actions** (`.github/workflows/deploy-web.yml`) : à chaque push sur `main`, le workflow lance l'analyse et les tests, construit `build/web` et le publie sur la branche **`deploy`**. Vercel déploie cette branche telle quelle (fichiers statiques, aucun build côté Vercel). Aucun secret à configurer.

1. Pousse le projet sur GitHub (branche `main`) et attends la fin du workflow (onglet **Actions**, environ 5 minutes la première fois). La branche `deploy` apparaît.
2. Sur [vercel.com/new](https://vercel.com/new), importe le dépôt `Calestracker`. **Framework Preset : Other**, laisse les commandes vides.
3. Dans **Settings → Git**, mets **Production Branch** sur `deploy`, puis redéploie (ou relance le workflow depuis l'onglet Actions : *Run workflow*).
4. Ouvre l'URL `https://….vercel.app` sur ton téléphone.

`vercel.json` à la racine désactive les déploiements de `main` (rien à construire sur cette branche) ; la config de la branche `deploy` vient de `tool/vercel.deploy.json`.

### Alternative sans CI : envoi du build local

```bash
flutter build web --release
cd build/web
npx vercel --prod
```

> Les données sont stockées dans le navigateur (IndexedDB) **par appareil et par adresse**. Pense à utiliser l'export JSON pour sauvegarder ou changer d'appareil.

## Limites connues (V1)

- Le programme (exercices, objectifs, étapes des figures) est défini dans le code (`program.dart`) ; il n'y a pas encore d'écran pour le modifier.
- L'export de la carte enregistre un fichier PNG (pas de partage direct vers une application).
- Les étapes de progression par défaut sont des suggestions classiques de calisthenics, à adapter à ton niveau.

## Licences

Police [Inter](https://rsms.me/inter/) sous licence SIL Open Font License 1.1.


## v2 : identité « Ember & Chalk », profils locaux

- **Identité** : obsidienne chaude + braise (`#FF5A2B`), papier craie en mode clair ; titres en Barlow Condensed, texte en Inter (polices embarquées dans `google_fonts/`, app 100 % hors ligne).
- **Profils** : plusieurs personnes sur un même appareil, données isolées par préfixe Hive `user:<id>:` ; interface `AuthProfileRepository` prête pour un backend cloud.
- **Migration** (schéma 1 → 2) : les anciennes clés `day:*`, `program`, `skill-progress` sont copiées dans le profil `default` puis supprimées (idempotent, testé).
- **Programme éditable**, records personnels (PR) et jalons, coach « il te reste 3×10 ».
