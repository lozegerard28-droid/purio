//
//  SwipeViewController.swift
//  Purio
//
//  Balayage façon Tinder : une photo ou une vidéo à la fois.
//  Droite = garder, gauche = ajouter à la liste « À supprimer ».
//  Retour arrière possible, zoom par pincement, compteur et progression.
//

import UIKit

final class SwipeViewController: UIViewController, ThemeRefreshable, UIGestureRecognizerDelegate {

    enum Mode {
        case normal
        case reviewKept
    }

    private let items: [MediaItem]
    private let mode: Mode
    private let sessionTitle: String
    private let onFinish: (() -> Void)?
    /// Appelé quand le balayage se ferme (terminé ou non).
    var onDismiss: (() -> Void)?
    private var didNotifyFinish = false

    /// Navigation vers les mois voisins depuis le récapitulatif de fin
    /// (renseignée uniquement quand le balayage porte sur un mois).
    /// « suivant » = mois plus ancien (décembre → novembre), « précédent » = plus récent.
    struct MonthNavigation {
        let previousKey: Int?
        let nextKey: Int?
        let onMove: (Int) -> Void
    }
    var monthNavigation: MonthNavigation?

    private enum DecisionState {
        case none
        case kept
        case pending
    }

    private var index = 0
    private var decisions: [(item: MediaItem, kept: Bool, previous: DecisionState)] = []
    private var isAnimating = false
    private var isDragging = false
    private var progress: CGFloat = 0

    // Barre du haut
    private let closeButton = UIButton(type: .system)
    private let listButton = UIButton(type: .system)
    private let listBadge = UILabel()
    private let titleLabel = UILabel()
    private let counterLabel = UILabel()
    private let progressTrack = UIView()
    private let progressFill = UIView()
    private var progressWidth: NSLayoutConstraint?

    // Cartes
    private let cardArea = UIView()
    private var frontCard: SwipeCardView?
    private var backCard: SwipeCardView?
    private var panGesture: UIPanGestureRecognizer!

    // Actions
    private let undoButton = UIButton(type: .system)
    private let deleteButton = UIButton(type: .system)
    private let keepButton = UIButton(type: .system)
    private let undoLabel = UILabel()
    private let deleteLabel = UILabel()
    private let keepLabel = UILabel()
    private let undoGradient = CAGradientLayer()
    private let deleteGradient = CAGradientLayer()
    private let keepGradient = CAGradientLayer()
    private let glowView = BackgroundGlowView()

    private var summaryOverlay: SwipeSummaryOverlay?

    // MARK: - Init

    init(items: [MediaItem], mode: Mode, sessionTitle: String, onFinish: (() -> Void)? = nil) {
        self.items = items
        self.mode = mode
        self.sessionTitle = sessionTitle
        self.onFinish = onFinish
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: - Cycle de vie

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor
        view.addSubview(glowView)
        view.sendSubviewToBack(glowView)
        NSLayoutConstraint.activate([
            glowView.topAnchor.constraint(equalTo: view.topAnchor),
            glowView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            glowView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            glowView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        setupTopBar()
        setupActions()
        setupCardArea()
        view.layoutIfNeeded()
        rebuildCards()
        refreshTopBar(animated: false)

        NotificationCenter.default.addObserver(self, selector: #selector(handleStoreChange),
                                               name: .libraryStoreDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleSettingsChange),
                                               name: .didUpdateAppSettings, object: nil)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        progressWidth?.constant = progressTrack.bounds.width * progress
        if !isDragging && !isAnimating {
            positionCards()
        }
        layoutButtonGradients()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        frontCard?.stopPlayback()
        backCard?.stopPlayback()
        if isBeingDismissed || presentingViewController == nil {
            let callback = onDismiss
            onDismiss = nil
            callback?()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Disposition

    private func setupTopBar() {
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.backgroundColor = ThemeManager.shared.elevatedCardColor
        closeButton.layer.cornerRadius = 21
        closeButton.layer.cornerCurve = .continuous
        closeButton.layer.borderWidth = 0.7
        closeButton.layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        closeButton.layer.shadowColor = ThemeManager.shared.shadowColor.cgColor
        closeButton.layer.shadowOpacity = 1
        closeButton.layer.shadowRadius = 10
        closeButton.layer.shadowOffset = CGSize(width: 0, height: 4)
        closeButton.tintColor = .label
        closeButton.setImage(UIImage(systemName: "xmark",
                                     withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)),
                             for: .normal)
        closeButton.accessibilityLabel = L("Fermer")
        closeButton.addAction(UIAction { [weak self] _ in self?.dismiss(animated: true) }, for: .touchUpInside)
        addPressAnimation(to: closeButton)
        view.addSubview(closeButton)

        listButton.translatesAutoresizingMaskIntoConstraints = false
        listButton.backgroundColor = ThemeManager.shared.softAccentColor
        listButton.layer.cornerRadius = 21
        listButton.layer.cornerCurve = .continuous
        listButton.tintColor = ThemeManager.shared.accentColor
        listButton.setImage(UIImage(systemName: "trash.fill",
                                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)),
                            for: .normal)
        listButton.accessibilityLabel = L("Liste à supprimer")
        listButton.addAction(UIAction { [weak self] _ in self?.openDeleteList() }, for: .touchUpInside)
        addPressAnimation(to: listButton)
        view.addSubview(listButton)

        listBadge.translatesAutoresizingMaskIntoConstraints = false
        listBadge.font = ThemeManager.roundedFont(size: 10, weight: .bold)
        listBadge.textColor = .white
        listBadge.textAlignment = .center
        listBadge.backgroundColor = ThemeManager.shared.destructiveColor
        listBadge.layer.cornerRadius = 9
        listBadge.layer.masksToBounds = true
        listBadge.layer.borderWidth = 2
        listBadge.layer.borderColor = ThemeManager.shared.backgroundColor.resolvedColor(with: traitCollection).cgColor
        listBadge.isHidden = true
        view.addSubview(listBadge)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 15, weight: .semibold, textStyle: .subheadline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.text = sessionTitle
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 2
        titleLabel.lineBreakMode = .byWordWrapping
        titleLabel.setContentCompressionResistancePriority(.required, for: .vertical)
        view.addSubview(titleLabel)

        counterLabel.translatesAutoresizingMaskIntoConstraints = false
        counterLabel.font = .preferredFont(forTextStyle: .footnote)
        counterLabel.textColor = .secondaryLabel
        counterLabel.textAlignment = .center
        view.addSubview(counterLabel)

        progressTrack.translatesAutoresizingMaskIntoConstraints = false
        progressTrack.backgroundColor = .tertiarySystemFill
        progressTrack.layer.cornerRadius = 2
        progressTrack.clipsToBounds = true
        view.addSubview(progressTrack)

        progressFill.translatesAutoresizingMaskIntoConstraints = false
        progressFill.backgroundColor = ThemeManager.shared.accentColor
        progressFill.layer.cornerRadius = 2
        progressTrack.addSubview(progressFill)

        let fillWidth = progressFill.widthAnchor.constraint(equalToConstant: 0)
        progressWidth = fillWidth

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            titleLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            titleLabel.leadingAnchor.constraint(greaterThanOrEqualTo: closeButton.trailingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: listButton.leadingAnchor, constant: -8),

            closeButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            closeButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            closeButton.widthAnchor.constraint(equalToConstant: 42),
            closeButton.heightAnchor.constraint(equalToConstant: 42),

            listButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            listButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            listButton.widthAnchor.constraint(equalToConstant: 42),
            listButton.heightAnchor.constraint(equalToConstant: 42),

            listBadge.centerXAnchor.constraint(equalTo: listButton.trailingAnchor, constant: -1),
            listBadge.centerYAnchor.constraint(equalTo: listButton.topAnchor, constant: 1),
            listBadge.heightAnchor.constraint(equalToConstant: 18),
            listBadge.widthAnchor.constraint(greaterThanOrEqualToConstant: 18),

            counterLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            counterLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),

            progressTrack.topAnchor.constraint(equalTo: counterLabel.bottomAnchor, constant: 10),
            progressTrack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            progressTrack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            progressTrack.heightAnchor.constraint(equalToConstant: 4),

            progressFill.leadingAnchor.constraint(equalTo: progressTrack.leadingAnchor),
            progressFill.topAnchor.constraint(equalTo: progressTrack.topAnchor),
            progressFill.bottomAnchor.constraint(equalTo: progressTrack.bottomAnchor),
            fillWidth
        ])
    }

    /// Petit effet d'enfoncement au toucher, commun aux boutons du balayage.
    private func addPressAnimation(to button: UIButton) {
        let down = UIAction { [weak button] _ in
            guard let button = button, ThemeManager.shared.animationsEnabled else { return }
            UIView.animate(withDuration: 0.12, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                button.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
            }
        }
        let up = UIAction { [weak button] _ in
            guard let button = button, ThemeManager.shared.animationsEnabled else { return }
            UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.5,
                           options: [.beginFromCurrentState, .allowUserInteraction]) {
                button.transform = .identity
            }
        }
        button.addAction(down, for: .touchDown)
        button.addAction(up, for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
    }

    private func layoutButtonGradients() {
        for (button, layer) in [(undoButton, undoGradient), (deleteButton, deleteGradient), (keepButton, keepGradient)] {
            layer.frame = button.bounds
            layer.cornerRadius = button.layer.cornerRadius
        }
    }

    private func setupCardArea() {
        cardArea.translatesAutoresizingMaskIntoConstraints = false
        cardArea.clipsToBounds = false
        view.addSubview(cardArea)

        panGesture = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        panGesture.maximumNumberOfTouches = 1
        panGesture.delegate = self
        cardArea.addGestureRecognizer(panGesture)

        let cardFullWidth = cardArea.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -32)
        cardFullWidth.priority = UILayoutPriority(750)
        NSLayoutConstraint.activate([
            cardArea.topAnchor.constraint(equalTo: progressTrack.bottomAnchor, constant: 14),
            cardArea.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            cardArea.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 16),
            cardArea.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -16),
            cardArea.widthAnchor.constraint(lessThanOrEqualToConstant: 560),
            cardArea.bottomAnchor.constraint(equalTo: undoButton.topAnchor, constant: -22),
            cardFullWidth
        ])
    }

    private func setupActions() {
        let config = UIImage.SymbolConfiguration(pointSize: 28, weight: .bold)
        let smallConfig = UIImage.SymbolConfiguration(pointSize: 19, weight: .semibold)

        undoButton.translatesAutoresizingMaskIntoConstraints = false
        undoButton.backgroundColor = ThemeManager.shared.elevatedCardColor
        undoButton.tintColor = ThemeManager.shared.accentColor
        undoButton.layer.cornerRadius = 27
        undoButton.layer.cornerCurve = .continuous
        undoButton.layer.borderWidth = 0.7
        undoButton.layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        undoButton.layer.shadowColor = ThemeManager.shared.shadowColor.cgColor
        undoButton.layer.shadowOpacity = 1
        undoButton.layer.shadowRadius = 10
        undoButton.layer.shadowOffset = CGSize(width: 0, height: 4)
        undoButton.setImage(UIImage(systemName: "arrow.uturn.backward", withConfiguration: smallConfig), for: .normal)
        undoButton.accessibilityLabel = L("Annuler")
        undoButton.addAction(UIAction { [weak self] _ in self?.undoLast() }, for: .touchUpInside)

        deleteButton.translatesAutoresizingMaskIntoConstraints = false
        deleteButton.backgroundColor = .clear
        deleteButton.tintColor = .white
        deleteButton.layer.cornerRadius = 36
        deleteButton.layer.cornerCurve = .continuous
        deleteButton.layer.shadowColor = ThemeManager.shared.destructiveColor.cgColor
        deleteButton.layer.shadowOpacity = ThemeManager.shared.isDark ? 0.5 : 0.32
        deleteButton.layer.shadowRadius = 14
        deleteButton.layer.shadowOffset = CGSize(width: 0, height: 7)
        deleteGradient.startPoint = CGPoint(x: 0.5, y: 0)
        deleteGradient.endPoint = CGPoint(x: 0.5, y: 1)
        deleteGradient.colors = [
            ThemeManager.shared.destructiveColor.adjusted(by: 0.12).cgColor,
            ThemeManager.shared.destructiveColor.cgColor,
            ThemeManager.shared.destructiveColor.adjusted(by: -0.10).cgColor
        ]
        deleteGradient.cornerRadius = 36
        deleteButton.layer.insertSublayer(deleteGradient, at: 0)
        deleteButton.setImage(UIImage(systemName: "xmark", withConfiguration: config), for: .normal)
        deleteButton.accessibilityLabel = L("Supprimer")
        deleteButton.addAction(UIAction { [weak self] _ in self?.decide(keep: false) }, for: .touchUpInside)

        keepButton.translatesAutoresizingMaskIntoConstraints = false
        keepButton.backgroundColor = .clear
        keepButton.tintColor = .white
        keepButton.layer.cornerRadius = 36
        keepButton.layer.cornerCurve = .continuous
        keepButton.layer.shadowColor = ThemeManager.shared.successColor.cgColor
        keepButton.layer.shadowOpacity = ThemeManager.shared.isDark ? 0.5 : 0.32
        keepButton.layer.shadowRadius = 14
        keepButton.layer.shadowOffset = CGSize(width: 0, height: 7)
        keepGradient.startPoint = CGPoint(x: 0.5, y: 0)
        keepGradient.endPoint = CGPoint(x: 0.5, y: 1)
        keepGradient.colors = [
            ThemeManager.shared.successColor.adjusted(by: 0.14).cgColor,
            ThemeManager.shared.successColor.cgColor,
            ThemeManager.shared.successColor.adjusted(by: -0.10).cgColor
        ]
        keepGradient.cornerRadius = 36
        keepButton.layer.insertSublayer(keepGradient, at: 0)
        keepButton.setImage(UIImage(systemName: "checkmark", withConfiguration: config), for: .normal)
        keepButton.accessibilityLabel = L("Garder")
        keepButton.addAction(UIAction { [weak self] _ in self?.decide(keep: true) }, for: .touchUpInside)

        for (label, text) in [(undoLabel, L("Annuler")), (deleteLabel, L("Supprimer")), (keepLabel, L("Garder"))] {
            label.translatesAutoresizingMaskIntoConstraints = false
            label.font = ThemeManager.roundedScaledFont(size: 12, weight: .semibold, textStyle: .caption1)
            label.adjustsFontForContentSizeCategory = true
            label.textColor = .secondaryLabel
            label.text = text
            label.textAlignment = .center
            label.numberOfLines = 0
        }

        addPressAnimation(to: undoButton)
        addPressAnimation(to: deleteButton)
        addPressAnimation(to: keepButton)

        let undoStack = UIStackView(arrangedSubviews: [undoButton, undoLabel])
        undoStack.axis = .vertical
        undoStack.alignment = .center
        undoStack.spacing = 6

        let deleteStack = UIStackView(arrangedSubviews: [deleteButton, deleteLabel])
        deleteStack.axis = .vertical
        deleteStack.alignment = .center
        deleteStack.spacing = 6

        let keepStack = UIStackView(arrangedSubviews: [keepButton, keepLabel])
        keepStack.axis = .vertical
        keepStack.alignment = .center
        keepStack.spacing = 6

        undoStack.translatesAutoresizingMaskIntoConstraints = false
        deleteStack.translatesAutoresizingMaskIntoConstraints = false
        keepStack.translatesAutoresizingMaskIntoConstraints = false

        let row = UIStackView(arrangedSubviews: [undoStack, deleteStack, keepStack])
        row.translatesAutoresizingMaskIntoConstraints = false
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 22
        view.addSubview(row)

        NSLayoutConstraint.activate([
            undoButton.widthAnchor.constraint(equalToConstant: 54),
            undoButton.heightAnchor.constraint(equalToConstant: 54),
            deleteButton.widthAnchor.constraint(equalToConstant: 72),
            deleteButton.heightAnchor.constraint(equalToConstant: 72),
            keepButton.widthAnchor.constraint(equalToConstant: 72),
            keepButton.heightAnchor.constraint(equalToConstant: 72),

            row.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            row.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -10),
            row.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -16),
            undoButton.bottomAnchor.constraint(equalTo: undoLabel.topAnchor, constant: -6),
            deleteButton.bottomAnchor.constraint(equalTo: deleteLabel.topAnchor, constant: -6),
            keepButton.bottomAnchor.constraint(equalTo: keepLabel.topAnchor, constant: -6)
        ])
    }

    // MARK: - Cartes

    private func positionCards() {
        let size = cardArea.bounds.size
        guard size.width > 10, size.height > 10 else { return }
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        if let front = frontCard {
            front.bounds = CGRect(origin: .zero, size: size)
            front.center = center
        }
        if let back = backCard {
            back.bounds = CGRect(origin: .zero, size: size)
            back.center = center
        }
    }

    private func makeBackCard(for item: MediaItem) -> SwipeCardView {
        let card = SwipeCardView()
        card.onDecision = { [weak self] keep in self?.decide(keep: keep) }
        card.load(item: item)
        card.setInteractiveAccessibilityEnabled(false)
        cardArea.insertSubview(card, at: 0)
        let size = cardArea.bounds.size
        if size.width > 10, size.height > 10 {
            card.bounds = CGRect(origin: .zero, size: size)
            card.center = CGPoint(x: size.width / 2, y: size.height / 2)
        }
        card.transform = CGAffineTransform(translationX: 0, y: 12).scaledBy(x: 0.94, y: 0.94)
        card.alpha = 0.6
        return card
    }

    private func rebuildCards() {
        frontCard?.stopPlayback()
        backCard?.stopPlayback()
        frontCard?.removeFromSuperview()
        backCard?.removeFromSuperview()
        frontCard = nil
        backCard = nil
        guard index < items.count else {
            showSummary()
            return
        }
        let front = SwipeCardView()
        front.onDecision = { [weak self] keep in self?.decide(keep: keep) }
        front.load(item: items[index])
        cardArea.addSubview(front)
        frontCard = front
        if index + 1 < items.count {
            backCard = makeBackCard(for: items[index + 1])
        }
        view.layoutIfNeeded()
        positionCards()
    }

    private func promoteBack() {
        guard index < items.count else {
            frontCard?.removeFromSuperview()
            backCard?.removeFromSuperview()
            frontCard = nil
            backCard = nil
            showSummary()
            return
        }
        if let back = backCard {
            frontCard = back
            backCard = nil
            back.transform = .identity
            back.alpha = 1
            back.setInteractiveAccessibilityEnabled(true)
            cardArea.bringSubviewToFront(back)
        } else {
            let front = SwipeCardView()
            front.onDecision = { [weak self] keep in self?.decide(keep: keep) }
            front.load(item: items[index])
            cardArea.addSubview(front)
            frontCard = front
            positionCards()
        }
        if index + 1 < items.count {
            backCard = makeBackCard(for: items[index + 1])
        }
    }

    private var currentItem: MediaItem? {
        index >= 0 && index < items.count ? items[index] : nil
    }

    // MARK: - Geste de balayage

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard let card = frontCard, !isAnimating else { return }
        let translation = gesture.translation(in: view)
        switch gesture.state {
        case .began:
            isDragging = true
            ThemeManager.shared.selectionHaptic()
        case .changed:
            let width = max(view.bounds.width, 1)
            let rotation = translation.x / width * 0.22
            card.transform = CGAffineTransform(translationX: translation.x, y: translation.y).rotated(by: rotation)
            let progressValue = translation.x / (width * 0.34)
            card.setKeepStampAlpha(progressValue)
            card.setDeleteStampAlpha(-progressValue)
        case .ended, .cancelled, .failed:
            isDragging = false
            let velocity = gesture.velocity(in: view)
            let threshold: CGFloat = 110
            if translation.x > threshold || velocity.x > 900 {
                decide(keep: true)
            } else if translation.x < -threshold || velocity.x < -900 {
                decide(keep: false)
            } else {
                if ThemeManager.shared.animationsEnabled {
                    UIView.animate(withDuration: 0.3, delay: 0,
                                   usingSpringWithDamping: 0.76, initialSpringVelocity: 0.4,
                                   options: [.beginFromCurrentState, .allowUserInteraction]) {
                        card.transform = .identity
                        card.setKeepStampAlpha(0)
                        card.setDeleteStampAlpha(0)
                    }
                } else {
                    card.transform = .identity
                    card.setKeepStampAlpha(0)
                    card.setDeleteStampAlpha(0)
                }
            }
        default:
            break
        }
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer === panGesture {
            if isAnimating || summaryOverlay != nil { return false }
            if frontCard?.isZoomed == true { return false }
        }
        return true
    }

    /// Les boutons (lecture vidéo, etc.) gardent la priorité sur le balayage.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard gestureRecognizer === panGesture else { return true }
        var view: UIView? = touch.view
        while let current = view {
            if current is UIControl { return false }
            view = current.superview
        }
        return true
    }

    // MARK: - Décisions

    private func decide(keep: Bool) {
        guard let card = frontCard, let item = currentItem, !isAnimating, summaryOverlay == nil else { return }
        isAnimating = true
        isDragging = false
        card.stopPlayback()

        let direction: CGFloat = keep ? 1 : -1
        let width = max(view.bounds.width, 1)
        let targetX = direction * width * 1.4
        let targetTransform = CGAffineTransform(translationX: targetX, y: -30 * direction)
            .rotated(by: direction * 0.32)
        if keep {
            card.setKeepStampAlpha(1)
            ThemeManager.shared.haptic(.light)
        } else {
            card.setDeleteStampAlpha(1)
            ThemeManager.shared.haptic(.medium)
        }

        let previous = decisionState(for: item.id)
        applyDecision(item: item, keep: keep)
        decisions.append((item: item, kept: keep, previous: previous))
        index += 1
        refreshTopBar()
        updateBadge()

        let duration = ThemeManager.shared.animationsEnabled ? 0.26 : 0.01
        UIView.animate(withDuration: duration, delay: 0, options: [.curveEaseIn, .beginFromCurrentState]) {
            card.transform = targetTransform
            card.alpha = 0
        } completion: { [weak self] _ in
            guard let self = self else { return }
            card.removeFromSuperview()
            self.frontCard = nil
            self.isAnimating = false
            self.promoteBack()
            self.refreshTopBar()
        }
    }

    private func decisionState(for id: String) -> DecisionState {
        let store = LibraryStore.shared
        if store.keptIDs.contains(id) { return .kept }
        if store.pendingDeleteIDs.contains(id) { return .pending }
        return .none
    }

    private func applyDecision(item: MediaItem, keep: Bool) {
        let store = LibraryStore.shared
        if keep {
            store.markKept(item.id)
        } else {
            store.markPendingDelete(item.id)
        }
    }

    /// Remet l'élément exactement dans l'état qu'il avait avant le balayage :
    /// depuis la grille de révision d'un mois, un élément peut déjà être gardé
    /// ou déjà dans la liste à supprimer.
    private func revertDecision(item: MediaItem, previous: DecisionState) {
        let store = LibraryStore.shared
        switch previous {
        case .kept:
            store.markKept(item.id)
        case .pending:
            store.markPendingDelete(item.id)
        case .none:
            if store.keptIDs.contains(item.id) { store.removeFromKept(item.id) }
            if store.pendingDeleteIDs.contains(item.id) { store.removeFromPending(item.id) }
        }
    }

    /// Ferme le balayage puis ouvre le mois demandé (précédent ou suivant).
    private func moveToMonth(_ key: Int?) {
        guard let key = key, let navigation = monthNavigation else { return }
        ThemeManager.shared.selectionHaptic()
        dismiss(animated: true) { navigation.onMove(key) }
    }

    private func undoLast() {
        guard !isAnimating, let last = decisions.popLast() else { return }
        ThemeManager.shared.selectionHaptic()
        index = max(0, index - 1)
        revertDecision(item: last.item, previous: last.previous)
        summaryOverlay?.removeFromSuperview()
        summaryOverlay = nil
        rebuildCards()
        refreshTopBar()
    }

    // MARK: - Barre du haut et compteurs

    private func refreshTopBar(animated: Bool = true) {
        let total = items.count
        let position = min(index + (index < total ? 1 : 0), total)
        counterLabel.text = "\(position) / \(total)"
        progress = total > 0 ? CGFloat(index) / CGFloat(total) : 0
        progressWidth?.constant = progressTrack.bounds.width * progress
        if animated && ThemeManager.shared.animationsEnabled {
            UIView.animate(withDuration: 0.2) { self.view.layoutIfNeeded() }
        }
        let canUndo = !decisions.isEmpty && !isAnimating
        undoButton.isEnabled = canUndo
        undoButton.alpha = canUndo ? 1.0 : 0.4
        undoLabel.alpha = canUndo ? 1.0 : 0.4
        updateBadge()
    }

    private func updateBadge() {
        let count = LibraryStore.shared.pendingCount
        listBadge.isHidden = count == 0
        listBadge.text = count > 99 ? "99+" : "\(count)"
    }

    // MARK: - Liste à supprimer

    private func openDeleteList() {
        guard presentedViewController == nil else { return }
        ThemeManager.shared.selectionHaptic()
        let nav = UINavigationController(rootViewController: DeleteListViewController())
        nav.modalPresentationStyle = .pageSheet
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 24
        }
        present(nav, animated: true)
    }

    // MARK: - Récapitulatif

    private func showSummary() {
        guard summaryOverlay == nil else { return }
        if !didNotifyFinish {
            didNotifyFinish = true
            onFinish?()
        }
        let keptCount = decisions.filter { $0.kept }.count
        let deletedCount = decisions.filter { !$0.kept }.count
        let overlay = SwipeSummaryOverlay(mode: mode,
                                          keptCount: keptCount,
                                          deletedCount: deletedCount,
                                          pendingCount: LibraryStore.shared.pendingCount,
                                          canUndo: !decisions.isEmpty,
                                          previousMonthKey: monthNavigation?.previousKey,
                                          nextMonthKey: monthNavigation?.nextKey) { [weak self] action in
            guard let self = self else { return }
            switch action {
            case .openDeleteList:
                self.dismiss(animated: true) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        NotificationCenter.default.post(name: .openDeleteListRequested, object: nil)
                    }
                }
            case .share:
                self.presentSummaryShare(keptCount: keptCount, deletedCount: deletedCount)
            case .close:
                self.dismiss(animated: true)
            case .undo:
                self.undoLast()
            case .previousMonth:
                self.moveToMonth(self.monthNavigation?.previousKey)
            case .nextMonth:
                self.moveToMonth(self.monthNavigation?.nextKey)
            }
        }
        view.addSubview(overlay)
        NSLayoutConstraint.activate([
            overlay.topAnchor.constraint(equalTo: view.topAnchor),
            overlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            overlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        summaryOverlay = overlay
    }

    private func presentSummaryShare(keptCount: Int, deletedCount: Int) {
        guard presentedViewController == nil else { return }
        ThemeManager.shared.selectionHaptic()
        let title = mode == .reviewKept ? L("Révision terminée") : L("Balayage terminé")
        let text = [title,
                    LF("Gardées : %d", keptCount),
                    LF("À supprimer : %d", deletedCount)].joined(separator: "\n")
        let activity = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        if let popover = activity.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        present(activity, animated: true)
    }

    // MARK: - Thème et notifications

    func applyTheme() {
        glowView.applyTheme()
        progressFill.backgroundColor = ThemeManager.shared.accentColor
        listButton.backgroundColor = ThemeManager.shared.softAccentColor
        listButton.tintColor = ThemeManager.shared.accentColor
        undoButton.tintColor = ThemeManager.shared.accentColor
        undoButton.backgroundColor = ThemeManager.shared.elevatedCardColor
        undoButton.layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        progressTrack.backgroundColor = .tertiarySystemFill
        deleteGradient.colors = [
            ThemeManager.shared.destructiveColor.adjusted(by: 0.12).cgColor,
            ThemeManager.shared.destructiveColor.cgColor,
            ThemeManager.shared.destructiveColor.adjusted(by: -0.10).cgColor
        ]
        keepGradient.colors = [
            ThemeManager.shared.successColor.adjusted(by: 0.14).cgColor,
            ThemeManager.shared.successColor.cgColor,
            ThemeManager.shared.successColor.adjusted(by: -0.10).cgColor
        ]
        layoutButtonGradients()
        summaryOverlay?.applyTheme()
    }

    @objc private func handleStoreChange() {
        updateBadge()
    }

    @objc private func handleSettingsChange() {
        applyTheme()
    }
}

// MARK: - Récapitulatif de fin de balayage

private final class SwipeSummaryOverlay: UIView {

    enum Action {
        case openDeleteList
        case share
        case close
        case undo
        case previousMonth
        case nextMonth
    }

    private enum StatKind {
        case kept
        case deleted
    }

    private let onAction: (Action) -> Void
    private let scrollView = UIScrollView()
    private let card = CardView(radius: 22)
    private let badge = IconBadgeView(symbol: "checkmark.circle.fill", tint: ThemeManager.shared.accentColor, size: 72)
    private let titleLabel = UILabel()
    private var statIcons: [(icon: UIImageView, kind: StatKind)] = []
    private var actionButtons: [ActionButton] = []
    private var undoButton: UIButton?

    init(mode: SwipeViewController.Mode, keptCount: Int, deletedCount: Int, pendingCount: Int,
         canUndo: Bool, previousMonthKey: Int? = nil, nextMonthKey: Int? = nil,
         onAction: @escaping (Action) -> Void) {
        self.onAction = onAction
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ThemeManager.shared.backgroundColor

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.alwaysBounceVertical = false
        addSubview(scrollView)
        scrollView.addSubview(card)

        titleLabel.font = ThemeManager.roundedScaledFont(size: 22, weight: .bold, textStyle: .title2)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        titleLabel.text = mode == .reviewKept ? L("Révision terminée") : L("Balayage terminé")

        let statsStack = UIStackView()
        statsStack.axis = .vertical
        statsStack.spacing = 8
        statsStack.alignment = .fill
        statsStack.translatesAutoresizingMaskIntoConstraints = false
        statsStack.addArrangedSubview(makeStatRow(symbol: "checkmark.circle.fill", kind: .kept,
                                                  text: LF("Gardées : %d", keptCount)))
        statsStack.addArrangedSubview(makeStatRow(symbol: "trash.fill", kind: .deleted,
                                                  text: LF("À supprimer : %d", deletedCount)))

        let stack = UIStackView(arrangedSubviews: [badge, titleLabel, statsStack])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        stack.setCustomSpacing(10, after: titleLabel)
        card.addSubview(stack)

        var constraints: [NSLayoutConstraint] = [
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),

            scrollView.contentLayoutGuide.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            scrollView.contentLayoutGuide.heightAnchor.constraint(greaterThanOrEqualTo: scrollView.frameLayoutGuide.heightAnchor),
            card.centerYAnchor.constraint(equalTo: scrollView.contentLayoutGuide.centerYAnchor),
            card.topAnchor.constraint(greaterThanOrEqualTo: scrollView.contentLayoutGuide.topAnchor, constant: 16),
            card.bottomAnchor.constraint(lessThanOrEqualTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -16),

            card.centerXAnchor.constraint(equalTo: scrollView.frameLayoutGuide.centerXAnchor),
            card.leadingAnchor.constraint(greaterThanOrEqualTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 24),
            card.trailingAnchor.constraint(lessThanOrEqualTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -24),
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 340),

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -22)
        ]
        let contentHeight = scrollView.contentLayoutGuide.heightAnchor.constraint(equalTo: card.heightAnchor, constant: 32)
        contentHeight.priority = UILayoutPriority(750)
        constraints.append(contentHeight)

        // Mois voisins : « Mois précédent » (plus récent) et « Mois suivant »
        // (plus ancien, mois suivant dans la liste de l'app : décembre → novembre),
        // affichés seulement s'ils existent dans la photothèque.
        if previousMonthKey != nil || nextMonthKey != nil {
            let monthRow = UIStackView()
            monthRow.translatesAutoresizingMaskIntoConstraints = false
            monthRow.axis = .horizontal
            monthRow.spacing = 10
            monthRow.distribution = .fillEqually
            if previousMonthKey != nil {
                let previousButton = makeActionButton(style: .outline, title: L("Mois précédent"), symbol: nil, height: 48) { [weak self] in
                    self?.onAction(.previousMonth)
                }
                monthRow.addArrangedSubview(previousButton)
            }
            if nextMonthKey != nil {
                // V1.7.0 : le bouton « Mois suivant » porte la mise en valeur (dégradé).
                let nextButton = makeActionButton(style: .primary, title: L("Mois suivant"), symbol: nil, height: 48) { [weak self] in
                    self?.onAction(.nextMonth)
                }
                monthRow.addArrangedSubview(nextButton)
            }
            stack.addArrangedSubview(monthRow)
            constraints.append(monthRow.widthAnchor.constraint(equalTo: stack.widthAnchor))
        }

        if pendingCount > 0 {
            let listButton = makeActionButton(style: .outline, title: LF("Voir la liste à supprimer (%d)", pendingCount),
                                              symbol: "trash.fill", height: 50) { [weak self] in
                self?.onAction(.openDeleteList)
            }
            stack.addArrangedSubview(listButton)
            constraints.append(listButton.widthAnchor.constraint(equalTo: stack.widthAnchor))
        }

        let shareButton = makeActionButton(style: .outline, title: L("Partager"), symbol: "square.and.arrow.up", height: 50) { [weak self] in
            self?.onAction(.share)
        }
        stack.addArrangedSubview(shareButton)
        constraints.append(shareButton.widthAnchor.constraint(equalTo: stack.widthAnchor))

        let closeButton = makeActionButton(style: .outline, title: L("Terminer"), symbol: nil, height: 50) { [weak self] in
            self?.onAction(.close)
        }
        stack.addArrangedSubview(closeButton)
        constraints.append(closeButton.widthAnchor.constraint(equalTo: stack.widthAnchor))

        if canUndo {
            let undo = UIButton(type: .system)
            undo.translatesAutoresizingMaskIntoConstraints = false
            undo.setTitle(L("Revenir au dernier élément"), for: .normal)
            undo.titleLabel?.font = ThemeManager.roundedScaledFont(size: 14, weight: .semibold, textStyle: .footnote)
            undo.titleLabel?.adjustsFontForContentSizeCategory = true
            undo.titleLabel?.numberOfLines = 0
            undo.titleLabel?.textAlignment = .center
            undo.setTitleColor(ThemeManager.shared.accentColor, for: .normal)
            undo.contentEdgeInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
            undo.addAction(UIAction { [weak self] _ in self?.onAction(.undo) }, for: .touchUpInside)
            stack.addArrangedSubview(undo)
            constraints.append(undo.widthAnchor.constraint(equalTo: stack.widthAnchor))
            undoButton = undo
        }

        constraints.append(stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -20))
        NSLayoutConstraint.activate(constraints)

        alpha = 0
        UIView.animate(withDuration: 0.25) { self.alpha = 1 }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func makeActionButton(style: ActionButton.Style, title: String, symbol: String?,
                                  height: CGFloat, action: @escaping () -> Void) -> ActionButton {
        let button = ActionButton(style: style, title: title, symbol: symbol, height: height)
        button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        actionButtons.append(button)
        return button
    }

    private func makeStatRow(symbol: String, kind: StatKind, text: String) -> UIView {
        let icon = UIImageView(image: UIImage(systemName: symbol,
                                              withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)))
        icon.tintColor = tint(for: kind)
        icon.contentMode = .center
        icon.setContentHuggingPriority(.required, for: .horizontal)
        let label = UILabel()
        label.font = ThemeManager.roundedScaledFont(size: 15, weight: .semibold, textStyle: .subheadline)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = .label
        label.text = text
        label.numberOfLines = 0
        let row = UIStackView(arrangedSubviews: [icon, label])
        row.axis = .horizontal
        row.spacing = 8
        row.alignment = .center
        statIcons.append((icon, kind))
        return row
    }

    private func tint(for kind: StatKind) -> UIColor {
        switch kind {
        case .kept: return ThemeManager.shared.successColor
        case .deleted: return ThemeManager.shared.destructiveColor
        }
    }

    /// Couleurs mises à jour quand le thème change pendant l'affichage du récapitulatif.
    func applyTheme() {
        backgroundColor = ThemeManager.shared.backgroundColor
        card.backgroundColor = ThemeManager.shared.elevatedCardColor
        badge.setTint(ThemeManager.shared.accentColor)
        for item in statIcons {
            item.icon.tintColor = tint(for: item.kind)
        }
        actionButtons.forEach { $0.applyStyle() }
        undoButton?.setTitleColor(ThemeManager.shared.accentColor, for: .normal)
    }
}
