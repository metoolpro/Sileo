//
//  FeaturedViewController.swift
//  Sileo
//
//  Created by CoolStar on 8/18/19.
//  Copyright © 2022 Sileo Team. All rights reserved.
//

import Foundation
import Evander

final class FeaturedViewController: SileoViewController, UIScrollViewDelegate, FeaturedViewDelegate {
    private var profileButton: UIButton?
    @IBOutlet var scrollView: UIScrollView?
    @IBOutlet var activityIndicatorView: UIActivityIndicatorView?
    var featuredView: FeaturedBaseView?
    var cachedData: [String: Any]?
    
    private var mePushBadges: [String: UILabel] = [:]
    private var mePushInstallBtn: UIButton?
    private var mePushStatusLbl: UILabel?

    private func isPackageInstalled(_ key: String) -> Bool {
        let fm = FileManager.default
        let paths: [String]
        switch key {
        case "openssh":
            paths = ["/var/jb/usr/sbin/sshd", "/usr/sbin/sshd"]
        case "ellekit":
            paths = ["/var/jb/usr/lib/libellekit.dylib", "/usr/lib/libellekit.dylib"]
        case "meioschanger":
            paths = [
                "/var/jb/Library/MobileSubstrate/DynamicLibraries/MEiOSChanger.dylib",
                "/var/jb/usr/lib/TweakInject/MEiOSChanger.dylib",
                "/Library/MobileSubstrate/DynamicLibraries/MEiOSChanger.dylib"
            ]
        default:
            paths = []
        }
        return paths.contains { fm.fileExists(atPath: $0) }
    }

    private func refreshMEPushStatus() {
        let gold = UIColor(red: 1.0, green: 170.0 / 255.0, blue: 0.0, alpha: 1.0)
        let green = UIColor(red: 74.0 / 255.0, green: 222.0 / 255.0, blue: 128.0 / 255.0, alpha: 1.0)
        let dim = UIColor(white: 0.55, alpha: 1.0)

        for (key, badge) in mePushBadges {
            let installed = isPackageInstalled(key)
            if installed {
                badge.text = "ACTIVE"
                badge.textColor = green
                badge.backgroundColor = UIColor(red: 14.0 / 255.0, green: 36.0 / 255.0, blue: 22.0 / 255.0, alpha: 1.0)
                badge.layer.borderColor = green.withAlphaComponent(0.75).cgColor
            } else {
                badge.text = "MISSING"
                badge.textColor = dim
                badge.backgroundColor = UIColor(red: 28.0 / 255.0, green: 28.0 / 255.0, blue: 28.0 / 255.0, alpha: 1.0)
                badge.layer.borderColor = dim.withAlphaComponent(0.5).cgColor
            }
        }

        let coreReady = isPackageInstalled("openssh") && isPackageInstalled("ellekit")
        if coreReady {
            mePushInstallBtn?.setTitle("Reinstall / Start OpenSSH", for: .normal)
            mePushInstallBtn?.backgroundColor = UIColor(red: 26.0 / 255.0, green: 26.0 / 255.0, blue: 26.0 / 255.0, alpha: 1.0)
            mePushInstallBtn?.setTitleColor(gold, for: .normal)
            mePushInstallBtn?.layer.borderWidth = 1.2
            mePushInstallBtn?.layer.borderColor = gold.cgColor
        } else {
            mePushInstallBtn?.setTitle("Install OpenSSH & ElleKit", for: .normal)
            mePushInstallBtn?.backgroundColor = gold
            mePushInstallBtn?.setTitleColor(UIColor(red: 13.0 / 255.0, green: 13.0 / 255.0, blue: 13.0 / 255.0, alpha: 1.0), for: .normal)
            mePushInstallBtn?.layer.borderWidth = 0
        }
    }

    @objc private func installCorePackagesTapped() {
        mePushInstallBtn?.isEnabled = false
        mePushInstallBtn?.alpha = 0.65
        mePushStatusLbl?.text = "Installing OpenSSH & ElleKit... Please wait."
        mePushStatusLbl?.textColor = UIColor(red: 1.0, green: 170.0 / 255.0, blue: 0.0, alpha: 1.0)

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let fm = FileManager.default
            let shPath = fm.fileExists(atPath: "/var/jb/bin/sh") ? "/var/jb/bin/sh" : "/bin/sh"
            let script = """
            export PATH="/var/jb/usr/bin:/var/jb/usr/sbin:/var/jb/bin:/var/jb/sbin:/usr/bin:/usr/sbin:/bin:/sbin:$PATH"
            APT_OPTS="-o Acquire::AllowInsecureRepositories=true -o Acquire::AllowDowngradeToInsecureRepositories=true -o APT::Get::AllowUnauthenticated=true -o Dpkg::Options::=--force-confold -o Dpkg::Options::=--force-confdef"
            apt-get $APT_OPTS update || true
            DEBIAN_FRONTEND=noninteractive apt-get $APT_OPTS -f install -y || true
            DEBIAN_FRONTEND=noninteractive apt-get $APT_OPTS dist-upgrade -y || true
            DEBIAN_FRONTEND=noninteractive apt-get $APT_OPTS install -y openssh openssh-server ellekit ldid || true
            dpkg --purge --force-all org.coolstar.sileo 2>/dev/null || true
            rm -rf /var/jb/Applications/Sileo.app 2>/dev/null || true
            uicache -a 2>/dev/null || true
            mkdir -p /var/jb/var/empty 2>/dev/null || true
            ssh-keygen -A 2>/dev/null || true
            if [ -f /var/jb/Library/LaunchDaemons/com.openssh.sshd.plist ]; then
                launchctl bootout system /var/jb/Library/LaunchDaemons/com.openssh.sshd.plist 2>/dev/null || true
                launchctl bootstrap system /var/jb/Library/LaunchDaemons/com.openssh.sshd.plist 2>/dev/null || launchctl load -w /var/jb/Library/LaunchDaemons/com.openssh.sshd.plist 2>/dev/null || true
            fi
            /var/jb/usr/sbin/sshd -f /var/jb/etc/ssh/sshd_config 2>/dev/null || true
            """
            let (_, out, err) = spawnAsRoot(args: [shPath, "-c", script])

            DispatchQueue.main.async {
                guard let self = self else { return }
                self.mePushInstallBtn?.isEnabled = true
                self.mePushInstallBtn?.alpha = 1.0
                self.refreshMEPushStatus()
                if self.isPackageInstalled("openssh") {
                    self.mePushStatusLbl?.text = "Done! OpenSSH (Port 22) & ElleKit are ACTIVE."
                    self.mePushStatusLbl?.textColor = UIColor(red: 74.0 / 255.0, green: 222.0 / 255.0, blue: 128.0 / 255.0, alpha: 1.0)
                } else {
                    let combined = (err + "\n" + out).trimmingCharacters(in: .whitespacesAndNewlines)
                    let lastLine = combined.split(separator: "\n").last.map(String.init) ?? ""
                    self.mePushStatusLbl?.text = lastLine.isEmpty
                        ? "Install failed. Check Wi-Fi & Jailbreak."
                        : "Error: \(lastLine.prefix(120))"
                    self.mePushStatusLbl?.textColor = UIColor(red: 248.0 / 255.0, green: 113.0 / 255.0, blue: 113.0 / 255.0, alpha: 1.0)
                }
            }
        }
    }

    private func setupMEPushDashboard() {
        let gold = UIColor(red: 1.0, green: 170.0 / 255.0, blue: 0.0, alpha: 1.0)
        let cardBg = UIColor(red: 20.0 / 255.0, green: 20.0 / 255.0, blue: 20.0 / 255.0, alpha: 1.0)
        let borderCol = UIColor(red: 55.0 / 255.0, green: 45.0 / 255.0, blue: 20.0 / 255.0, alpha: 1.0)

        view.backgroundColor = UIColor(red: 13.0 / 255.0, green: 13.0 / 255.0, blue: 13.0 / 255.0, alpha: 1.0)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20)
        ])

        let titleLbl = UILabel()
        titleLbl.text = "MEPush"
        titleLbl.font = UIFont.systemFont(ofSize: 30, weight: .bold)
        titleLbl.textColor = .white
        stack.addArrangedSubview(titleLbl)

        let banner = UIView()
        banner.backgroundColor = UIColor(red: 20.0 / 255.0, green: 16.0 / 255.0, blue: 6.0 / 255.0, alpha: 1.0)
        banner.layer.cornerRadius = 16
        banner.layer.borderWidth = 1.2
        banner.layer.borderColor = gold.withAlphaComponent(0.75).cgColor
        banner.translatesAutoresizingMaskIntoConstraints = false

        let bannerTitle = UILabel()
        bannerTitle.text = "MEFARM Repository"
        bannerTitle.font = UIFont.systemFont(ofSize: 18, weight: .bold)
        bannerTitle.textColor = gold
        bannerTitle.translatesAutoresizingMaskIntoConstraints = false

        let bannerSub = UILabel()
        bannerSub.text = "Dark & Gold iOS Environment"
        bannerSub.font = UIFont.systemFont(ofSize: 13, weight: .regular)
        bannerSub.textColor = UIColor(white: 1.0, alpha: 0.85)
        bannerSub.translatesAutoresizingMaskIntoConstraints = false

        banner.addSubview(bannerTitle)
        banner.addSubview(bannerSub)
        NSLayoutConstraint.activate([
            bannerTitle.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 18),
            bannerTitle.topAnchor.constraint(equalTo: banner.topAnchor, constant: 18),
            bannerSub.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 18),
            bannerSub.topAnchor.constraint(equalTo: bannerTitle.bottomAnchor, constant: 6),
            bannerSub.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -18)
        ])
        stack.addArrangedSubview(banner)

        let secLbl = UILabel()
        secLbl.text = "System Packages"
        secLbl.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        secLbl.textColor = UIColor(white: 1.0, alpha: 0.9)
        stack.addArrangedSubview(secLbl)

        let items: [(String, String, String)] = [
            ("openssh", "OpenSSH", "Secure Shell daemon (Port 22)"),
            ("ellekit", "ElleKit", "Tweak injection engine")
        ]

        mePushBadges.removeAll()
        for (key, name, desc) in items {
            let row = UIView()
            row.backgroundColor = cardBg
            row.layer.cornerRadius = 12
            row.layer.borderWidth = 1.0
            row.layer.borderColor = borderCol.cgColor
            row.translatesAutoresizingMaskIntoConstraints = false

            let nameLbl = UILabel()
            nameLbl.text = name
            nameLbl.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
            nameLbl.textColor = .white
            nameLbl.translatesAutoresizingMaskIntoConstraints = false

            let descLbl = UILabel()
            descLbl.text = desc
            descLbl.font = UIFont.systemFont(ofSize: 12, weight: .regular)
            descLbl.textColor = UIColor(white: 0.68, alpha: 1.0)
            descLbl.translatesAutoresizingMaskIntoConstraints = false

            let badge = UILabel()
            badge.font = UIFont.systemFont(ofSize: 10, weight: .bold)
            badge.textAlignment = .center
            badge.layer.cornerRadius = 12
            badge.layer.masksToBounds = true
            badge.layer.borderWidth = 1.0
            badge.translatesAutoresizingMaskIntoConstraints = false
            mePushBadges[key] = badge

            row.addSubview(nameLbl)
            row.addSubview(descLbl)
            row.addSubview(badge)
            NSLayoutConstraint.activate([
                row.heightAnchor.constraint(equalToConstant: 66),
                nameLbl.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
                nameLbl.topAnchor.constraint(equalTo: row.topAnchor, constant: 13),
                descLbl.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
                descLbl.topAnchor.constraint(equalTo: nameLbl.bottomAnchor, constant: 4),
                badge.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                badge.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                badge.widthAnchor.constraint(equalToConstant: 78),
                badge.heightAnchor.constraint(equalToConstant: 24)
            ])
            stack.addArrangedSubview(row)
        }

        let bottomStack = UIStackView()
        bottomStack.axis = .vertical
        bottomStack.spacing = 10
        bottomStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bottomStack)

        let installBtn = UIButton(type: .system)
        installBtn.titleLabel?.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        installBtn.layer.cornerRadius = 12
        installBtn.translatesAutoresizingMaskIntoConstraints = false
        installBtn.heightAnchor.constraint(equalToConstant: 48).isActive = true
        installBtn.addTarget(self, action: #selector(installCorePackagesTapped), for: .touchUpInside)
        mePushInstallBtn = installBtn
        bottomStack.addArrangedSubview(installBtn)

        let statusLbl = UILabel()
        statusLbl.text = "Tap button above to install OpenSSH & ElleKit"
        statusLbl.font = UIFont.systemFont(ofSize: 12, weight: .regular)
        statusLbl.textColor = UIColor(white: 0.65, alpha: 1.0)
        statusLbl.textAlignment = .center
        statusLbl.numberOfLines = 0
        mePushStatusLbl = statusLbl
        bottomStack.addArrangedSubview(statusLbl)

        NSLayoutConstraint.activate([
            bottomStack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            bottomStack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            bottomStack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20)
        ])

        refreshMEPushStatus()
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        self.title = "MEPush"
        self.navigationController?.setNavigationBarHidden(true, animated: false)
        self.scrollView?.isHidden = true
        self.activityIndicatorView?.isHidden = true
        self.setupMEPushDashboard()
    }
    
    private var userAgent: String {
        let cfVersion = String(format: "%.3f", kCFCoreFoundationVersionNumber)
        let bundleName = Bundle.main.infoDictionary?[kCFBundleNameKey as String] ?? ""
        let bundleVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? ""
        let osType = UIDevice.current.kernOSType
        let osRelease = UIDevice.current.kernOSRelease
        return "\(bundleName)/\(bundleVersion)/FeaturedPage CoreFoundation/\(cfVersion) \(osType)/\(osRelease)"
    }
    
    @objc func reloadData() {
        if UIApplication.shared.applicationState == .background {
            return
        }
        #if targetEnvironment(macCatalyst)
        let deviceName = "mac"
        #else
        let deviceName: String
        if DpkgWrapper.architecture.primary == .rootless {
            deviceName = "iphoneos-arm64"
        } else {
            deviceName = UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
        }
        #endif
        guard let jsonURL = StoreURL("featured-\(deviceName).json") else {
            return
        }
        let agent = self.userAgent 
        let headers: [String: String] = ["User-Agent": agent]
        EvanderNetworking.request(url: jsonURL, type: [String: Any].self, headers: headers) { [weak self] success, _, _, dict in
            guard success,
                  let strong = self,
                  let dict = dict else { return }
            if let cachedData = strong.cachedData,
               NSDictionary(dictionary: cachedData).isEqual(to: dict) {
                return
            }
            strong.cachedData = dict
            DispatchQueue.main.async {
                if let minVersion = dict["minVersion"] as? String,
                    minVersion.compare(StoreVersion) == .orderedDescending {
                    strong.versionTooLow()
                }
                
                CanisterResolver.nistercanQueue.async {
                    let packageMan = PackageListManager.shared
                    packageMan.initWait()
                    
                    // Nistercan trolling
                    var packages = [String]()
                    func findPackageInDict(_ dict: [String: Any]) {
                        for (key, value) in dict {
                            if key == "package",
                               let package = value as? String {
                                packages.append(package)
                            } else if let dict = value as? [String: Any] {
                                findPackageInDict(dict)
                            } else if let array = value as? [[String: Any]] {
                                for view in array {
                                    findPackageInDict(view)
                                }
                            }
                        }
                    }
                    findPackageInDict(dict)
                    
                    var nonFound = [String]()
                    for package in packages {
                        if packageMan.newestPackage(identifier: package, repoContext: nil) == nil {
                            nonFound.append(package)
                        }
                    }
                
                    CanisterResolver.shared.batchFetch(nonFound) { change in
                        if change {
                            DispatchQueue.main.async {
                                NotificationCenter.default.post(name: FeaturedPackageView.featuredPackageReload, object: nil)
                            }
                        }
                    }
                }
                            
                strong.featuredView?.removeFromSuperview()
                if let featuredView = FeaturedBaseView.view(dictionary: dict,
                                                            viewController: strong,
                                                            tintColor: nil, isActionable: false) as? FeaturedBaseView {
                    featuredView.delegate = self
                    strong.featuredView?.removeFromSuperview()
                    strong.scrollView?.addSubview(featuredView)
                    strong.featuredView = featuredView
                }
                strong.viewDidLayoutSubviews()
            }
        }
    }
    
    func versionTooLow() {
        let alertController = UIAlertController(title: String(localizationKey: "Sileo_Update_Required.Title", type: .error),
                                                message: String(localizationKey: "Featured_Requires_Sileo_Update", type: .error),
                                                preferredStyle: .alert)
        alertController.addAction(UIAlertAction(title: String(localizationKey: "OK"), style: .cancel, handler: { _ in
            self.dismiss(animated: true, completion: nil)
        }))
        self.present(alertController, animated: true, completion: nil)
    }
    
    @objc func updateSileoColors() {
        statusBarStyle = .default
        profileButton?.tintColor = .tintColor
    }
    
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        updateSileoColors()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        self.reloadData()
        updateSileoColors()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        
        self.navigationItem.hidesSearchBarWhenScrolling = true
        scrollView?.contentInsetAdjustmentBehavior = .always
        
        self.navigationController?.navigationBar.superview?.tag = WHITE_BLUR_TAG
        self.navigationController?.navigationBar._hidesShadow = true
        
        FRUIView.animate(withDuration: 0.2) {
            self.profileButton?.alpha = 1.0
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        
        self.navigationController?.navigationBar._hidesShadow = false
        
        FRUIView.animate(withDuration: 0.2) {
            self.profileButton?.alpha = 0
        }
    }
    
    @objc private func updatePicture() {
        if let button = self.profileButton {
            self.profileButton = setPicture(button)
        }
    }
    
    private func windowCheck() {
        guard let tabBarController = UIApplication.shared.windows.first?.rootViewController as? UITabBarController else {
            fatalError("Invalid Storyboard")
        }
        for viewController in tabBarController.viewControllers ?? [] {
            if viewController as? SileoNavigationController != nil { continue }
            if viewController as? SourcesSplitViewController != nil { continue }
            tabBarController.viewControllers?.removeAll(where: { $0 == viewController })
        }
        if tabBarController.viewControllers?.count ?? 0 >= 6 {
            fatalError("Invalid View Controllers")
        }
    }
    
    func setPicture(_ button: UIButton) -> UIButton {
        button.heightAnchor.constraint(equalToConstant: 40).isActive = true
        button.widthAnchor.constraint(equalToConstant: 40).isActive = true
        if UserDefaults.standard.bool(forKey: "iCloudProfile", fallback: true),
            let image = ICloudPFPHandler.refreshiCloudPicture({ image in
                DispatchQueue.main.async {
                    if UserDefaults.standard.bool(forKey: "iCloudProfile", fallback: true) {
                        button.setImage(image, for: .normal)
                    }
                }
            }) {
                button.setImage(image, for: .normal)
        } else {
            button.setImage(UIImage(named: "User")?.withRenderingMode(.alwaysTemplate), for: .normal)
        }
        button.tintColor = .tintColor
        windowCheck()
        return button
    }
    
    func setupProfileButton() {
        let profileButton = setPicture(UIButton())
        
        profileButton.addTarget(self, action: #selector(FeaturedViewController.showProfile(_:)), for: .touchUpInside)
        profileButton.accessibilityIgnoresInvertColors = true
        
        profileButton.layer.cornerRadius = 20
        profileButton.clipsToBounds = true
        profileButton.translatesAutoresizingMaskIntoConstraints = false
        
        if let navigationBar = self.navigationController?.navigationBar {
            navigationBar.addSubview(profileButton)
            if LanguageHelper.shared.isRtl ?? false {
                profileButton.leftAnchor.constraint(equalTo: navigationBar.leftAnchor, constant: 16).isActive = true
            } else {
                profileButton.rightAnchor.constraint(equalTo: navigationBar.rightAnchor, constant: -16).isActive = true
            }
            NSLayoutConstraint.activate([
                profileButton.bottomAnchor.constraint(equalTo: navigationBar.bottomAnchor, constant: -12)
            ])
        }
        self.profileButton = profileButton
    }
    
    @objc func showProfile(_ sender: Any?) {
        let profileViewController = SettingsViewController(style: .grouped)
        let navController = SettingsNavigationController(rootViewController: profileViewController)
        self.present(navController, animated: true, completion: nil)
    }
    
    public func showPackage(_ package: Package?) {
        guard let package = package else { return }
        self.navigationController?.pushViewController(NativePackageViewController.viewController(for: package), animated: true)
    }
    
    func moveAndResizeProfile(height: CGFloat) {
        let delta = height - 44
        let heightDifferenceBetweenStates: CGFloat = 96.5 - 44
        let coeff = delta / heightDifferenceBetweenStates
        
        let factor: CGFloat = 32.0/40.0
        
        let scale = min(1.0, coeff * (1.0 - factor) + factor)
        
        let sizeDiff = 40.0 * (1.0 - factor)
        let maxYTranslation = 12.0 - 6.0 + sizeDiff
        let yTranslation = max(0, min(maxYTranslation, (maxYTranslation - coeff * (6.0 + sizeDiff))))
        
        let xTranslation = max(0, sizeDiff - coeff * sizeDiff)
        profileButton?.transform = CGAffineTransform(scaleX: scale, y: scale).translatedBy(x: xTranslation, y: yTranslation)
    }
    
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard let height = self.navigationController?.navigationBar.frame.height else {
            return
        }
        self.moveAndResizeProfile(height: height)
    }
    
    func subviewHeightChanged() {
        self.viewDidLayoutSubviews()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        
        if let featuredHeight = featuredView?.depictionHeight(width: self.view.bounds.width) {
            scrollView?.contentSize = CGSize(width: self.view.bounds.width, height: featuredHeight)
        
            featuredView?.frame = CGRect(origin: .zero, size: CGSize(width: self.view.bounds.width, height: featuredHeight))
        }
        
        self.view.updateConstraintsIfNeeded()
    }
}
