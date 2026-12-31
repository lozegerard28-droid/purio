<p align="center">
  <img src="Purio/Assets.xcassets/AppIcon.appiconset/icon-1024.png" width="128" alt="Icône de Purio">
</p>

<h1 align="center">Purio</h1>

<p align="center"><strong>Nettoyez vos photos. Gardez l'essentiel.</strong><br>
Application iPhone native de nettoyage de photothèque, 100 % locale et sans publicité.</p>

---

## Français

Purio analyse la photothèque de votre iPhone pour vous aider à faire de la place : doublons, photos presque identiques, captures d'écran, photos floues, Live Photos et grosses vidéos. Vous décidez de ce qui reste — rien n'est envoyé sur Internet.

### Fonctions

- **Accès complet demandé au premier lancement** : un écran d'accueil explique le but de l'app, puis iOS demande l'accès à toutes les photos. Si l'accès est limité ou refusé, Purio explique comment l'activer dans Réglages.
- **Doublons exacts** : même type, mêmes dimensions, même durée et même poids de fichier, regroupés automatiquement.
- **Analyse automatique en arrière-plan** : dès le lancement, Purio calcule en silence les doublons exacts, les photos floues et les photos similaires (aucun envoi). Chaque outil s'ouvre immédiatement avec ses résultats, sans écran « Touchez pour analyser ».
- **Photos similaires** : empreinte perceptuelle calculée sur l'iPhone (aucun envoi), regroupement par journée. **Aucune photo n'est sélectionnée par défaut** : vous choisissez vous-même. Touchez une photo pour l'ouvrir **en plein écran** (zoom par pincement, double-tap, balayage entre les photos, lecture des vidéos) ; touchez la **pastille** en haut à droite pour la sélectionner directement.
- **Captures d'écran**, **Photos Live**, **Vidéos** (triées de la plus lourde à la plus légère) et **Photos floues** (score de netteté heuristique).
- **Par date** :
  - **Même jour, toutes les années** : par exemple toutes les photos du 1er mai 2026, 2025, 2024…
  - **Plage de jours, toutes les années** : par exemple du 1er mai au 5 mai, chaque année.
  - Résultats regroupés par année, avec le poids total et un bouton **Balayer**.
- **Balayage façon Tinder** :
  - Une photo ou une vidéo à la fois, en plein écran, avec zoom par pincement.
  - Les vidéos se lisent directement dans la carte grâce au **bouton lecture** centré (lecture / pause, le lecteur s'arrête et se libère quand on change de carte).
  - Glissez à **droite pour garder**, à **gauche pour supprimer**, ou utilisez les boutons.
  - Compteur, barre de progression, **retour arrière** illimité et récapitulatif de fin.
  - Page **Balayage** dédiée : tout (aléatoire), photos, vidéos, captures, Live, **par mois**, même jour ou plage de jours.
  - Bouton **Balayer** directement dans chaque menu (doublons, similaires, captures d'écran, photos floues, Live Photos, vidéos et résultats par date) pour trier la liste sans changer d'onglet.
- **Tri du jour** :
  - Au démarrage, si le tri du jour n'a pas été fait aujourd'hui, une page **Aujourd'hui, avant** propose de trier les photos du jour et du mois actuels prises lors des **années précédentes** (par exemple le 31 décembre 2025, 2024…).
  - Un bouton principal « Trier les photos d'aujourd'hui, avant » lance le balayage de ces photos ; « Plus tard » reporte au prochain démarrage. Le tri est aussi accessible depuis l'Accueil et les Réglages.
  - **Rappel quotidien** facultatif : une notification locale chaque jour à l'heure choisie (**11:00 par défaut**) pour penser au tri du jour. Tout se passe sur l'iPhone.
- **Animation de lancement** : au démarrage, le logo Purio zoome au centre puis révèle l'app (fondu court si « Réduire les animations » est actif).
- **Deux listes persistantes** :
  - **À supprimer** : chaque photo balayée à gauche s'y ajoute. C'est un **onglet à part entière** de la barre du bas (icône corbeille toujours visible, avec pastille de compteur en temps réel). Vous pouvez retirer un élément, vider la liste ou tout supprimer (iOS demande toujours sa confirmation ; les photos vont dans « Supprimées récemment » pendant 30 jours). L'espace libéré s'affiche à la fin.
  - **Photos gardées** : accessible depuis les Réglages, avec une option **Réviser** qui relance le balayage uniquement sur ces photos et permet de les retirer.
  - Les éléments présents dans l'une ou l'autre liste sont **exclus des autres listes** (doublons, similaires, captures, etc.).
- **Personnalisation** :
  - Thème **Auto** (suit l'iPhone), **Clair** ou **Sombre**.
  - **Couleur d'accent** : **19 couleurs au choix** (bleu ciel par défaut, bleu iOS, cyan, turquoise, menthe, vert, émeraude, lime, jaune, ambre, orange, rouge corail, rouge, rose, magenta, violet, indigo, brun, ardoise). Chaque couleur s'adapte au thème clair ou sombre et calcule automatiquement une couleur de texte/icône lisible (contraste WCAG) sur les boutons, pastilles et onglets.
  - **Retour haptique** activable ou non.
  - **34 langues** intégrées (français, anglais, allemand, espagnol, italien, portugais, néerlandais, polonais, russe, ukrainien, turc, arabe, chinois simplifié et traditionnel, japonais, coréen, catalan, suédois, danois, norvégien, finnois, tchèque, slovaque, croate, roumain, hongrois, grec, hébreu, hindi, thaï, vietnamien, indonésien, malais) + « Système ».
  - Interface redessinée : cartes en profondeur, dégradés, boutons toujours lisibles (texte sur plusieurs lignes, jamais tronqué, jamais de texte en double), icônes et boutons centrés, contrôle segmenté, halos colorés discrets et retours au toucher.
  - Interface pensée pour VoiceOver et « Réduire les animations » respecté.

### Confidentialité

- **Aucune donnée collectée**, aucun compte, aucun traçage, aucune publicité.
- Toutes les analyses (empreintes, netteté, doublons, dates) sont calculées **sur votre iPhone**.
- Les photos ne sont **jamais** envoyées sur Internet.
- Les seules données enregistrées sont vos préférences et les identifiants des photos gardées ou à supprimer, stockés localement dans l'app.

Voir la [politique de confidentialité](docs/PRIVACY.md).

### Installation

Purio est distribué sous forme d'**IPA non signée** (iOS 15.0 ou plus récent, iPhone et iPad).

- **Source AltStore / SideStore** : ajoutez `https://anonymousdev-1.pages.dev/apps.json` dans vos sources, puis installez Purio et recevez ses mises à jour.
- **Téléchargement direct** : [purio-1.2.0.ipa](https://anonymousdev-1.pages.dev/purio-1.2.0.ipa).

Purio est un projet indépendant, sans lien avec Clever Cleaner ni avec Apple.

### Compiler depuis les sources

Prérequis : macOS avec Xcode 15 ou plus récent.

```bash
xcodebuild -project Purio.xcodeproj -scheme "Purio" -configuration Release \
  -sdk iphoneos -destination "generic/platform=iOS" \
  -archivePath "$RUNNER_TEMP/app.xcarchive" archive \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""
```

L'IPA non signée se fabrique ensuite en zippant `Payload/Purio.app` (sans `_CodeSignature`).

Sur GitHub : onglet **Actions → Build Purio IPA → Run workflow**. L'IPA non signée est publiée en artifact du run. Un tag `v*` déclenche aussi le build.

### Structure du projet

```
Purio/
  AppDelegate.swift, SceneDelegate.swift      Point d'entrée, routeur racine, lancement
  AppSettings.swift, ThemeManager.swift       Préférences, thème, accent, haptique, tri du jour
  LaunchSplashView.swift                      Animation du logo au démarrage
  DailyReminderManager.swift                  Rappel quotidien (notification locale), photos du jour
  DailyTriageViewController.swift             Page « Aujourd'hui, avant » et lancement du balayage
  Localization.swift, LocalizationTables*.swift   35 langues intégrées
  PhotoLibraryService.swift                   Accès Photos, vignettes, suppression
  LibraryStore.swift                          Listes « gardées » et « à supprimer »
  PhotoAnalyzer.swift                         Doublons, similaires, floues, dates
  AnalysisCenter.swift                        Analyse automatique en arrière-plan et cache partagé
  OnboardingViewController.swift              Premier lancement et autorisation
  TabBarController.swift                      Cinq onglets (Nettoyer, Balayage, À supprimer, Dates, Réglages)
  HomeViewController.swift                    Outils de nettoyage
  ReviewGridViewController.swift, PhotoViewerViewController.swift   Grille de sélection par outil et visionneuse plein écran
  SwipeSetupViewController.swift              Page Balayage (filtres, période)
  SwipeViewController.swift, SwipeCardView.swift   Balayage façon Tinder
  DateFinderViewController.swift, DateResultsViewController.swift   Par date
  DeleteListViewController.swift              Liste à supprimer et suppression
  KeptViewController.swift                    Photos gardées et révision
  SettingsViewController.swift, ThemeSelectionViewController.swift, LanguageSelectionViewController.swift
  Pickers.swift                               Feuilles mois / jour / plage
  UIComponents.swift, PhotoThumbnailCell.swift    Composants d'interface
```

### Notes techniques

- UIKit natif, en Swift 5, sans dépendance externe. Cible iOS 15.0, iPhone et iPad.
- **Photos** (PhotoKit) pour la lecture, les vignettes et la suppression. La suppression passe toujours par la confirmation système d'iOS ; les éléments vont dans « Supprimées récemment ».
- **Similaires** : empreinte perceptuelle différencielle (dHash 64 bits) sur vignette, distance de Hamming ≤ 8, comparaison limitée aux photos d'une même journée.
- **Floues** : variance du laplacien sur une vignette 64 px, seuil heuristique. À utiliser comme suggestion, pas comme vérité absolue.
- **Poids** : somme des tailles de ressources Photos ; estimé si l'information n'est pas disponible.

---

## English

Purio is a native, private, on-device photo library cleaner for iPhone. It finds exact duplicates, similar shots, screenshots, blurry photos, Live Photos and large videos, groups photos by day across every year or by day ranges across every year, and lets you keep or delete them Tinder-style. Nothing leaves your iPhone.

**Highlights**

- Full photo access requested on first launch, with clear guidance for limited or denied access.
- Automatic background analysis: at launch, Purio quietly computes exact duplicates, blurry photos and similar photos on-device. Every tool opens instantly with results — no more “Tap to analyze”.
- Similar photos: nothing is selected by default, you choose. Tap a photo to open a full-screen viewer (pinch and double-tap zoom, swipe between photos, video playback); tap the selection circle to select it directly.
- Cleanup tools: exact duplicates, similar photos (local perceptual hash), screenshots, blurry photos, Live Photos, videos sorted by size.
- Date finder: same day across all years (e.g. every May 1st) and day ranges across all years, results grouped by year with a Swipe button.
- Tinder-style swipe: full-screen photo or video with a centered play button to watch videos, pinch to zoom, swipe right to keep / left to add to the delete list, undo, progress and summary. Dedicated Swipe tab with filters (all random, photos, videos, screenshots, Live, by month, same day, date range). A Swipe button is also available directly in every tool menu (duplicates, similar, screenshots, blurry, Live, videos, date results).
- Daily swipe: on launch, if today's swipe is not done yet, a Today, years ago page offers to swipe the photos of today's day and month from previous years. Optional daily local notification at a chosen time (11:00 by default). A launch animation zooms the Purio logo to reveal the app.
- Persistent “To delete” list as a full tab in the bottom bar (always-visible trash icon with live counter badge), per-item removal, confirmation, space-freed summary; “Kept” list in Settings with a Review swipe. Items in either list are excluded from every other list.
- Customization: Auto / Light / Dark theme, 19 accent colors (sky blue by default) with automatic WCAG contrast for text and icons, haptics toggle, 34 languages.
- No account, no ads, no analytics, no network calls for your photos.

**Install**: add the source `https://anonymousdev-1.pages.dev/apps.json` in AltStore / SideStore, or download [purio-1.2.0.ipa](https://anonymousdev-1.pages.dev/purio-1.2.0.ipa). Unsigned IPA, iOS 15.0+.

**Build**: see the French section above or run the “Build Purio IPA” workflow from the Actions tab.

**Privacy**: see [docs/PRIVACY.md](docs/PRIVACY.md).

---

## Licence et crédits

© 2026 anonymousdev-1. Projet indépendant, sans affiliation avec Clever Cleaner, Apple, AltStore ou SideStore.
Icône et interface conçues pour Purio. Les traductions sont intégrées dans l'app.
