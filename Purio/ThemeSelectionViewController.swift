//
//  ThemeSelectionViewController.swift
//  Purio
//
//  Feuille « Apparence » : thème (Auto / Clair / Sombre) et couleur d'accent
//  (Bleu ciel par défaut). Les changements s'appliquent immédiatement.
//

import UIKit

final class ThemeSelectionViewController: UIViewController {

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let titleLabel = UILabel()
    private let closeButton = UIButton(type: .system)
    private var themeOptions: [ThemeOptionCard] = []
    private var accentCells: [AccentColorCell] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor
        modalPresentationStyle = .pageSheet
        if let sheet = sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 28
        }
        setupLayout()
        refreshSelection()

        NotificationCenter.default.addObserver(self, selector: #selector(handleSettingsChange),
                                               name: .didUpdateAppSettings, object: nil)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        NotificationCenter.default.removeObserver(self)
    }

    private func setupLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        view.addSubview(scrollView)

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.spacing = 10
        scrollView.addSubview(contentStack)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 28, weight: .bold, textStyle: .title1)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.text = L("Apparence")
        titleLabel.numberOfLines = 0
        view.addSubview(titleLabel)

        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.backgroundColor = ThemeManager.shared.fillColor
        closeButton.layer.cornerRadius = 18
        closeButton.layer.cornerCurve = .continuous
        closeButton.tintColor = .secondaryLabel
        closeButton.setImage(UIImage(systemName: "xmark",
                                     withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)),
                             for: .normal)
        closeButton.accessibilityLabel = L("Fermer")
        closeButton.addAction(UIAction { [weak self] _ in self?.dismiss(animated: true) }, for: .touchUpInside)
        view.addSubview(closeButton)

        let subtitle = UIFactory.subtitleLabel(L("Choisissez le thème et la couleur d'accent."))

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 14),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: closeButton.leadingAnchor, constant: -12),

            closeButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            closeButton.widthAnchor.constraint(equalToConstant: 36),
            closeButton.heightAnchor.constraint(equalToConstant: 36),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 78),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20)
        ])
        // Le sous-titre suit le titre dans la pile.
        contentStack.addArrangedSubview(subtitle)

        let themeTitle = UIFactory.sectionLabel(L("Thème"))
        contentStack.setCustomSpacing(14, after: subtitle)
        contentStack.addArrangedSubview(themeTitle)
        contentStack.setCustomSpacing(8, after: themeTitle)

        for mode in ThemeManager.Mode.allCases {
            let card = ThemeOptionCard(mode: mode)
            card.addAction(UIAction { [weak self] _ in self?.select(mode) }, for: .touchUpInside)
            themeOptions.append(card)
            contentStack.addArrangedSubview(card)
        }

        let accentTitle = UIFactory.sectionLabel(L("Couleur d'accent"))
        contentStack.setCustomSpacing(20, after: contentStack.arrangedSubviews.last!)
        contentStack.addArrangedSubview(accentTitle)
        contentStack.setCustomSpacing(8, after: accentTitle)

        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = 10
        let choices = AppSettings.AccentChoice.allCases
        var index = 0
        while index < choices.count {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 10
            for offset in 0..<3 {
                if index + offset < choices.count {
                    let choice = choices[index + offset]
                    let cell = AccentColorCell(choice: choice)
                    cell.addAction(UIAction { [weak self] _ in self?.selectAccent(choice) }, for: .touchUpInside)
                    accentCells.append(cell)
                    row.addArrangedSubview(cell)
                } else {
                    let spacer = UIView()
                    row.addArrangedSubview(spacer)
                }
            }
            grid.addArrangedSubview(row)
            index += 3
        }
        contentStack.addArrangedSubview(grid)

        let note = UIFactory.captionLabel(L("Le bleu ciel est la couleur par défaut de Purio."))
        contentStack.addArrangedSubview(note)
    }

    private func select(_ mode: ThemeManager.Mode) {
        ThemeManager.shared.selectionHaptic()
        ThemeManager.shared.mode = mode
        refreshSelection()
    }

    private func selectAccent(_ choice: AppSettings.AccentChoice) {
        ThemeManager.shared.selectionHaptic()
        AppSettings.shared.accentChoice = choice
        refreshSelection()
    }

    private func refreshSelection() {
        let currentMode = ThemeManager.shared.mode
        for option in themeOptions {
            option.setChosen(option.mode == currentMode)
        }
        let currentAccent = AppSettings.shared.accentChoice
        for cell in accentCells {
            cell.setChosen(cell.choice == currentAccent)
        }
    }

    @objc private func handleSettingsChange() {
        refreshSelection()
    }
}

// MARK: - Carte de thème

private final class ThemeOptionCard: UIControl {

    let mode: ThemeManager.Mode
    private let previewChip = UIView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let radio = UIView()
    private let radioDot = UIView()

    init(mode: ThemeManager.Mode) {
        self.mode = mode
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ThemeManager.shared.elevatedCardColor
        layer.cornerRadius = 20
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.7

        previewChip.translatesAutoresizingMaskIntoConstraints = false
        previewChip.layer.cornerRadius = 12
        previewChip.layer.cornerCurve = .continuous
        previewChip.layer.masksToBounds = true
        previewChip.layer.borderWidth = 0.7
        previewChip.layer.borderColor = UIColor.separator.withAlphaComponent(0.4).cgColor
        previewChip.isUserInteractionEnabled = false

        let light = UIColor(red: 0.96, green: 0.96, blue: 0.97, alpha: 1)
        let dark = UIColor(red: 0.07, green: 0.07, blue: 0.09, alpha: 1)
        let icon = UIImageView()
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.contentMode = .center
        switch mode {
        case .light:
            previewChip.backgroundColor = light
            icon.image = UIImage(systemName: "sun.max.fill",
                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold))
            icon.tintColor = UIColor(red: 0.98, green: 0.62, blue: 0.04, alpha: 1)
        case .dark:
            previewChip.backgroundColor = dark
            icon.image = UIImage(systemName: "moon.stars.fill",
                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold))
            icon.tintColor = UIColor(white: 0.96, alpha: 1)
        case .system:
            previewChip.backgroundColor = dark
            let half = UIView()
            half.translatesAutoresizingMaskIntoConstraints = false
            half.backgroundColor = light
            half.isUserInteractionEnabled = false
            previewChip.addSubview(half)
            NSLayoutConstraint.activate([
                half.leadingAnchor.constraint(equalTo: previewChip.leadingAnchor),
                half.topAnchor.constraint(equalTo: previewChip.topAnchor),
                half.bottomAnchor.constraint(equalTo: previewChip.bottomAnchor),
                half.widthAnchor.constraint(equalTo: previewChip.widthAnchor, multiplier: 0.5)
            ])
            icon.image = UIImage(systemName: "circle.lefthalf.filled",
                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold))
            icon.tintColor = ThemeManager.shared.accentColor
        }
        previewChip.addSubview(icon)
        NSLayoutConstraint.activate([
            previewChip.widthAnchor.constraint(equalToConstant: 56),
            previewChip.heightAnchor.constraint(equalToConstant: 46),
            icon.centerXAnchor.constraint(equalTo: previewChip.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: previewChip.centerYAnchor)
        ])

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 16, weight: .semibold, textStyle: .headline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.text = mode.label
        titleLabel.numberOfLines = 0

        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.font = .preferredFont(forTextStyle: .caption1)
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.text = mode.detail
        subtitleLabel.numberOfLines = 0

        radio.translatesAutoresizingMaskIntoConstraints = false
        radio.layer.cornerRadius = 11
        radio.layer.borderWidth = 1.5
        radio.layer.borderColor = UIColor.separator.withAlphaComponent(0.5).cgColor
        radio.isUserInteractionEnabled = false
        radioDot.translatesAutoresizingMaskIntoConstraints = false
        radioDot.layer.cornerRadius = 5
        radioDot.backgroundColor = ThemeManager.shared.accentColor
        radioDot.isUserInteractionEnabled = false
        radioDot.alpha = 0
        radioDot.transform = CGAffineTransform(scaleX: 0.3, y: 0.3)
        radio.addSubview(radioDot)

        addSubview(previewChip)
        addSubview(titleLabel)
        addSubview(subtitleLabel)
        addSubview(radio)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 74),
            previewChip.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            previewChip.centerYAnchor.constraint(equalTo: centerYAnchor),

            titleLabel.leadingAnchor.constraint(equalTo: previewChip.trailingAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: radio.leadingAnchor, constant: -10),
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 12),

            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            subtitleLabel.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -10),

            radio.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            radio.centerYAnchor.constraint(equalTo: centerYAnchor),
            radio.widthAnchor.constraint(equalToConstant: 22),
            radio.heightAnchor.constraint(equalToConstant: 22),

            radioDot.centerXAnchor.constraint(equalTo: radio.centerXAnchor),
            radioDot.centerYAnchor.constraint(equalTo: radio.centerYAnchor),
            radioDot.widthAnchor.constraint(equalToConstant: 10),
            radioDot.heightAnchor.constraint(equalToConstant: 10)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = mode.label
        accessibilityValue = mode.detail
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setChosen(_ chosen: Bool) {
        let accent = ThemeManager.shared.accentColor
        radio.backgroundColor = chosen ? accent.withAlphaComponent(0.14) : .clear
        radio.layer.borderColor = (chosen ? accent : UIColor.separator.withAlphaComponent(0.5)).cgColor
        layer.borderColor = (chosen ? accent.withAlphaComponent(0.7)
                                    : ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection)).cgColor
        layer.borderWidth = chosen ? 1.5 : 0.7
        accessibilityTraits = chosen ? [.button, .selected] : .button
        radioDot.backgroundColor = accent
        UIView.animate(withDuration: 0.18, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
            self.radioDot.alpha = chosen ? 1 : 0
            self.radioDot.transform = chosen ? .identity : CGAffineTransform(scaleX: 0.3, y: 0.3)
        }
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.12, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.98, y: 0.98) : .identity
            }
        }
    }
}

// MARK: - Pastille de couleur d'accent

private final class AccentColorCell: UIControl {

    let choice: AppSettings.AccentChoice
    private let circle = UIView()
    private let check = UIImageView()
    private let nameLabel = UILabel()

    init(choice: AppSettings.AccentChoice) {
        self.choice = choice
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ThemeManager.shared.elevatedCardColor
        layer.cornerRadius = 18
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.7

        circle.translatesAutoresizingMaskIntoConstraints = false
        circle.backgroundColor = choice.color
        circle.layer.cornerRadius = 22
        circle.layer.borderWidth = 1
        circle.layer.borderColor = UIColor.black.withAlphaComponent(0.08).cgColor
        circle.isUserInteractionEnabled = false
        circle.layer.shadowColor = UIColor.black.cgColor
        circle.layer.shadowOpacity = 0.18
        circle.layer.shadowRadius = 3
        circle.layer.shadowOffset = CGSize(width: 0, height: 2)

        check.translatesAutoresizingMaskIntoConstraints = false
        check.image = UIImage(systemName: "checkmark",
                              withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .heavy))
        check.tintColor = choice.foregroundColor
        check.contentMode = .center
        check.isHidden = true
        circle.addSubview(check)

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = ThemeManager.roundedScaledFont(size: 12, weight: .semibold, textStyle: .caption1)
        nameLabel.adjustsFontForContentSizeCategory = true
        nameLabel.textColor = .secondaryLabel
        nameLabel.textAlignment = .center
        nameLabel.text = choice.label
        nameLabel.numberOfLines = 0

        addSubview(circle)
        addSubview(nameLabel)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 94),
            circle.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            circle.centerXAnchor.constraint(equalTo: centerXAnchor),
            circle.widthAnchor.constraint(equalToConstant: 46),
            circle.heightAnchor.constraint(equalToConstant: 46),
            check.centerXAnchor.constraint(equalTo: circle.centerXAnchor),
            check.centerYAnchor.constraint(equalTo: circle.centerYAnchor),
            nameLabel.topAnchor.constraint(equalTo: circle.bottomAnchor, constant: 6),
            nameLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            nameLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            nameLabel.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -8)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = choice.label
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setChosen(_ chosen: Bool) {
        let accent = ThemeManager.shared.accentColor
        let fill = choice.color
        check.isHidden = !chosen
        check.tintColor = choice.foregroundColor
        circle.layer.borderWidth = chosen ? 3 : 1
        circle.layer.borderColor = (chosen ? accent.withAlphaComponent(0.45) : UIColor.black.withAlphaComponent(0.08)).cgColor
        layer.borderColor = (chosen ? accent : ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection)).cgColor
        layer.borderWidth = chosen ? 1.5 : 0.7
        backgroundColor = chosen ? fill.withAlphaComponent(ThemeManager.shared.isDark ? 0.24 : 0.12) : ThemeManager.shared.cardColor
        nameLabel.textColor = chosen ? accent : .secondaryLabel
        accessibilityTraits = chosen ? [.button, .selected] : .button
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.8 : 1.0 }
    }
}
