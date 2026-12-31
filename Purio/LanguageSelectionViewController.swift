//
//  LanguageSelectionViewController.swift
//  Purio
//
//  Choix de la langue de l'interface : « Système » (langue de l'iPhone) ou
//  l'une des 34 langues proposées. Le changement s'applique immédiatement.
//

import UIKit

final class LanguageSelectionViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {

    private let languages = AppLanguage.allCases
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor
        navigationItem.title = L("Langue")
        navigationItem.largeTitleDisplayMode = .never
        navigationController?.navigationBar.tintColor = ThemeManager.shared.accentColor

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "LanguageCell")
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        tableView.reloadData()
    }

    // MARK: - UITableViewDataSource

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        languages.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let language = languages[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: "LanguageCell", for: indexPath)
        cell.backgroundColor = ThemeManager.shared.elevatedCardColor
        var content = UIListContentConfiguration.subtitleCell()
        content.text = language.nativeName
        if language == .system {
            content.secondaryText = LF("Suit la langue de l'iPhone (%@)", AppLanguage.system.resolved.nativeName)
        } else {
            content.secondaryText = nil
        }
        content.textProperties.font = ThemeManager.roundedScaledFont(size: 16, weight: .medium, textStyle: .body)
        content.textProperties.color = .label
        content.secondaryTextProperties.font = .preferredFont(forTextStyle: .footnote)
        content.secondaryTextProperties.color = .secondaryLabel
        cell.contentConfiguration = content
        if AppLanguage.stored == language {
            let check = UIImageView(image: UIImage(systemName: "checkmark.circle.fill",
                                                   withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)))
            check.tintColor = ThemeManager.shared.accentColor
            cell.accessoryView = check
            cell.accessibilityTraits = [.button, .selected]
        } else {
            cell.accessoryView = nil
            cell.accessibilityTraits = .button
        }
        return cell
    }

    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        L("Choisissez « Système » pour suivre la langue de l'iPhone. Le français est la langue d'origine de Purio.")
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let language = languages[indexPath.row]
        guard language != AppLanguage.stored else { return }
        ThemeManager.shared.selectionHaptic()
        AppLanguage.stored = language
        Localizer.shared.reload()
        NotificationCenter.default.post(name: .didChangeLanguage, object: nil)
    }
}
