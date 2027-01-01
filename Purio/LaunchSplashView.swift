//
//  LaunchSplashView.swift
//  Purio
//
//  Écran de démarrage (logo) : fond fluide tricolore avec voile clair/sombre,
//  logo qui zoome, barre de progression fluide avec de vraies pauses autour
//  du quart, de la moitié et des trois quarts, petit spinner et message
//  d'encouragement traduit dans la langue choisie. La progression est longue
//  (plusieurs secondes) pour couvrir le chargement réel ; quand le démarrage
//  est prêt, la barre accélère doucement, termine sa course jusqu'au bout et
//  l'app s'ouvre. Si le démarrage prend plus de temps, la barre attend près
//  du bout sans se figer puis termine en douceur.
//  Respecte « Réduire les animations » (simple fondu court, barre conservée).
//

import UIKit

/// Barre de progression fine du démarrage : piste translucide + remplissage
/// en dégradé fluide tricolore.
private final class SplashProgressBar: UIView {

    private let fill = UIView()
    private let gradient = CAGradientLayer()
    private let trackWidth: CGFloat
    private var fillWidth: NSLayoutConstraint?
    private var fraction: CGFloat = 0

    init(width: CGFloat) {
        trackWidth = width
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        isUserInteractionEnabled = false
        backgroundColor = UIColor.white.withAlphaComponent(0.24)
        layer.cornerRadius = 3
        layer.cornerCurve = .continuous
        clipsToBounds = true

        fill.translatesAutoresizingMaskIntoConstraints = false
        fill.isUserInteractionEnabled = false
        fill.layer.cornerRadius = 3
        fill.layer.cornerCurve = .continuous
        fill.layer.masksToBounds = true
        gradient.startPoint = CGPoint(x: 0.0, y: 0.5)
        gradient.endPoint = CGPoint(x: 1.0, y: 0.5)
        gradient.colors = ThemeManager.shared.fluidGradientColors
        fill.layer.addSublayer(gradient)
        addSubview(fill)

        let width = fill.widthAnchor.constraint(equalToConstant: 0)
        fillWidth = width
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: trackWidth),
            heightAnchor.constraint(equalToConstant: 6),
            fill.leadingAnchor.constraint(equalTo: leadingAnchor),
            fill.topAnchor.constraint(equalTo: topAnchor),
            fill.bottomAnchor.constraint(equalTo: bottomAnchor),
            width
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradient.frame = fill.bounds
        gradient.cornerRadius = 3
    }

    func setTrackColor(_ color: UIColor) {
        backgroundColor = color
    }

    func setProgress(_ value: Double, animated: Bool) {
        let clamped = CGFloat(min(max(value, 0), 1))
        fraction = clamped
        fillWidth?.constant = trackWidth * clamped
        if animated, ThemeManager.shared.animationsEnabled {
            UIView.animate(withDuration: 0.28, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                self.layoutIfNeeded()
            }
        } else {
            layoutIfNeeded()
        }
    }

    func refreshColors() {
        gradient.colors = ThemeManager.shared.fluidGradientColors
    }
}

final class LaunchSplashView: UIView {

    private let backdropLayer = CAGradientLayer()
    private let veilLayer = CAGradientLayer()
    private let glowLayer = CAGradientLayer()
    private let contentStack = UIStackView()
    private let logoContainer = UIView()
    private let titleLabel = UILabel()
    private let taglineLabel = UILabel()
    private let stageLabel = UILabel()
    private let encourageLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let progressBar = SplashProgressBar(width: 200)

    private var didFinish = false
    private var didReveal = false

    // Initialisation réelle (vérification de la photothèque + état enregistré).
    private var initFinished = false

    // Moteur d'affichage de la barre (chorégraphié, toujours en mouvement).
    private var displayProgress: Double = 0
    private var displayFinished = false
    private var timer: Timer?

    // Horloge de la chorégraphie : elle avance à vitesse normale tant que le
    // démarrage n'est pas prêt, puis accélère doucement une fois qu'il l'est.
    private var crawlClock: CFTimeInterval = 0
    private var lastTickTime: CFTimeInterval = 0
    private var crawlRate: Double = 1
    private var crawlFinishedAt: CFTimeInterval = 0
    private var settleStartAt: CFTimeInterval?
    private var settleBase: Double = 0

    private var onComplete: (() -> Void)?

    // Réglages de la fin de la chorégraphie (montée douce vers 100 %).
    private var settleDuration: CFTimeInterval = 0.55
    private var crawlTarget: Double = 0.97
    /// Accélération de la chorégraphie quand le démarrage est prêt.
    private let readyRate: Double = 1.5
    private static let revealDelay: CFTimeInterval = 0.03
    private static let revealDuration: CFTimeInterval = 0.30

    // Pauses aléatoires autour du quart, de la moitié et des trois quarts.
    private struct SlowZone {
        let center: Double
        let halfWidth: Double
        let depth: Double
    }
    private var slowZones: [SlowZone] = []
    private var crawlDuration: CFTimeInterval = 4.8
    /// Table du temps cumulé normalisé (0 à 1) pour chaque pas de progression.
    private var crawlTable: [Double] = []
    private var encouragementStep = 0
    /// V1.7.0 : horodatage du prochain changement du message (toutes les 3 à 4 s).
    private var nextEncouragementChangeAt: CFTimeInterval = 0

    /// Délai réel entre deux messages d'encouragement (3 à 4 secondes).
    private static let encouragementInterval: ClosedRange<CFTimeInterval> = 3.0...4.0

    /// Messages d'encouragement affichés sous la barre, du départ à l'arrivée.
    private static let encouragementKeys = [
        "C'est parti…",
        "On s'occupe de tout…",
        "Presque là…",
        "Dernière ligne droite…"
    ]

    override init(frame: CGRect) {
        super.init(frame: frame)
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        isUserInteractionEnabled = true
        clipsToBounds = true

        let theme = ThemeManager.shared
        let dark = theme.isDark
        let rawColors = theme.backgroundColors
        let fallback: [UIColor] = [
            UIColor(red: 0.38, green: 0.78, blue: 1.00, alpha: 1),
            UIColor(red: 0.16, green: 0.62, blue: 0.98, alpha: 1),
            UIColor(red: 0.05, green: 0.42, blue: 0.90, alpha: 1)
        ]
        let colors = rawColors.count == 3 ? rawColors : fallback
        // En clair, le trio est adouci en pastel comme le fond général de l'app.
        let displayColors: [UIColor] = dark ? colors : colors.map { Self.blend($0, with: .white, amount: 0.46) }

        backdropLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        backdropLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        backdropLayer.colors = displayColors.map { $0.cgColor }
        layer.addSublayer(backdropLayer)

        // Voile : sombre en mode sombre, clair et laiteux en mode clair.
        veilLayer.startPoint = CGPoint(x: 0.5, y: 0.0)
        veilLayer.endPoint = CGPoint(x: 0.5, y: 1.0)
        if dark {
            veilLayer.colors = [
                UIColor.black.withAlphaComponent(0.46).cgColor,
                UIColor.black.withAlphaComponent(0.26).cgColor,
                UIColor.black.withAlphaComponent(0.54).cgColor
            ]
        } else {
            veilLayer.colors = [
                UIColor.white.withAlphaComponent(0.62).cgColor,
                UIColor.white.withAlphaComponent(0.40).cgColor,
                UIColor.white.withAlphaComponent(0.66).cgColor
            ]
        }
        layer.addSublayer(veilLayer)

        glowLayer.type = .radial
        glowLayer.startPoint = CGPoint(x: 0.5, y: 0.5)
        glowLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        glowLayer.colors = [
            UIColor.white.withAlphaComponent(dark ? 0.26 : 0.36).cgColor,
            UIColor.white.withAlphaComponent(0).cgColor
        ]
        layer.addSublayer(glowLayer)

        let foreground: UIColor = dark ? .white : UIColor(white: 0.08, alpha: 1)

        // Logo
        logoContainer.translatesAutoresizingMaskIntoConstraints = false
        logoContainer.layer.cornerRadius = 30
        logoContainer.layer.cornerCurve = .continuous
        logoContainer.layer.shadowColor = UIColor.black.cgColor
        logoContainer.layer.shadowOpacity = dark ? 0.32 : 0.18
        logoContainer.layer.shadowRadius = 24
        logoContainer.layer.shadowOffset = CGSize(width: 0, height: 14)
        logoContainer.layer.shadowPath = UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: 124, height: 124), cornerRadius: 30).cgPath

        if let logo = PurioAssets.logo {
            let imageView = UIImageView(image: logo)
            imageView.translatesAutoresizingMaskIntoConstraints = false
            imageView.contentMode = .scaleAspectFill
            imageView.clipsToBounds = true
            imageView.layer.cornerRadius = 30
            imageView.layer.cornerCurve = .continuous
            logoContainer.addSubview(imageView)
            NSLayoutConstraint.activate([
                imageView.topAnchor.constraint(equalTo: logoContainer.topAnchor),
                imageView.bottomAnchor.constraint(equalTo: logoContainer.bottomAnchor),
                imageView.leadingAnchor.constraint(equalTo: logoContainer.leadingAnchor),
                imageView.trailingAnchor.constraint(equalTo: logoContainer.trailingAnchor)
            ])
        } else {
            let gradient = CAGradientLayer()
            gradient.frame = CGRect(x: 0, y: 0, width: 124, height: 124)
            gradient.cornerRadius = 30
            gradient.cornerCurve = .continuous
            gradient.colors = [
                UIColor.white.withAlphaComponent(0.98).cgColor,
                UIColor(white: 0.90, alpha: 1).cgColor
            ]
            gradient.startPoint = CGPoint(x: 0, y: 0)
            gradient.endPoint = CGPoint(x: 1, y: 1)
            logoContainer.layer.addSublayer(gradient)
            let icon = UIImageView(image: UIImage(systemName: "photo.on.rectangle.angled",
                                                  withConfiguration: UIImage.SymbolConfiguration(pointSize: 56, weight: .semibold)))
            icon.translatesAutoresizingMaskIntoConstraints = false
            icon.tintColor = theme.accentForegroundColor
            icon.contentMode = .center
            logoContainer.addSubview(icon)
            NSLayoutConstraint.activate([
                icon.centerXAnchor.constraint(equalTo: logoContainer.centerXAnchor),
                icon.centerYAnchor.constraint(equalTo: logoContainer.centerYAnchor)
            ])
        }

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "Purio"
        titleLabel.font = ThemeManager.roundedFont(size: 34, weight: .bold)
        titleLabel.textColor = foreground
        titleLabel.textAlignment = .center

        taglineLabel.translatesAutoresizingMaskIntoConstraints = false
        taglineLabel.text = L("Vos photos, en pleine clarté.")
        taglineLabel.font = ThemeManager.roundedFont(size: 15, weight: .medium)
        taglineLabel.textColor = foreground.withAlphaComponent(0.86)
        taglineLabel.textAlignment = .center
        taglineLabel.numberOfLines = 0

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = foreground.withAlphaComponent(0.92)
        spinner.hidesWhenStopped = true
        spinner.startAnimating()

        progressBar.setTrackColor(foreground.withAlphaComponent(0.18))

        stageLabel.translatesAutoresizingMaskIntoConstraints = false
        stageLabel.text = L("Préparation…")
        stageLabel.font = ThemeManager.roundedFont(size: 12.5, weight: .medium)
        stageLabel.textColor = foreground.withAlphaComponent(0.76)
        stageLabel.textAlignment = .center
        stageLabel.numberOfLines = 0

        encourageLabel.translatesAutoresizingMaskIntoConstraints = false
        encourageLabel.text = Self.encouragement(at: 0)
        encourageLabel.font = ThemeManager.roundedFont(size: 14.5, weight: .semibold)
        encourageLabel.textColor = foreground.withAlphaComponent(0.95)
        encourageLabel.textAlignment = .center
        encourageLabel.numberOfLines = 0

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.alignment = .center
        contentStack.spacing = 8
        contentStack.addArrangedSubview(logoContainer)
        contentStack.setCustomSpacing(22, after: logoContainer)
        contentStack.addArrangedSubview(titleLabel)
        contentStack.setCustomSpacing(4, after: titleLabel)
        contentStack.addArrangedSubview(taglineLabel)
        contentStack.setCustomSpacing(20, after: taglineLabel)
        contentStack.addArrangedSubview(spinner)
        contentStack.setCustomSpacing(6, after: spinner)
        contentStack.addArrangedSubview(progressBar)
        contentStack.setCustomSpacing(9, after: progressBar)
        contentStack.addArrangedSubview(encourageLabel)
        contentStack.setCustomSpacing(3, after: encourageLabel)
        contentStack.addArrangedSubview(stageLabel)
        addSubview(contentStack)

        NSLayoutConstraint.activate([
            logoContainer.widthAnchor.constraint(equalToConstant: 124),
            logoContainer.heightAnchor.constraint(equalToConstant: 124),
            contentStack.centerXAnchor.constraint(equalTo: centerXAnchor),
            contentStack.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -12),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 28),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -28),
            taglineLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 300)
        ])

        // Plan de montée propre à ce lancement (pauses aléatoires).
        makeCrawlPlan()

        // État de départ de l'animation : logo réduit et invisible, textes en attente.
        if ThemeManager.shared.animationsEnabled {
            logoContainer.transform = CGAffineTransform(scaleX: 0.55, y: 0.55)
            logoContainer.alpha = 0
            contentStack.arrangedSubviews.dropFirst().forEach {
                $0.alpha = 0
                $0.transform = CGAffineTransform(translationX: 0, y: 10)
            }
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        timer?.invalidate()
    }

    private static func blend(_ color: UIColor, with target: UIColor, amount: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 1
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 1
        guard color.getRed(&r1, green: &g1, blue: &b1, alpha: &a1),
              target.getRed(&r2, green: &g2, blue: &b2, alpha: &a2) else { return color }
        let t = min(max(amount, 0), 1)
        return UIColor(red: r1 + (r2 - r1) * t,
                       green: g1 + (g2 - g1) * t,
                       blue: b1 + (b2 - b1) * t,
                       alpha: a1 + (a2 - a1) * t)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        backdropLayer.frame = bounds
        veilLayer.frame = bounds
        glowLayer.frame = CGRect(x: bounds.midX - 240, y: bounds.midY - 360, width: 480, height: 480)
    }

    // MARK: - Présentation

    /// Affiche l'écran de démarrage et renvoie l'instance pour brancher la progression.
    @discardableResult
    static func present(in window: UIWindow, completion: (() -> Void)? = nil) -> LaunchSplashView {
        let splash = LaunchSplashView(frame: window.bounds)
        splash.onComplete = completion
        window.addSubview(splash)
        window.bringSubviewToFront(splash)
        // Laisse une première image s'afficher avant de lancer les animations.
        DispatchQueue.main.async {
            splash.animate()
        }
        return splash
    }

    // MARK: - Progression

    /// Met à jour l'étape réelle (appelé sur le thread principal). La barre suit
    /// sa chorégraphie fluide ; la progression réelle sert de repère.
    func setProgress(_ value: Double, stage: String) {
        let clamped = min(max(value, 0), 1)
        if clamped < 0.999, !displayFinished, !stage.isEmpty, stage != L("Prêt") {
            stageLabel.text = stage
        }
    }

    /// La vérification de démarrage est terminée : la barre termine sa course
    /// en douceur (ou accélère si la chorégraphie n'est pas finie) puis l'app
    /// est révélée.
    func completeInitialization() {
        guard !initFinished else { return }
        initFinished = true
    }

    private func startTimerIfNeeded() {
        guard timer == nil else { return }
        let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    /// Prépare la montée propre à ce lancement : trois pauses nettes,
    /// centrées au hasard autour de 25 %, 50 % et 75 %, plus longues que la
    /// normale (la barre ralentit fortement sans jamais se figer). La durée
    /// totale est volontairement longue (environ 4,6 à 5 s ; plus courte si
    /// « Réduire les animations » est actif) pour que le chargement réel se
    /// fasse pendant la progression et non après la barre.
    private func makeCrawlPlan() {
        let animations = ThemeManager.shared.animationsEnabled
        let anchors: [Double] = [0.25, 0.50, 0.75]
        let halfWidth = animations ? Double.random(in: 0.066...0.084) : 0.055
        let depth = animations ? Double.random(in: 0.88...0.93) : 0.68
        slowZones = anchors.map { anchor in
            let center = min(max(anchor + Double.random(in: -0.035...0.035), 0.12), 0.88)
            return SlowZone(center: center, halfWidth: halfWidth, depth: depth)
        }
        crawlDuration = animations ? Double.random(in: 4.6...5.0) : Double.random(in: 1.8...2.1)
        settleDuration = animations ? 0.55 : 0.22
        crawlRate = 1
        crawlClock = 0

        // Intègre 1 / vitesse le long de la barre : le temps cumulé obtenu
        // sert de table de correspondance temps → progression.
        let steps = 500
        var cumulative = [Double](repeating: 0, count: steps + 1)
        let dp = 1.0 / Double(steps)
        var integral = 0.0
        for step in 1...steps {
            let p = (Double(step) - 0.5) * dp
            integral += dp / Self.speedFactor(at: p, zones: slowZones)
            cumulative[step] = integral
        }
        let total = max(integral, 0.0001)
        crawlTable = cumulative.map { $0 / total }
    }

    /// Vitesse relative de la barre à une progression donnée : 1 hors des
    /// zones ralenties, jusqu'à (1 - profondeur) au centre (bosse en cosinus).
    private static func speedFactor(at progress: Double, zones: [SlowZone]) -> Double {
        var reduction = 0.0
        for zone in zones {
            let distance = abs(progress - zone.center) / zone.halfWidth
            if distance < 1 {
                let bump = 0.5 * (1 + cos(Double.pi * distance))
                reduction = max(reduction, zone.depth * bump)
            }
        }
        return max(1 - reduction, 0.08)
    }

    /// Progression (plafonnée à la cible du crawl) pour un temps de
    /// chorégraphie écoulé depuis le départ.
    private func crawlProgress(at elapsed: CFTimeInterval) -> Double {
        guard crawlTable.count > 1 else {
            return min(max(elapsed / crawlDuration, 0), 1) * crawlTarget
        }
        let target = min(max(elapsed / crawlDuration, 0), 1)
        var low = 0
        var high = crawlTable.count - 1
        while high - low > 1 {
            let mid = (low + high) / 2
            if crawlTable[mid] <= target {
                low = mid
            } else {
                high = mid
            }
        }
        let t0 = crawlTable[low]
        let t1 = crawlTable[high]
        let span = max(t1 - t0, 0.0000001)
        let fraction = min(max((target - t0) / span, 0), 1)
        let progress = (Double(low) + fraction) / Double(crawlTable.count - 1)
        return min(progress, 1) * crawlTarget
    }

    private static func encouragement(at index: Int) -> String {
        let clamped = min(max(index, 0), encouragementKeys.count - 1)
        return L(encouragementKeys[clamped])
    }

    /// V1.7.0 : le message sous la barre ne change que toutes les 3 à 4 secondes
    /// (minuterie réelle), en fondu enchaîné ; il ne dépend plus des paliers de la barre.
    private func updateEncouragementIfNeeded(now: CFTimeInterval) {
        guard !displayFinished else { return }
        if nextEncouragementChangeAt == 0 {
            nextEncouragementChangeAt = now + Double.random(in: Self.encouragementInterval)
            return
        }
        guard now >= nextEncouragementChangeAt else { return }
        nextEncouragementChangeAt = now + Double.random(in: Self.encouragementInterval)
        let next = (encouragementStep + 1) % Self.encouragementKeys.count
        encouragementStep = next
        let text = Self.encouragement(at: next)
        guard ThemeManager.shared.animationsEnabled else {
            encourageLabel.text = text
            return
        }
        UIView.transition(with: encourageLabel, duration: 0.45,
                          options: [.transitionCrossDissolve, .allowUserInteraction]) {
            self.encourageLabel.text = text
        }
    }

    private static func smoothStep(_ p: Double) -> Double {
        let x = min(max(p, 0), 1)
        return x * x * (3 - 2 * x)
    }

    private func tick() {
        guard !displayFinished else { return }
        let now = CACurrentMediaTime()
        if lastTickTime == 0 { lastTickTime = now }
        let delta = max(0, now - lastTickTime)
        lastTickTime = now
        updateEncouragementIfNeeded(now: now)

        // La chorégraphie avance à vitesse normale ; dès que le démarrage est
        // prêt, elle accélère progressivement pour terminer plus tôt, sans
        // sauter les pauses déjà faites.
        let wantedRate = (initFinished && crawlClock < crawlDuration) ? readyRate : 1.0
        if delta > 0 {
            crawlRate += (wantedRate - crawlRate) * min(1, delta * 4.0)
            if crawlClock < crawlDuration {
                crawlClock = min(crawlDuration, crawlClock + delta * crawlRate)
            }
        }

        var value = displayProgress
        if crawlClock < crawlDuration {
            value = max(displayProgress, crawlProgress(at: crawlClock))
        } else if !initFinished {
            // Le travail réel prend plus de temps que la barre : elle attend
            // tout près du bout en avançant à peine, sans jamais se figer.
            if crawlFinishedAt == 0 { crawlFinishedAt = now }
            let creep = crawlTarget + min(0.012, (now - crawlFinishedAt) * 0.0005)
            value = max(displayProgress, creep)
        } else {
            // Le démarrage est prêt : la barre termine sa course en douceur
            // (montée régulière jusqu'à 100 %), puis l'app s'ouvre.
            if settleStartAt == nil {
                settleStartAt = now
                settleBase = max(displayProgress, crawlTarget)
            }
            let elapsed = now - (settleStartAt ?? now)
            let p = min(max(elapsed / settleDuration, 0), 1)
            value = max(displayProgress, settleBase + (1 - settleBase) * Self.smoothStep(p))
            if p >= 1 { value = 1 }
        }

        value = min(max(value, 0), 1)
        if value > displayProgress + 0.0001 || value >= 1 {
            displayProgress = value
            progressBar.setProgress(displayProgress, animated: false)
        }
        if displayProgress >= 0.999 {
            displayFinished = true
            stopTimer()
            spinner.stopAnimating()
            progressBar.setProgress(1, animated: false)
            stageLabel.text = L("Prêt")
            revealIfReady()
        }
    }

    private func animate() {
        startTimerIfNeeded()
        spinner.startAnimating()

        if !ThemeManager.shared.animationsEnabled {
            // Réduire les animations : simple fondu court, sans zoom.
            alpha = 0
            UIView.animate(withDuration: 0.22, animations: { self.alpha = 1 })
            return
        }

        // 1. Le logo jaillit au centre (ressort naturel, vif).
        UIView.animate(withDuration: 0.52, delay: 0.03,
                       usingSpringWithDamping: 0.72, initialSpringVelocity: 0.55,
                       options: [.curveEaseOut, .allowUserInteraction]) {
            self.logoContainer.transform = .identity
            self.logoContainer.alpha = 1
        }

        // 2. Le titre, la signature, le spinner, la barre et le message apparaissent en douceur.
        UIView.animate(withDuration: 0.30, delay: 0.16,
                       options: [.curveEaseOut, .allowUserInteraction]) {
            self.contentStack.arrangedSubviews.dropFirst().forEach {
                $0.alpha = 1
                $0.transform = .identity
            }
        }
    }

    private func revealIfReady() {
        guard displayFinished, initFinished, !didReveal else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.revealDelay) { [weak self] in
            self?.revealNow()
        }
    }

    private func revealNow() {
        guard !didReveal, displayFinished else { return }
        didReveal = true

        guard ThemeManager.shared.animationsEnabled else {
            UIView.animate(withDuration: 0.24, animations: { self.alpha = 0 }) { _ in
                self.finish()
            }
            return
        }

        // Le logo zoome et l'écran se dissout pour révéler l'app.
        UIView.animate(withDuration: Self.revealDuration, delay: 0,
                       options: [.curveEaseIn, .allowUserInteraction]) {
            self.logoContainer.transform = CGAffineTransform(scaleX: 2.0, y: 2.0)
            for view in self.contentStack.arrangedSubviews.dropFirst() {
                view.alpha = 0
            }
            self.alpha = 0
        } completion: { _ in
            self.finish()
        }
    }

    private func finish() {
        guard !didFinish else { return }
        didFinish = true
        stopTimer()
        spinner.stopAnimating()
        removeFromSuperview()
        let callback = onComplete
        onComplete = nil
        callback?()
    }
}
