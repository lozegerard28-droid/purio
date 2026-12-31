//
//  Pickers.swift
//  Purio
//
//  Feuilles de sélection : liste des mois, choix jour + mois (jour seul ou
//  plage de jours, sans année : valable pour toutes les années).
//

import UIKit

// MARK: - Ligne sélectionnable (libellé + valeur)

final class PickerRow: UIControl {

    private let titleLabel = UILabel()
    private let valueLabel = UILabel()
    private let chevron = UIImageView(image: UIImage(systemName: "chevron.right",
                                                     withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)))

    var isActive: Bool = false {
        didSet { refreshStyle() }
    }

    init(title: String, value: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ThemeManager.shared.elevatedCardColor
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.7

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 15.5, weight: .semibold, textStyle: .subheadline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.text = title
        titleLabel.numberOfLines = 0
        titleLabel.setContentHuggingPriority(.required, for: .horizontal)
        titleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        valueLabel.translatesAutoresizingMaskIntoConstraints = false
        valueLabel.font = .preferredFont(forTextStyle: .subheadline)
        valueLabel.adjustsFontForContentSizeCategory = true
        valueLabel.textColor = .secondaryLabel
        valueLabel.text = value
        valueLabel.textAlignment = .right
        valueLabel.numberOfLines = 0
        valueLabel.lineBreakMode = .byWordWrapping
        valueLabel.setContentCompressionResistancePriority(.required, for: .vertical)

        chevron.translatesAutoresizingMaskIntoConstraints = false
        chevron.tintColor = .tertiaryLabel
        chevron.contentMode = .center
        chevron.setContentHuggingPriority(.required, for: .horizontal)
        chevron.setContentCompressionResistancePriority(.required, for: .horizontal)

        addSubview(titleLabel)
        addSubview(valueLabel)
        addSubview(chevron)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 56),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            titleLabel.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 12),
            titleLabel.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -12),
            valueLabel.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 10),
            valueLabel.trailingAnchor.constraint(equalTo: chevron.leadingAnchor, constant: -8),
            valueLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            valueLabel.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 10),
            valueLabel.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -10),
            chevron.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            chevron.centerYAnchor.constraint(equalTo: centerYAnchor),
            chevron.widthAnchor.constraint(equalToConstant: 10)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = title
        accessibilityValue = value
        refreshStyle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setValue(_ text: String) {
        valueLabel.text = text
        accessibilityValue = text
    }

    func refreshStyle() {
        let accent = ThemeManager.shared.accentColor
        layer.borderWidth = isActive ? 1.6 : 0.7
        layer.borderColor = (isActive ? accent : ThemeManager.shared.cardBorderColor).resolvedColor(with: traitCollection).cgColor
        valueLabel.textColor = isActive ? accent : .secondaryLabel
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.75 : 1.0 }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        refreshStyle()
    }
}

// MARK: - Feuille : liste des mois

final class MonthPickerViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {

    private let months: [PhotoAnalyzer.MonthInfo]
    private let selectedKey: Int?
    private let onSelect: (PhotoAnalyzer.MonthInfo) -> Void
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let titleLabel = UILabel()
    private let closeButton = UIButton(type: .system)

    init(months: [PhotoAnalyzer.MonthInfo], selectedKey: Int?, onSelect: @escaping (PhotoAnalyzer.MonthInfo) -> Void) {
        self.months = months
        self.selectedKey = selectedKey
        self.onSelect = onSelect
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        if let sheet = sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 28
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 24, weight: .bold, textStyle: .title2)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.text = L("Choisir un mois")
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

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 76
        tableView.contentInset = UIEdgeInsets(top: 6, left: 0, bottom: 24, right: 0)
        tableView.register(MonthPickerCell.self, forCellReuseIdentifier: MonthPickerCell.reuseIdentifier)
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 18),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: closeButton.leadingAnchor, constant: -12),

            closeButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            closeButton.widthAnchor.constraint(equalToConstant: 36),
            closeButton.heightAnchor.constraint(equalToConstant: 36),

            tableView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 10),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        months.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let month = months[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: MonthPickerCell.reuseIdentifier, for: indexPath) as! MonthPickerCell
        let raw = Localizer.shared.monthYearText(year: month.year, month: month.month)
        let title = String(raw.prefix(1)).uppercased() + String(raw.dropFirst())
        let bytes = ByteCountFormatter.string(fromByteCount: month.bytes, countStyle: .file)
        let detail = "\(LCount("%d élément", "%d éléments", month.count)) · \(bytes)"
        cell.configure(title: title, detail: detail, selected: month.key == selectedKey)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        ThemeManager.shared.selectionHaptic()
        let month = months[indexPath.row]
        dismiss(animated: true) { [onSelect] in
            onSelect(month)
        }
    }
}

// MARK: - Cellule de mois

private final class MonthPickerCell: UITableViewCell {

    static let reuseIdentifier = "MonthPickerCell"

    private let card = UIView()
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let check = UIImageView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none

        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = ThemeManager.shared.elevatedCardColor
        card.layer.cornerRadius = 18
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 0.7
        card.layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        contentView.addSubview(card)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 16, weight: .semibold, textStyle: .headline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.numberOfLines = 0

        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        detailLabel.font = .preferredFont(forTextStyle: .footnote)
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.textColor = .secondaryLabel
        detailLabel.numberOfLines = 0

        let textStack = UIStackView(arrangedSubviews: [titleLabel, detailLabel])
        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.axis = .vertical
        textStack.spacing = 2

        check.translatesAutoresizingMaskIntoConstraints = false
        check.image = UIImage(systemName: "checkmark.circle.fill",
                              withConfiguration: UIImage.SymbolConfiguration(pointSize: 21, weight: .semibold))
        check.contentMode = .center
        check.setContentHuggingPriority(.required, for: .horizontal)
        check.setContentCompressionResistancePriority(.required, for: .horizontal)

        card.addSubview(textStack)
        card.addSubview(check)
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            card.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),
            card.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            card.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),

            textStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            textStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
            textStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: check.leadingAnchor, constant: -10),

            check.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            check.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            check.widthAnchor.constraint(equalToConstant: 26)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(title: String, detail: String, selected: Bool) {
        titleLabel.text = title
        detailLabel.text = detail
        let accent = ThemeManager.shared.accentColor
        check.isHidden = !selected
        check.tintColor = accent
        card.layer.borderColor = (selected ? accent : ThemeManager.shared.cardBorderColor).resolvedColor(with: traitCollection).cgColor
        card.layer.borderWidth = selected ? 1.5 : 0.7
        card.backgroundColor = selected ? ThemeManager.shared.softAccentColor : ThemeManager.shared.elevatedCardColor
        accessibilityTraits = selected ? [.button, .selected] : .button
        accessibilityLabel = "\(title), \(detail)"
    }
}

// MARK: - Feuille : jour + mois (jour seul ou plage)

final class DayMonthPickerViewController: UIViewController, UIPickerViewDataSource, UIPickerViewDelegate {

    enum Mode {
        case single
        case range
    }

    private let mode: Mode
    private var start: DayMonth
    private var end: DayMonth
    private var editingEnd = false
    private let onPick: (DayMonth, DayMonth) -> Void

    private let titleLabel = UILabel()
    private let closeButton = UIButton(type: .system)
    private let rowsStack = UIStackView()
    private let pickerCard = CardView(radius: 22)
    private let pickerView = UIPickerView()
    private let validateButton = ActionButton(style: .primary, title: L("Valider"), height: 52)
    private var startRow: PickerRow?
    private var endRow: PickerRow?

    init(mode: Mode, start: DayMonth, end: DayMonth, onPick: @escaping (DayMonth, DayMonth) -> Void) {
        self.mode = mode
        self.start = DayMonth.clamped(day: start.day, month: start.month)
        self.end = DayMonth.clamped(day: end.day, month: end.month)
        self.onPick = onPick
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        if let sheet = sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 28
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private var current: DayMonth {
        get { editingEnd && mode == .range ? end : start }
        set {
            if editingEnd && mode == .range {
                end = newValue
            } else {
                start = newValue
            }
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 24, weight: .bold, textStyle: .title2)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.text = mode == .single ? L("Choisir un jour") : L("Choisir une plage")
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

        rowsStack.translatesAutoresizingMaskIntoConstraints = false
        rowsStack.axis = .vertical
        rowsStack.spacing = 10
        view.addSubview(rowsStack)

        if mode == .single {
            let row = PickerRow(title: L("Jour"), value: start.text)
            rowsStack.addArrangedSubview(row)
            startRow = row
        } else {
            let first = PickerRow(title: L("Du"), value: start.text)
            first.isActive = true
            first.addAction(UIAction { [weak self] _ in self?.selectRow(editingEnd: false) }, for: .touchUpInside)
            rowsStack.addArrangedSubview(first)
            startRow = first

            let second = PickerRow(title: L("Au"), value: end.text)
            second.addAction(UIAction { [weak self] _ in self?.selectRow(editingEnd: true) }, for: .touchUpInside)
            rowsStack.addArrangedSubview(second)
            endRow = second
        }

        let hint = UILabel()
        hint.translatesAutoresizingMaskIntoConstraints = false
        hint.font = .preferredFont(forTextStyle: .footnote)
        hint.textColor = .secondaryLabel
        hint.numberOfLines = 0
        hint.textAlignment = .center
        hint.text = L("Sans année : ces dates s'appliquent à toutes les années de votre photothèque.")
        view.addSubview(hint)

        pickerView.translatesAutoresizingMaskIntoConstraints = false
        pickerView.dataSource = self
        pickerView.delegate = self
        pickerCard.addSubview(pickerView)
        view.addSubview(pickerCard)

        validateButton.addAction(UIAction { [weak self] _ in
            guard let self = self else { return }
            ThemeManager.shared.selectionHaptic()
            let pickedStart = self.start
            let pickedEnd = self.end
            self.dismiss(animated: true) {
                self.onPick(pickedStart, pickedEnd)
            }
        }, for: .touchUpInside)
        view.addSubview(validateButton)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 18),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: closeButton.leadingAnchor, constant: -12),

            closeButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            closeButton.widthAnchor.constraint(equalToConstant: 36),
            closeButton.heightAnchor.constraint(equalToConstant: 36),

            rowsStack.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 16),
            rowsStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            rowsStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            hint.topAnchor.constraint(equalTo: rowsStack.bottomAnchor, constant: 12),
            hint.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            hint.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),

            pickerCard.topAnchor.constraint(equalTo: hint.bottomAnchor, constant: 8),
            pickerCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            pickerCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            pickerCard.heightAnchor.constraint(equalToConstant: 196),

            pickerView.topAnchor.constraint(equalTo: pickerCard.topAnchor, constant: 4),
            pickerView.bottomAnchor.constraint(equalTo: pickerCard.bottomAnchor, constant: -4),
            pickerView.leadingAnchor.constraint(equalTo: pickerCard.leadingAnchor, constant: 8),
            pickerView.trailingAnchor.constraint(equalTo: pickerCard.trailingAnchor, constant: -8),

            validateButton.topAnchor.constraint(equalTo: pickerCard.bottomAnchor, constant: 14),
            validateButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            validateButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            validateButton.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12)
        ])

        syncPicker()
    }

    private func selectRow(editingEnd: Bool) {
        ThemeManager.shared.selectionHaptic()
        self.editingEnd = editingEnd
        startRow?.isActive = !editingEnd
        endRow?.isActive = editingEnd
        syncPicker()
    }

    private func syncPicker() {
        let value = current
        pickerView.reloadAllComponents()
        pickerView.selectRow(max(0, value.day - 1), inComponent: 0, animated: false)
        pickerView.selectRow(max(0, value.month - 1), inComponent: 1, animated: false)
    }

    private func refreshRows() {
        startRow?.setValue(start.text)
        endRow?.setValue(end.text)
    }

    // MARK: - UIPickerView

    func numberOfComponents(in pickerView: UIPickerView) -> Int {
        2
    }

    func pickerView(_ pickerView: UIPickerView, numberOfRowsInComponent component: Int) -> Int {
        if component == 0 {
            return DayMonth.maxDays[current.month - 1]
        }
        return 12
    }

    func pickerView(_ pickerView: UIPickerView, titleForRow row: Int, forComponent component: Int) -> String? {
        if component == 0 {
            return "\(row + 1)"
        }
        return Localizer.shared.capitalizedMonthName(row + 1)
    }

    func pickerView(_ pickerView: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
        var value = current
        if component == 0 {
            value.day = row + 1
        } else {
            value.month = row + 1
        }
        let clamped = DayMonth.clamped(day: value.day, month: value.month)
        current = clamped
        refreshRows()
        if clamped.day != value.day || component == 1 {
            pickerView.reloadComponent(0)
            pickerView.selectRow(max(0, clamped.day - 1), inComponent: 0, animated: false)
        }
        ThemeManager.shared.selectionHaptic()
    }
}
