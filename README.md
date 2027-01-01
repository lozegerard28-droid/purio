<p align="center">
  <img src="Purio/Assets.xcassets/AppIcon.appiconset/icon-1024.png" width="128" alt="Icône de Purio">
</p>

<h1 align="center">Purio</h1>

<p align="center"><strong>Nettoyez vos photos. Gardez l'essentiel.</strong><br>
Application iPhone native de nettoyage de photothèque, 100 % locale et sans publicité.</p>

---

## Français

Purio analyse la photothèque de votre iPhone pour vous aider à faire de la place : doublons, photos presque identiques, captures d'écran, photos floues, Live Photos et grosses vidéos. Vous décidez de ce qui reste — rien n'est envoyé sur Internet.

**Version courante : 1.8.0 (build 10).**

### Nouveautés 1.8.0

- **Quoi de neuf** : après chaque mise à jour, un écran présente les nouveautés une seule fois, dans la langue choisie ; la ligne « Quoi de neuf » des Réglages permet de le revoir à tout moment. Pour une future version, ajouter une entrée dans `Purio/WhatsNew.swift` et ses traductions dans les tables de langue.
- **Annulation fidèle d'un balayage**, y compris depuis la grille de révision d'un mois.
- **Récapitulatif de fin de balayage défilant**, avec statistiques et bouton Partager.
- **Résultats par date et tri du jour** toujours à jour ; dates au format de la langue choisie.
- **Partage d'une photo** directement depuis la visionneuse.
- **Corrections** : meilleur contraste des boutons, analyse plus fiable des photos iCloud, heure du rappel dans la langue choisie et nombreux correctifs.

### Fonctions

- **Quoi de neuf** : à chaque mise à jour, un écran présente les nouveautés de la version installée dans la langue choisie (une seule fois), et reste accessible dans Réglages (Quoi de neuf). Le mécanisme compare le build installé au dernier build vu (`purio.whatsNewSeenBuild`) : une installation neuve ne l'affiche pas, une mise à jour l'affiche une fois, et les traductions sont dans les tables de langue habituelles.

- **Accès complet demandé au premier lancement** : un écran d'accueil explique le but de l'app, puis iOS demande l'accès à toutes les photos. Si l'accès est limité ou refusé, Purio explique comment l'activer dans Réglages.
- **Tutoriel de première installation** : à la toute première installation uniquement (après l'accueil et l'autorisation des photos), un tutoriel en 5 étapes présente le nettoyage, le balayage, la liste à supprimer, les dates et l'apparence. Il ne s'affiche jamais automatiquement pour les installations existantes ni aux lancements suivants ; on peut le revoir à tout moment dans Réglages (Revoir le tutoriel).
- **Doublons exacts** : les photos sont comparées par la **ressemblance des images** (empreinte perceptuelle proche et vignettes 16 px presque identiques, même proportions) — le poids du fichier n'est jamais utilisé, donc deux photos différentes de même poids ne sont jamais regroupées. Les vidéos sont regroupées par mêmes dimensions, même durée et même poids réel de fichier.
- **Démarrage éclair (vérification seulement)** : pendant l'écran du logo, Purio charge la photothèque, la compare à l'état enregistré au lancement précédent (photos ajoutées, supprimées ou modifiées), nettoie le cache des photos disparues et réenregistre l'état — aucune analyse d'image à cette étape. Le cache des tailles de fichiers est conservé d'un lancement à l'autre : seules les photos nouvelles ou modifiées sont relues dans Photos, et l'état est écrit en arrière-plan sans retarder l'ouverture. L'état est aussi enregistré à chaque modification ou suppression et à la mise en arrière-plan, pour que le lancement suivant n'ait qu'à comparer. **Les doublons, photos floues et photos similaires sont analysés pendant que l'app tourne**, en arrière-plan, de façon incrémentale : seules les photos nouvelles ou modifiées sont mesurées grâce au cache persistant par photo.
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
  - Compteur, barre de progression, **retour arrière** illimité et récapitulatif de fin. À la fin d'un mois, le récapitulatif propose **Mois précédent** et **Mois suivant** (selon les mois présents dans la photothèque) pour enchaîner directement sur le mois voisin dans l'ordre de la liste de l'app, du plus récent au plus ancien : **Mois suivant** ouvre le mois plus ancien (décembre → novembre) et **Mois précédent** le mois plus récent (décembre → janvier) ; le bouton **Mois suivant** est mis en avant avec le dégradé de couleur.
  - Onglet **Balayage** repensé : grand titre avec le poids total de la photothèque et l'état « Prêt à balayer », carrousel de catégories avec vraie miniature et anneau de progression (Aléatoire, Photos, Vidéos, Captures, Live, Gardées, Même jour, Plage), liste par mois avec vignette, « X sur Y triés » et anneau ou coche « Trié », et barre flottante en bas (sélection à supprimer avec poids et bouton Supprimer, ou lancement rapide « Tout balayer »). Un mois entièrement trié s'ouvre en grille de révision.
  - Bouton **Balayer** directement dans chaque menu (doublons, similaires, captures d'écran, photos floues, Live Photos, vidéos et résultats par date) pour trier la liste sans changer d'onglet.
- **Tri du jour** :
  - Au démarrage, si le tri du jour n'a pas été fait aujourd'hui, une page **Aujourd'hui, avant** propose de trier les photos du jour et du mois actuels prises lors des **années précédentes** (par exemple le 31 décembre 2025, 2024…).
  - Un bouton principal « Trier les photos d'aujourd'hui, avant » lance le balayage de ces photos ; « Plus tard » reporte au prochain démarrage. Le tri est aussi accessible depuis l'Accueil et les Réglages.
  - **Rappel quotidien** facultatif : une notification locale chaque jour à l'heure choisie (**11:00 par défaut**) pour penser au tri du jour. Tout se passe sur l'iPhone.
- **Écran de démarrage** : le logo Purio zoome sur le fond fluide tricolore, avec un voile clair en mode clair et un voile sombre en mode sombre. Une barre de progression fluide et un petit spinner animent l'attente : la progression est **plus longue** (environ 4,6 à 5 s) avec de **vraies pauses** autour du quart, de la moitié et des trois quarts, sans jamais se figer. Quand le démarrage est prêt, la barre **accélère doucement**, termine sa course jusqu'au bout et l'app s'ouvre ; s'il prend plus de temps, la barre attend près du bout puis termine en douceur. Sous la barre, un message d'encouragement change uniquement toutes les 3 à 4 secondes, en fondu enchaîné (« C'est parti… », « On s'occupe de tout… », « Presque là… », « Dernière ligne droite… ») et s'affiche dans la langue choisie, avec des expressions propres à chacune des 34 langues. Changement instantané si « Réduire les animations » est actif.
- **Deux listes persistantes** :
  - **À supprimer** : chaque photo balayée à gauche s'y ajoute. C'est un **onglet à part entière** de la barre du bas (icône corbeille toujours visible, avec pastille de compteur en temps réel). Vous pouvez retirer un élément, vider la liste ou tout supprimer (iOS demande toujours sa confirmation ; les photos vont dans « Supprimées récemment » pendant 30 jours). L'espace libéré s'affiche à la fin.
  - **Photos gardées** : accessible depuis les Réglages, avec une option **Réviser** qui relance le balayage uniquement sur ces photos et permet de les retirer.
  - Les éléments présents dans l'une ou l'autre liste sont **exclus des autres listes** (doublons, similaires, captures, etc.).
- **Personnalisation** :
  - Thème **Auto** (suit l'iPhone), **Clair** ou **Sombre**.
  - **Fond fluide** : choisissez un **dégradé de trois couleurs** (pastilles avec sélecteur de couleur iOS) ou une **couleur unique**, plus une palette préréglée (Aurore par défaut, Lagune, Coucher de soleil, Printemps, Bonbon, Nuit). Les couleurs composent un fond animé calme derrière un halo de brume légère. **En mode clair**, le trio est adouci en pastel et un **voile laiteux clair** protège la lisibilité ; **en mode sombre**, un **voile profond foncé** fait ressortir les cartes translucides.
  - **Boutons et accents** : reprenez la palette du fond ou choisissez une **couleur distincte** pour les boutons et les accents, puis réglez l'**opacité de la couleur des boutons** (30 % à 100 %). Le texte et les icônes des boutons s'adaptent automatiquement pour rester lisibles.
  - Le sélecteur de couleur est fluide et ne bloque plus l'app (correctif de l'écran blanc au changement de couleur).
  - **Retour haptique** activable ou non.
  - **Retour haptique** activable ou non.
  - **34 langues** intégrées (français, anglais, allemand, espagnol, italien, portugais, néerlandais, polonais, russe, ukrainien, turc, arabe, chinois simplifié et traditionnel, japonais, coréen, catalan, suédois, danois, norvégien, finnois, tchèque, slovaque, croate, roumain, hongrois, grec, hébreu, hindi, thaï, vietnamien, indonésien, malais) + « Système ».
  - Interface redessinée : cartes en profondeur, dégradés fluides, boutons toujours lisibles (texte sur plusieurs lignes, jamais tronqué, jamais de texte en double), icônes et boutons centrés, contrôle segmenté et retours au toucher. Mise en page adaptée à toutes les tailles d'écran (iPhone SE, mini, Pro Max, iPad) avec largeur de lecture confortable sur grand écran.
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
- **Téléchargement direct** : [purio-1.8.0.ipa](https://anonymousdev-1.pages.dev/purio-1.8.0.ipa).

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
- **Doublons de photos** : empreinte perceptuelle différencielle (dHash 64 bits) à distance ≤ 6 bits, proportions équivalentes (écart ≤ 2 %) et vignettes 16 px en niveaux de gris presque identiques (écart moyen ≤ 6 niveaux sur 255) ; le poids du fichier n'est jamais utilisé.
- **Similaires** : empreinte perceptuelle différencielle (dHash 64 bits) sur vignette, distance de Hamming ≤ 8, comparaison limitée aux photos d'une même journée.
- **Floues** : variance du laplacien sur une vignette 64 px, seuil heuristique. À utiliser comme suggestion, pas comme vérité absolue.
- **Poids** : somme des tailles de ressources Photos ; estimé si l'information n'est pas disponible.

---

## English

Purio is a native, private, on-device photo library cleaner for iPhone. It finds exact duplicates, similar shots, screenshots, blurry photos, Live Photos and large videos, groups photos by day across every year or by day ranges across every year, and lets you keep or delete them Tinder-style. Nothing leaves your iPhone.

**Current version: 1.8.0 (build 10).**

**What's New in 1.8.0**: a What's New screen after each update (shown once, in the chosen language, also available in Settings), undo the last action in the delete list or kept photos, a scrollable end-of-swipe summary with stats and sharing, date results and daily triage kept up to date with dates in the chosen language, photo sharing from the viewer, and fixes (button contrast, iCloud photo analysis, reminder time language). To add a future release, add an entry in `Purio/WhatsNew.swift` and its translations in the language tables.

**Highlights**

- Full photo access requested on first launch, with clear guidance for limited or denied access.
- Fast startup (state check only): during the logo screen, Purio loads the photo library, compares it with the state saved at the previous launch (added, removed or changed photos), cleans removed photos from the cache and saves the new state — no image analysis at this step. File sizes are cached between launches, so only new or modified photos are read from Photos, and the state is written in the background without delaying the reveal. The state is also saved on every change or deletion and when the app goes to background, so the next launch only compares. **Duplicates, blurry photos and similar photos are analysed while the app is running**, in the background and incrementally: only new or modified photos are measured thanks to the persistent per-photo cache.
- Similar photos: nothing is selected by default, you choose. Tap a photo to open a full-screen viewer (pinch and double-tap zoom, swipe between photos, video playback); tap the selection circle to select it directly.
- **First-install tutorial**: on the very first installation only (after the welcome page and photo access), a 5-step tutorial introduces cleaning, swiping, the delete list, dates and appearance. It never shows automatically for existing installs or later launches; it can be replayed anytime in Settings (Replay tutorial).
- Cleanup tools: exact duplicates (photos compared by image resemblance — close perceptual hash and nearly identical 16 px grayscale thumbnails, same proportions; file size is never used, so two different photos with the same size are never grouped — videos grouped by same dimensions, duration and real file size), similar photos (local perceptual hash), screenshots, blurry photos, Live Photos, videos sorted by size.
- Date finder: same day across all years (e.g. every May 1st) and day ranges across all years, results grouped by year with a Swipe button.
- Tinder-style swipe: full-screen photo or video with a centered play button to watch videos, pinch to zoom, swipe right to keep / left to add to the delete list, undo, progress and summary. At the end of a month, the summary offers **Previous month** and **Next month** (when they exist in the photo library) to continue straight to the neighbouring month in the app's list order, newest to oldest: **Next month** opens the older month (December → November) and **Previous month** the more recent month (December → January); the **Next month** button is highlighted with the colour gradient. The redesigned Swipe tab is a dashboard: big title with total size and “Ready to swipe” status, a horizontal carousel of swipe categories with real thumbnails and progress rings (Random, Photos, Videos, Screenshots, Live, Kept, Same day, Date range), a month list with thumbnail, “X of Y sorted” and a ring or “Sorted” checkmark, and a floating bottom bar (selection to delete with size and Delete button, or quick “Swipe all”). A fully sorted month opens a review grid. A Swipe button is also available directly in every tool menu.
- Daily swipe: on launch, if today's swipe is not done yet, a Today, years ago page offers to swipe the photos of today's day and month from previous years. Optional daily local notification at a chosen time (11:00 by default). A launch animation zooms the Purio logo to reveal the app.
- Persistent “To delete” list as a full tab in the bottom bar (always-visible trash icon with live counter badge), per-item removal, confirmation, space-freed summary; “Kept” list in Settings with a Review swipe. Items in either list are excluded from every other list.
- Launch screen: the Purio logo zooms over the tricolour fluid background, with a light veil in Light mode and a dark veil in Dark mode. A fluid progress bar and a small spinner animate the wait: the progression is **longer** (about 4.6 to 5 s) with **real pauses** around the quarter, half and three-quarter marks, never freezing. Once startup is ready, the bar **accelerates gently**, finishes its course to the end and the app opens; if startup takes longer, the bar waits near the end then finishes smoothly. Below the bar, an encouragement message changes only every 3 to 4 seconds, with a cross-dissolve fade (“Here we go…”, “We're on it…”, “Almost there…”, “Home stretch…”) in the chosen language, with wording tailored to each of the 34 languages. Instant change when Reduce Motion is on.
- Customization: Auto / Light / Dark theme, **fluid background** with either a **three-colour gradient** or a **single colour** (pick colours or a preset palette, default Dawn: sky blue, turquoise, apricot) with a calm animated blend behind a light mist halo. In Light mode the trio is softened into pastels under a milky light veil; in Dark mode a deep dark veil makes translucent cards stand out. **Buttons and accents** can reuse the background palette or use a **distinct colour**, with a **button colour opacity** slider (30 % to 100 %); button text and icons adapt automatically for contrast. The colour picker is smooth and no longer freezes the app (white-screen fix). Haptics toggle, 34 languages. Layout adapts to every screen size (iPhone SE, mini, Pro Max, iPad).
- No account, no ads, no analytics, no network calls for your photos.

**Install**: add the source `https://anonymousdev-1.pages.dev/apps.json` in AltStore / SideStore, or download [purio-1.8.0.ipa](https://anonymousdev-1.pages.dev/purio-1.8.0.ipa). Unsigned IPA, iOS 15.0+.

**Build**: see the French section above or run the “Build Purio IPA” workflow from the Actions tab.

**Privacy**: see [docs/PRIVACY.md](docs/PRIVACY.md).

---

## Licence et crédits

© 2026 anonymousdev-1. Projet indépendant, sans affiliation avec Clever Cleaner, Apple, AltStore ou SideStore.
Icône et interface conçues pour Purio. Les traductions sont intégrées dans l'app.
