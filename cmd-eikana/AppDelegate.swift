//
//  AppDelegate.swift
//  ⌘英かな
//
//  MIT License
//  Copyright (c) 2016 iMasanari
//

import Cocoa
import Sparkle

var statusItem = NSStatusBar.system.statusItem(withLength: CGFloat(NSStatusItem.variableLength))
var loginItem = NSMenuItem()

#if arch(x86_64)
/// 公式の更新フィード（appcast）は Apple Silicon (arm64) 版しか配っていない。
/// Intel 向けにビルドしたアプリが Sparkle で arm64 版に置き換わると起動できなくなるので、更新の確認自体を止める。
final class IntelBuildUpdaterGuard: NSObject {}
// 準拠を extension に分けて、型全体が MainActor に推論されないようにする（下のグローバル定数で生成するため）
extension IntelBuildUpdaterGuard: SPUUpdaterDelegate {
  func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
    throw NSError(
      domain: "io.github.dominion525.cmd-eikana.intel", code: 1,
      userInfo: [
        NSLocalizedDescriptionKey:
          "Intel 版ではアプリ内アップデートは使えません。新しい版はソースからビルドし直してください。"
      ])
  }
}
/// SPUStandardUpdaterController は delegate を弱参照で持つので、ここで保持しておく
private let updaterDelegate: SPUUpdaterDelegate? = IntelBuildUpdaterGuard()
#else
private let updaterDelegate: SPUUpdaterDelegate? = nil
#endif

@main
class AppDelegate: NSObject, NSApplicationDelegate {

  var windowController: NSWindowController?
  var preferenceWindowController: PreferenceWindowController!
  let keyEvent = KeyEvent()
  // Sparkle。開始は起動処理の中で行う（旧設定の引き継ぎを先に済ませるため）
  let updaterController = SPUStandardUpdaterController(
    startingUpdater: false, updaterDelegate: updaterDelegate, userDriverDelegate: nil)

  func applicationDidFinishLaunching(_ aNotification: Notification) {
    // Insert code here to initialize your application

    ////////////////////////////
    // 保存データの読み込み
    ////////////////////////////

    let userDefaults = UserDefaults.standard

    // 自動起動（旧方式の無効化、初回の既定オン、旧方式からの移行）
    prepareLaunchAtStartupOnLaunch(
      defaults: userDefaults,
      currentVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)

    // 旧設定「起動時にアップデートを確認」を Sparkle の自動確認設定へ引き継ぐ（キーを消すので 1 度だけ走る）
    if let automaticallyChecks = StartupSettings.legacyAutomaticUpdateCheck(
      saved: userDefaults.object(forKey: "checkUpdateAtlaunch"))
    {
      updaterController.updater.automaticallyChecksForUpdates = automaticallyChecks
      userDefaults.removeObject(forKey: "checkUpdateAtlaunch")
    }
    updaterController.startUpdater()

    // 除外アプリ設定
    exclusionAppsList = StartupSettings.exclusionApps(
      from: userDefaults.object(forKey: "exclusionApps"))
    exclusionAppsDict = StartupSettings.exclusionAppsDict(exclusionAppsList)

    // ショートカット設定。保存が無いときは移行した設定か初期設定を保存しておく
    let mappings = StartupSettings.mappings(
      saved: userDefaults.object(forKey: "mappings"),
      oneShotModifiers: userDefaults.object(forKey: "oneShotModifiers"))
    keyMappingList = mappings.list

    switch mappings.source {
    case .saved:
      break
    case .migratedFromOneShotModifiers:
      userDefaults.removeObject(forKey: "oneShotModifiers")
      saveKeyMappings()
    case .defaults:
      saveKeyMappings()
    }

    keyMappingListToShortcutList()

    ////////////////////////////
    // UIの初期化
    ////////////////////////////

    preferenceWindowController = PreferenceWindowController.getInstance()

    let menu = NSMenu()
    statusItem.button?.title = "⌘"
    statusItem.menu = menu
    // 「メニューバーにアイコンを表示」の保存値を起動時に反映する（設定画面と同じく、未設定なら表示）
    statusItem.isVisible = (userDefaults.object(forKey: "showIcon") as? Int ?? 1) == 1

    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"

    menu.addItem(
      withTitle: "About ⌘英かな \(version)", action: #selector(AppDelegate.open(_:)), keyEquivalent: ""
    )
    menu.addItem(
      withTitle: "Preferences...", action: #selector(AppDelegate.openPreferencesSerector(_:)),
      keyEquivalent: "")
    menu.addItem(NSMenuItem.separator())
    menu.addItem(
      withTitle: "Restart", action: #selector(AppDelegate.restart(_:)), keyEquivalent: "")
    menu.addItem(withTitle: "Quit", action: #selector(AppDelegate.quit(_:)), keyEquivalent: "")

    // テストのホストとして起動されたときは、権限の確認（ダイアログ）とキーの見張りを始めない。
    // テストのビルドは毎回別のアプリとして扱われ、起動のたびにアクセシビリティのダイアログが出てしまう。テストはキー処理を直接呼ぶので見張りは要らない
    if !StartupSettings.isRunningAsTestHost(environment: ProcessInfo.processInfo.environment) {
      keyEvent.start()
    }
  }

  func applicationWillTerminate(_ aNotification: Notification) {
    // Insert code here to tear down your application
  }

  func applicationDidResignActive(_ notification: Notification) {
    activeKeyTextField?.blur()
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    preferenceWindowController.showAndActivate(self)
    return false
  }

  // 保存されたUserDefaultを全削除する。
  func resetUserDefault() {
    guard let appDomain = Bundle.main.bundleIdentifier else { return }
    UserDefaults.standard.removePersistentDomain(forName: appDomain)
  }

  @IBAction func open(_ sender: NSButton) {
    if let checkURL = URL(string: "https://eikana.dominion525.com/") {
      if NSWorkspace.shared.open(checkURL) {
        print("url successfully opened")
      }
    } else {
      print("invalid url")
    }
  }
  @IBAction func openPreferencesSerector(_ sender: NSButton) {
    preferenceWindowController.showAndActivate(self)
  }

  @IBAction func restart(_ sender: NSButton) {
    let url = URL(fileURLWithPath: Bundle.main.resourcePath!)
    let path = url.deletingLastPathComponent().deletingLastPathComponent().absoluteString
    let task = Process()
    task.launchPath = "/usr/bin/open"
    task.arguments = [path]
    task.launch()
    NSApplication.shared.terminate(self)
  }

  @IBAction func quit(_ sender: NSButton) {
    NSApplication.shared.terminate(self)
  }
}
