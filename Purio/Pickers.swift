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
        backgroundColor = ThemeManager.shared.cardColor
        layer.cornerRadius = 14
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.7

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedFont(size: 15, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.text = title
        titleLabel.setContentHuggingPriority(.required, for: .horizontal)
        titleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        valueLabel.translatesAutoresizingMaskIntoConstraints = false
        valueLabel.font = .preferredFont(forTextStyle: .subheadline)
        valueLabel.textColor = .secondaryLabel
        valueLabel.text = value
        valueLabel.textAlignment = .right
        valueLabel.numberOfLines = 1
        valueLabel.adjustsFontSizeToFitWidth = true
        valueLabel.minimumScaleFactor = 0.75

        chevron.translatesAutoresizingMaskIntoConstraints = false
        chevron.tintColor = .tertiaryLabel
        chevron.contentMode = .center
        chevron.setContentHuggingPriority(.required, for: .horizontal)
        chevron.setContentCompressionResistancePriority(.required, for: .horizontal)

        addSubview(titleLabel)
        addSubview(valueLabel)
        addSubview(chevron)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 52),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            valueLabel.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 10),
            valueLabel.trailingAnchor.constraint(equalTo: chevron.leadingAnchor, constant: -8),
            valueLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            chevron.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            chevron.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        refreshStyle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setValue(_ text: String) {
        valueLabel.text = text
        accessibilityLabel = titleLabel.text
        accessibilityValue = text
    }

    private func refreshStyle() {
        let accent = ThemeManager.shared.accentColor
        layer.borderWidth = isActive ? 1.6 : 0.7
        layer.borderColor = (isActive ? accent : ThemeManager.shared.cardBorderColor).resolvedColor(with: traitCollection).cgColor
        valueLabel.textColor = isActive ? accent : .secondaryLabel
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.8 : 1.0 }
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
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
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
            sheet.preferredCornerRadius = 24
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedFont(size: 22, weight: .bold)
        titleLabel.textColor = .label
        titleLabel.text = L("Choisir un mois")
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.7
        view.addSubview(titleLabel)

        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.backgroundColor = .tertiarySystemFill
        closeButton.layer.cornerRadius = 16
        closeButton.tintColor = .secondaryLabel
        closeButton.setImage(UIImage(systemName: "xmark",
                                     withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)),
                             for: .normal)
        closeButton.accessibilityLabel = L("Fermer")
        closeButton.addAction(UIAction { [weak self] _ in self?.dismiss(animated: true) }, for: .touchUpInside)
        view.addSubview(closeButton)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.separatorStyle = .none
        tableView.contentInset.bottom = 20
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: closeButton.leadingAnchor, constant: -12),

            closeButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            closeButton.widthAnchor.constraint(equalToConstant: 32),
            closeButton.heightAnchor.constraint(equalToConstant: 32),

            tableView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),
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
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.backgroundColor = ThemeManager.shared.cardColor
        cell.selectionStyle = .default
        var content = UIListContentConfiguration.subtitleCell()
        let raw = Localizer.shared.monthYearText(year: month.year, month: month.month)
        content.text = String(raw.prefix(1)).uppercased() + String(raw.dropFirst())
        let bytes = ByteCountFormatter.string(fromByteCount: month.bytes, countStyle: .file)
        content.secondaryText = "\(LCount("%d élément", "%d éléments", month.count)) · \(bytes)"
        content.textProperties.font = ThemeManager.roundedFont(size: 16, weight: .semibold)
        content.textProperties.color = .label
        content.secondaryTextProperties.font = .preferredFont(forTextStyle: .footnote)
        content.secondaryTextProperties.color = .secondaryLabel
        cell.contentConfiguration = content
        if month.key == selectedKey {
            let check = UIImageView(image: UIImage(systemName: "checkmark.circle.fill",
                                                   withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)))
            check.tintColor = ThemeManager.shared.accentColor
            cell.accessoryView = check
        } else {
            cell.accessoryView = nil
        }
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
    private let pickerView = UIPickerView()
    private let validateButton = ActionButton(style: .primary, title: L("Valider"), height: 50)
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
            sheet.preferredCornerRadius = 24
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
        titleLabel.font = ThemeManager.roundedFont(size: 22, weight: .bold)
        titleLabel.textColor = .label
        titleLabel.text = mode == .single ? L("Choisir un jour") : L("Choisir une plage")
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.7
        view.addSubview(titleLabel)

        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.backgroundColor = .tertiarySystemFill
        closeButton.layer.cornerRadius = 16
        closeButton.tintColor = .secondaryLabel
        closeButton.setImage(UIImage(systemName: "xmark",
                                     withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)),
                             for: .normal)
        closeButton.accessibilityLabel = L("Fermer")
        closeButton.addAction(UIAction { [weak self] _ in self?.dismiss(animated: true) }, for: .touchUpInside)
        view.addSubview(closeButton)

        rowsStack.translatesAutoresizingMaskIntoConstraints = false
        rowsStack.axis = .vertical
        rowsStack.spacing = 8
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
        view.addSubview(pickerView)

        view.addSubview(validateButton)
        validateButton.addAction(UIAction { [weak self] _ in
            guard let self = self else { return }
            ThemeManager.shared.selectionHaptic()
            let pickedStart = self.start
            let pickedEnd = self.end
            self.dismiss(animated: true) {
                self.onPick(pickedStart, pickedEnd)
            }
        }, for: .touchUpInside)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: closeButton.leadingAnchor, constant: -12),

            closeButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            closeButton.widthAnchor.constraint(equalToConstant: 32),
            closeButton.heightAnchor.constraint(equalToConstant: 32),

            rowsStack.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 14),
            rowsStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            rowsStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            hint.topAnchor.constraint(equalTo: rowsStack.bottomAnchor, constant: 12),
            hint.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            hint.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),

            pickerView.topAnchor.constraint(equalTo: hint.bottomAnchor, constant: 4),
            pickerView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            pickerView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            pickerView.heightAnchor.constraint(equalToConstant: 190),

            validateButton.topAnchor.constraint(equalTo: pickerView.bottomAnchor, constant: 8),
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
