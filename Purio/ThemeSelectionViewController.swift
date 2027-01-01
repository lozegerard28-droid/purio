//
//  ThemeSelectionViewController.swift
//  Purio
//
//  Feuille « Apparence » : thème (Auto / Clair / Sombre) et trio fluide
//  (trois couleurs choisies, palettes préréglées, aperçu animé). Les
//  changements s'appliquent immédiatement à toute l'app.
//

import UIKit

final class ThemeSelectionViewController: UIViewController, UIColorPickerViewControllerDelegate {

    private let backgroundView = FluidBackgroundView()
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let titleLabel = UILabel()
    private let closeButton = UIButton(type: .system)
    private var themeOptions: [ThemeOptionCard] = []
    private var colorWells: [FluidColorWell] = []
    private var presetCells: [FluidPresetCell] = []
    private let previewCard = FluidPreviewCard()
    private let resetButton = ChipButton(title: L("Par défaut"), symbol: "arrow.counterclockwise")
    private let wellsRow = UIStackView()
    private let wellTitle = UILabel()
    private let presetTitle = UILabel()
    private let presetScroll = UIScrollView()
    private let note = UILabel()
    private var solidControl: SegmentedToggleView?
    private var buttonAccentControl: SegmentedToggleView?
    private let buttonAccentRow = UIStackView()
    private let buttonAccentWell = FluidColorWell(index: 0)
    private let opacitySlider = UISlider()
    private let opacityTitleLabel = UILabel()
    private let opacityValueLabel = UILabel()

    private enum ColorTarget {
        case background(Int)
        case buttonAccent
    }
    private var activeTarget: ColorTarget = .background(0)
    private var pendingColorWorkItem: DispatchWorkItem?
    private var pendingOpacityWorkItem: DispatchWorkItem?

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
        pendingColorWorkItem?.cancel()
        pendingColorWorkItem = nil
        pendingOpacityWorkItem?.cancel()
        pendingOpacityWorkItem = nil
        NotificationCenter.default.removeObserver(self)
    }

    private func setupLayout() {
        backgroundView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(backgroundView)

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

        NSLayoutConstraint.activate([
            backgroundView.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            backgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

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
            closeButton.heightAnchor.constraint(equalToConstant: 36)
        ])

        // Largeur de lecture confortable sur iPad, pleine largeur sur iPhone.
        let fullWidth = contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40)
        fullWidth.priority = UILayoutPriority(750)
        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 78),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
            contentStack.centerXAnchor.constraint(equalTo: scrollView.frameLayoutGuide.centerXAnchor),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20),
            contentStack.widthAnchor.constraint(lessThanOrEqualToConstant: 680),
            fullWidth
        ])

        let subtitle = UIFactory.subtitleLabel(L("Choisissez le thème, le fond fluide et la couleur des boutons."))
        contentStack.addArrangedSubview(subtitle)

        // MARK: Thème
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

        // MARK: Fond fluide
        let fluidTitleRow = UIStackView()
        fluidTitleRow.axis = .horizontal
        fluidTitleRow.alignment = .center
        fluidTitleRow.spacing = 10
        let fluidTitle = UIFactory.sectionLabel(L("Fond fluide"))
        fluidTitle.setContentHuggingPriority(.defaultLow, for: .horizontal)
        fluidTitleRow.addArrangedSubview(fluidTitle)
        resetButton.addAction(UIAction { [weak self] _ in self?.resetFluid() }, for: .touchUpInside)
        resetButton.setContentHuggingPriority(.required, for: .horizontal)
        resetButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        fluidTitleRow.addArrangedSubview(resetButton)
        contentStack.setCustomSpacing(22, after: contentStack.arrangedSubviews.last!)
        contentStack.addArrangedSubview(fluidTitleRow)
        contentStack.setCustomSpacing(10, after: fluidTitleRow)

        contentStack.addArrangedSubview(previewCard)
        contentStack.setCustomSpacing(8, after: previewCard)

        let previewCaption = UIFactory.captionLabel(L("Aperçu en direct : le fond se mélange lentement derrière un voile de brume, et le bouton montre la couleur et l'opacité choisies."))
        contentStack.setCustomSpacing(14, after: previewCard)
        contentStack.addArrangedSubview(previewCaption)
        contentStack.setCustomSpacing(14, after: previewCaption)

        // Type de fond : dégradé de trois couleurs ou couleur unique (V1.7.0).
        let solid = SegmentedToggleView(items: [
            .init(title: L("Dégradé"), symbol: "circle.hexagongrid.fill"),
            .init(title: L("Couleur unique"), symbol: "circle.fill")
        ], selectedIndex: AppSettings.shared.fluidSolidMode ? 1 : 0)
        solid.onChange = { [weak self] index in
            AppSettings.shared.fluidSolidMode = index == 1
            self?.refreshSelection()
        }
        solidControl = solid
        contentStack.addArrangedSubview(solid)
        contentStack.setCustomSpacing(14, after: solid)

        wellTitle.translatesAutoresizingMaskIntoConstraints = false
        wellTitle.font = ThemeManager.roundedScaledFont(size: 13, weight: .bold, textStyle: .footnote)
        wellTitle.adjustsFontForContentSizeCategory = true
        wellTitle.textColor = ThemeManager.shared.secondaryLabelColor
        wellTitle.numberOfLines = 0
        wellTitle.text = L("Vos trois couleurs")
        contentStack.addArrangedSubview(wellTitle)
        contentStack.setCustomSpacing(8, after: wellTitle)

        wellsRow.axis = .horizontal
        wellsRow.distribution = .fillEqually
        wellsRow.spacing = 10
        wellsRow.alignment = .fill
        for index in 0..<3 {
            let well = FluidColorWell(index: index)
            well.addAction(UIAction { [weak self] _ in self?.openPicker(for: .background(index), source: well) }, for: .touchUpInside)
            colorWells.append(well)
            wellsRow.addArrangedSubview(well)
        }
        contentStack.addArrangedSubview(wellsRow)

        let wellHint = UIFactory.captionLabel(L("Touchez une couleur pour la modifier."))
        contentStack.setCustomSpacing(6, after: wellsRow)
        contentStack.addArrangedSubview(wellHint)

        presetTitle.translatesAutoresizingMaskIntoConstraints = false
        presetTitle.font = ThemeManager.roundedScaledFont(size: 13, weight: .bold, textStyle: .footnote)
        presetTitle.adjustsFontForContentSizeCategory = true
        presetTitle.textColor = ThemeManager.shared.secondaryLabelColor
        presetTitle.numberOfLines = 0
        presetTitle.text = L("Palettes préréglées")
        contentStack.setCustomSpacing(18, after: wellHint)
        contentStack.addArrangedSubview(presetTitle)
        contentStack.setCustomSpacing(8, after: presetTitle)

        presetScroll.translatesAutoresizingMaskIntoConstraints = false
        presetScroll.showsHorizontalScrollIndicator = false
        presetScroll.alwaysBounceHorizontal = true
        let presetStack = UIStackView()
        presetStack.translatesAutoresizingMaskIntoConstraints = false
        presetStack.axis = .horizontal
        presetStack.spacing = 10
        presetStack.alignment = .fill
        presetScroll.addSubview(presetStack)
        for preset in AppSettings.fluidPresets {
            let cell = FluidPresetCell(preset: preset)
            cell.addAction(UIAction { [weak self] _ in self?.selectPreset(preset) }, for: .touchUpInside)
            presetCells.append(cell)
            presetStack.addArrangedSubview(cell)
        }
        NSLayoutConstraint.activate([
            presetStack.topAnchor.constraint(equalTo: presetScroll.contentLayoutGuide.topAnchor),
            presetStack.bottomAnchor.constraint(equalTo: presetScroll.contentLayoutGuide.bottomAnchor),
            presetStack.leadingAnchor.constraint(equalTo: presetScroll.contentLayoutGuide.leadingAnchor),
            presetStack.trailingAnchor.constraint(equalTo: presetScroll.contentLayoutGuide.trailingAnchor),
            presetStack.heightAnchor.constraint(equalTo: presetScroll.frameLayoutGuide.heightAnchor),
            presetScroll.heightAnchor.constraint(equalToConstant: 104)
        ])
        contentStack.addArrangedSubview(presetScroll)

        note.translatesAutoresizingMaskIntoConstraints = false
        note.font = .preferredFont(forTextStyle: .footnote)
        note.adjustsFontForContentSizeCategory = true
        note.textColor = .secondaryLabel
        note.numberOfLines = 0
        note.textAlignment = .center
        note.text = L("Le fond utilise ces couleurs. Les boutons reprennent la même palette, ou la couleur distincte choisie ci-dessous.")
        contentStack.setCustomSpacing(16, after: presetScroll)
        contentStack.addArrangedSubview(note)

        // MARK: Boutons et accents (V1.7.0)
        let buttonsTitle = UIFactory.sectionLabel(L("Boutons et accents"))
        contentStack.setCustomSpacing(24, after: note)
        contentStack.addArrangedSubview(buttonsTitle)
        contentStack.setCustomSpacing(8, after: buttonsTitle)

        let buttonMode = SegmentedToggleView(items: [
            .init(title: L("Comme le fond"), symbol: "circle.fill"),
            .init(title: L("Couleur distincte"), symbol: "paintbrush.fill")
        ], selectedIndex: AppSettings.shared.customButtonAccentEnabled ? 1 : 0)
        buttonMode.onChange = { [weak self] index in
            AppSettings.shared.customButtonAccentEnabled = index == 1
            self?.refreshSelection()
        }
        buttonAccentControl = buttonMode
        contentStack.addArrangedSubview(buttonMode)
        contentStack.setCustomSpacing(10, after: buttonMode)

        buttonAccentRow.axis = .horizontal
        buttonAccentRow.distribution = .fillEqually
        buttonAccentRow.spacing = 10
        buttonAccentRow.alignment = .fill
        buttonAccentWell.addAction(UIAction { [weak self] _ in
            guard let self = self else { return }
            self.openPicker(for: .buttonAccent, source: self.buttonAccentWell)
        }, for: .touchUpInside)
        buttonAccentRow.addArrangedSubview(buttonAccentWell)
        contentStack.addArrangedSubview(buttonAccentRow)
        contentStack.setCustomSpacing(16, after: buttonAccentRow)

        opacityTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        opacityTitleLabel.font = ThemeManager.roundedScaledFont(size: 15, weight: .semibold, textStyle: .subheadline)
        opacityTitleLabel.adjustsFontForContentSizeCategory = true
        opacityTitleLabel.textColor = .label
        opacityTitleLabel.text = L("Opacité des boutons")
        opacityTitleLabel.numberOfLines = 0
        opacityTitleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        opacityValueLabel.translatesAutoresizingMaskIntoConstraints = false
        opacityValueLabel.font = .preferredFont(forTextStyle: .footnote)
        opacityValueLabel.adjustsFontForContentSizeCategory = true
        opacityValueLabel.textColor = .secondaryLabel
        opacityValueLabel.textAlignment = .right
        opacityValueLabel.text = "100 %"
        opacityValueLabel.setContentHuggingPriority(.required, for: .horizontal)
        opacityValueLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        let opacityHeader = UIStackView(arrangedSubviews: [opacityTitleLabel, opacityValueLabel])
        opacityHeader.axis = .horizontal
        opacityHeader.alignment = .firstBaseline
        opacityHeader.spacing = 10
        contentStack.addArrangedSubview(opacityHeader)
        contentStack.setCustomSpacing(4, after: opacityHeader)

        opacitySlider.translatesAutoresizingMaskIntoConstraints = false
        opacitySlider.minimumValue = 0.30
        opacitySlider.maximumValue = 1.0
        opacitySlider.value = Float(AppSettings.shared.buttonOpacity)
        opacitySlider.minimumTrackTintColor = ThemeManager.shared.accentColor
        opacitySlider.maximumTrackTintColor = ThemeManager.shared.trackColor
        opacitySlider.accessibilityLabel = L("Opacité des boutons")
        opacitySlider.addAction(UIAction { [weak self] _ in self?.opacityChanged() }, for: .valueChanged)
        opacitySlider.addAction(UIAction { [weak self] _ in self?.flushOpacity() }, for: .touchUpInside)
        opacitySlider.addAction(UIAction { [weak self] _ in self?.flushOpacity() }, for: .touchUpOutside)
        opacitySlider.addAction(UIAction { [weak self] _ in self?.flushOpacity() }, for: .touchCancel)
        contentStack.addArrangedSubview(opacitySlider)
    }

    // MARK: - Actions

    private func select(_ mode: ThemeManager.Mode) {
        ThemeManager.shared.selectionHaptic()
        ThemeManager.shared.mode = mode
        refreshSelection()
    }

    private func selectPreset(_ preset: AppSettings.FluidPreset) {
        ThemeManager.shared.selectionHaptic()
        if AppSettings.shared.fluidSolidMode {
            AppSettings.shared.fluidSolidMode = false
        }
        AppSettings.shared.applyFluidPreset(preset)
        refreshSelection()
    }

    private func resetFluid() {
        ThemeManager.shared.selectionHaptic()
        AppSettings.shared.resetAppearance()
        refreshSelection()
    }

    private func openPicker(for target: ColorTarget, source: UIView) {
        ThemeManager.shared.selectionHaptic()
        activeTarget = target
        let picker = UIColorPickerViewController()
        picker.delegate = self
        picker.supportsAlpha = false
        switch target {
        case .background(let index):
            guard index >= 0, index < 3 else { return }
            let colors = AppSettings.shared.fluidColors
            picker.selectedColor = index < colors.count ? colors[index] : AppSettings.defaultFluidColors[index]
            picker.title = LF("Couleur %d", index + 1)
        case .buttonAccent:
            picker.selectedColor = AppSettings.shared.buttonAccentColor
            picker.title = L("Couleur des boutons")
        }
        if let popover = picker.popoverPresentationController {
            popover.sourceView = source
            popover.sourceRect = source.bounds
        }
        present(picker, animated: true)
    }

    /// Applique la couleur choisie sans bloquer le sélecteur : les événements
    /// continus du sélecteur sont regroupés (V1.7.0 : corrige l'écran blanc et
    /// le gel de l'app au changement d'une couleur).
    private func schedulePickedColor(_ color: UIColor) {
        pendingColorWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.pendingColorWorkItem = nil
            self?.commitPickedColor(color)
        }
        pendingColorWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.10, execute: work)
    }

    private func commitPickedColor(_ color: UIColor) {
        pendingColorWorkItem?.cancel()
        pendingColorWorkItem = nil
        switch activeTarget {
        case .background(let index):
            var colors = AppSettings.shared.fluidColors
            guard index >= 0, index < colors.count else { return }
            guard colors[index].hexString != color.hexString else { return }
            colors[index] = color
            AppSettings.shared.fluidColors = colors
        case .buttonAccent:
            guard AppSettings.shared.buttonAccentColor.hexString != color.hexString else { return }
            AppSettings.shared.buttonAccentColor = color
        }
        refreshSelection()
    }

    // MARK: - Opacité des boutons

    private func opacityChanged() {
        let value = CGFloat(opacitySlider.value)
        opacityValueLabel.text = "\(Int((value * 100).rounded())) %"
        opacitySlider.accessibilityValue = opacityValueLabel.text
        pendingOpacityWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.pendingOpacityWorkItem = nil
            self?.commitOpacity(value)
        }
        pendingOpacityWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08, execute: work)
    }

    private func flushOpacity() {
        pendingOpacityWorkItem?.cancel()
        pendingOpacityWorkItem = nil
        commitOpacity(CGFloat(opacitySlider.value))
    }

    private func commitOpacity(_ value: CGFloat) {
        let clamped = CGFloat(min(max(Double(value), 0.30), 1.0))
        guard abs(AppSettings.shared.buttonOpacity - clamped) >= 0.001 else { return }
        AppSettings.shared.buttonOpacity = clamped
        refreshSelection()
    }

    // MARK: - UIColorPickerViewControllerDelegate

    func colorPickerViewControllerDidSelectColor(_ viewController: UIColorPickerViewController) {
        schedulePickedColor(viewController.selectedColor)
    }

    func colorPickerViewControllerDidFinish(_ viewController: UIColorPickerViewController) {
        commitPickedColor(viewController.selectedColor)
    }

    // MARK: - Rafraîchissement

    private func refreshSelection() {
        let currentMode = ThemeManager.shared.mode
        for option in themeOptions {
            option.setChosen(option.mode == currentMode)
        }

        let solid = AppSettings.shared.fluidSolidMode
        solidControl?.select(solid ? 1 : 0)
        let colors = AppSettings.shared.fluidColors
        wellTitle.text = solid ? L("Couleur unique") : L("Vos trois couleurs")
        for (index, well) in colorWells.enumerated() where index < colors.count {
            well.setColor(colors[index], index: index)
            well.setCaption(solid ? L("Couleur unique") : LF("Couleur %d", index + 1))
            well.isHidden = solid && index != 0
        }
        let preset = AppSettings.shared.matchingFluidPreset
        for cell in presetCells {
            cell.setChosen(cell.preset.id == preset?.id && !solid)
        }
        presetTitle.isHidden = solid
        presetScroll.isHidden = solid

        let customButtons = AppSettings.shared.customButtonAccentEnabled
        buttonAccentControl?.select(customButtons ? 1 : 0)
        buttonAccentRow.isHidden = !customButtons
        buttonAccentWell.setColor(AppSettings.shared.buttonAccentColor, index: 0)
        buttonAccentWell.setCaption(L("Couleur des boutons"))

        opacitySlider.value = Float(AppSettings.shared.buttonOpacity)
        opacitySlider.minimumTrackTintColor = ThemeManager.shared.accentColor
        opacitySlider.maximumTrackTintColor = ThemeManager.shared.trackColor
        opacityValueLabel.text = "\(Int((AppSettings.shared.buttonOpacity * 100).rounded())) %"
        opacitySlider.accessibilityValue = opacityValueLabel.text

        let isDefault = preset?.id == AppSettings.fluidPresets.first?.id && !solid && !customButtons
            && AppSettings.shared.buttonOpacity >= 0.999
        resetButton.isHidden = isDefault
        previewCard.refreshColors()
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

// MARK: - Aperçu animé du trio fluide

private final class FluidPreviewCard: UIView {

    private let previewBackground = FluidBackgroundView()
    private let sampleButton = UIView()
    private let sampleGradient = CAGradientLayer()
    private let sampleLabel = UILabel()

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 24
        layer.cornerCurve = .continuous
        layer.masksToBounds = true
        layer.borderWidth = 0.7

        previewBackground.isUserInteractionEnabled = false
        addSubview(previewBackground)

        sampleButton.translatesAutoresizingMaskIntoConstraints = false
        sampleButton.isUserInteractionEnabled = false
        sampleButton.layer.cornerRadius = 16
        sampleButton.layer.cornerCurve = .continuous
        sampleButton.layer.masksToBounds = true
        sampleButton.layer.shadowColor = UIColor.black.cgColor
        sampleButton.layer.shadowOpacity = 0.18
        sampleButton.layer.shadowRadius = 10
        sampleButton.layer.shadowOffset = CGSize(width: 0, height: 5)
        sampleGradient.startPoint = CGPoint(x: 0.0, y: 0.0)
        sampleGradient.endPoint = CGPoint(x: 1.0, y: 1.0)
        sampleGradient.cornerRadius = 16
        sampleButton.layer.insertSublayer(sampleGradient, at: 0)
        addSubview(sampleButton)

        sampleLabel.translatesAutoresizingMaskIntoConstraints = false
        sampleLabel.isUserInteractionEnabled = false
        sampleLabel.font = ThemeManager.roundedScaledFont(size: 14, weight: .semibold, textStyle: .subheadline)
        sampleLabel.adjustsFontForContentSizeCategory = true
        sampleLabel.text = L("Bouton d'accent")
        sampleLabel.numberOfLines = 1
        sampleLabel.adjustsFontSizeToFitWidth = true
        sampleLabel.minimumScaleFactor = 0.8
        sampleButton.addSubview(sampleLabel)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 148),
            previewBackground.topAnchor.constraint(equalTo: topAnchor),
            previewBackground.bottomAnchor.constraint(equalTo: bottomAnchor),
            previewBackground.leadingAnchor.constraint(equalTo: leadingAnchor),
            previewBackground.trailingAnchor.constraint(equalTo: trailingAnchor),

            sampleButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            sampleButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -18),
            sampleButton.widthAnchor.constraint(lessThanOrEqualToConstant: 220),
            sampleButton.heightAnchor.constraint(equalToConstant: 46),
            sampleLabel.leadingAnchor.constraint(equalTo: sampleButton.leadingAnchor, constant: 16),
            sampleLabel.trailingAnchor.constraint(equalTo: sampleButton.trailingAnchor, constant: -16),
            sampleLabel.centerYAnchor.constraint(equalTo: sampleButton.centerYAnchor)
        ])
        refreshColors()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        sampleGradient.frame = sampleButton.bounds
        sampleGradient.cornerRadius = 16
        layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
    }

    func refreshColors() {
        let theme = ThemeManager.shared
        sampleGradient.colors = theme.accentGradientPair
        sampleLabel.textColor = theme.buttonForegroundColor
    }
}

// MARK: - Pastille de couleur du trio

private final class FluidColorWell: UIControl {

    private let index: Int
    private let circle = UIView()
    private let check = UIImageView()
    private let captionLabel = UILabel()
    private let gradientRing = CAGradientLayer()

    init(index: Int) {
        self.index = index
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ThemeManager.shared.elevatedCardColor
        layer.cornerRadius = 18
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.7

        circle.translatesAutoresizingMaskIntoConstraints = false
        circle.layer.cornerRadius = 25
        circle.layer.borderWidth = 1
        circle.layer.borderColor = UIColor.black.withAlphaComponent(0.08).cgColor
        circle.isUserInteractionEnabled = false
        circle.layer.masksToBounds = true
        circle.layer.addSublayer(gradientRing)
        circle.layer.shadowColor = UIColor.black.cgColor
        circle.layer.shadowOpacity = 0.18
        circle.layer.shadowRadius = 3
        circle.layer.shadowOffset = CGSize(width: 0, height: 2)

        check.translatesAutoresizingMaskIntoConstraints = false
        check.image = UIImage(systemName: "hand.tap.fill",
                              withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold))
        check.contentMode = .center
        check.isHidden = true
        circle.addSubview(check)

        captionLabel.translatesAutoresizingMaskIntoConstraints = false
        captionLabel.font = ThemeManager.roundedScaledFont(size: 12, weight: .semibold, textStyle: .caption1)
        captionLabel.adjustsFontForContentSizeCategory = true
        captionLabel.textColor = .secondaryLabel
        captionLabel.textAlignment = .center
        captionLabel.text = LF("Couleur %d", index + 1)
        captionLabel.numberOfLines = 0

        addSubview(circle)
        addSubview(captionLabel)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 98),
            circle.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            circle.centerXAnchor.constraint(equalTo: centerXAnchor),
            circle.widthAnchor.constraint(equalToConstant: 50),
            circle.heightAnchor.constraint(equalToConstant: 50),
            check.centerXAnchor.constraint(equalTo: circle.centerXAnchor),
            check.centerYAnchor.constraint(equalTo: circle.centerYAnchor),
            captionLabel.topAnchor.constraint(equalTo: circle.bottomAnchor, constant: 8),
            captionLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            captionLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            captionLabel.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -8)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientRing.frame = circle.bounds
        gradientRing.cornerRadius = 25
        layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
    }

    func setColor(_ color: UIColor, index: Int) {
        gradientRing.colors = [color.cgColor, color.cgColor]
        check.isHidden = false
        check.tintColor = color.readableForeground.withAlphaComponent(0.92)
        accessibilityLabel = LF("Couleur %d", index + 1)
        accessibilityValue = color.hexString
        accessibilityHint = L("Touchez pour modifier cette couleur.")
    }

    /// Texte sous la pastille (« Couleur 1 », « Couleur unique »…).
    func setCaption(_ text: String) {
        captionLabel.text = text
        accessibilityLabel = text
    }
}

// MARK: - Palette préréglée

private final class FluidPresetCell: UIControl {

    let preset: AppSettings.FluidPreset
    private let circle = UIView()
    private let gradient = CAGradientLayer()
    private let nameLabel = UILabel()
    private let check = UIImageView()

    init(preset: AppSettings.FluidPreset) {
        self.preset = preset
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ThemeManager.shared.elevatedCardColor
        layer.cornerRadius = 18
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.7

        circle.translatesAutoresizingMaskIntoConstraints = false
        circle.isUserInteractionEnabled = false
        circle.layer.cornerRadius = 24
        circle.layer.masksToBounds = true
        gradient.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradient.endPoint = CGPoint(x: 1.0, y: 1.0)
        gradient.colors = preset.colors.map { $0.cgColor }
        circle.layer.addSublayer(gradient)
        circle.layer.borderWidth = 1
        circle.layer.borderColor = UIColor.black.withAlphaComponent(0.08).cgColor

        check.translatesAutoresizingMaskIntoConstraints = false
        check.image = UIImage(systemName: "checkmark",
                              withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .heavy))
        check.contentMode = .center
        check.tintColor = ThemeManager.shared.accentForegroundColor
        check.isHidden = true
        circle.addSubview(check)

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = ThemeManager.roundedScaledFont(size: 12, weight: .semibold, textStyle: .caption1)
        nameLabel.adjustsFontForContentSizeCategory = true
        nameLabel.textColor = .secondaryLabel
        nameLabel.textAlignment = .center
        nameLabel.text = preset.name
        nameLabel.numberOfLines = 0

        addSubview(circle)
        addSubview(nameLabel)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(greaterThanOrEqualToConstant: 92),
            circle.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            circle.centerXAnchor.constraint(equalTo: centerXAnchor),
            circle.widthAnchor.constraint(equalToConstant: 48),
            circle.heightAnchor.constraint(equalToConstant: 48),
            check.centerXAnchor.constraint(equalTo: circle.centerXAnchor),
            check.centerYAnchor.constraint(equalTo: circle.centerYAnchor),
            nameLabel.topAnchor.constraint(equalTo: circle.bottomAnchor, constant: 6),
            nameLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            nameLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            nameLabel.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -8)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = preset.name
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradient.frame = circle.bounds
        gradient.cornerRadius = 24
        layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        let accent = ThemeManager.shared.accentColor
        if layer.borderWidth > 1 {
            layer.borderColor = accent.withAlphaComponent(0.85).cgColor
        } else {
            layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        }
    }

    func setChosen(_ chosen: Bool) {
        check.isHidden = !chosen
        check.tintColor = ThemeManager.shared.accentForegroundColor
        let accent = ThemeManager.shared.accentColor
        layer.borderWidth = chosen ? 1.6 : 0.7
        layer.borderColor = (chosen ? accent.withAlphaComponent(0.85)
                                    : ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection)).cgColor
        nameLabel.textColor = chosen ? accent : .secondaryLabel
        accessibilityTraits = chosen ? [.button, .selected] : .button
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.8 : 1.0 }
    }
}
