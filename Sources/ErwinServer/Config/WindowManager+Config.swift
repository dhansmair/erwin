import CoreGraphics
import ErwinConfig
import ErwinCore
import ErwinProtocol

/// The config commands. Reading the file is the manager's: it is input, not a decision.
extension WindowManager {
  func handleConfigRequest(_ request: Request) -> Response {
    switch request {
    case .reload: reload()
    case .configGet(let name): configValue(name)
    case .configSet(let name, let value): setConfig(name, to: value)
    case .ping, .status, .list, .configEdit, .tiling, .overview, .retile, .focus, .focusTab,
      .focusSide, .move, .swap,
      .promote,
      .demote,
      .layout, .shrink, .grow,
      .ratio, .float,
      .close, .workspace, .moveToWorkspace, .display, .moveToDisplay, .moveWorkspaceToDisplay,
      .debugAt, .debugWindows, .notice:
      .error("not a config request")
    }
  }

  /// Reads the config file again and applies it, dropping what `setConfig` changed. A file that
  /// can't be used changes nothing, and no file at all means the defaults.
  package func reload() -> Response {
    guard let configSource else { return .error("erwind was started without a config file") }
    return apply(configSource.load(), from: configSource)
  }

  /// The config file may have changed: once the save is over, a file that says something new is
  /// reloaded.
  package func configFileChanged() {
    configWatching.schedule { [weak self] in self?.reloadIfChanged() }
  }

  private func reloadIfChanged() {
    guard let configSource else { return }
    let load = configSource.load()
    // A tool that deletes the file and writes it again leaves it missing for a moment; only a
    // `config reload` falls back to the defaults.
    guard load != .missing else {
      log.info("config reloading skipped - \(configSource.path) - no file")
      return
    }
    guard configWatching.hasChanged(load) else {
      log.debug("config reloading skipped - \(configSource.path) - unchanged")
      return
    }
    log.info("config reloading - \(configSource.path) - file changed")
    _ = apply(load, from: configSource)
  }

  private func apply(_ load: ConfigLoad, from configSource: ConfigSource) -> Response {
    configWatching.remember(load)
    let loaded: Config?
    switch load {
    case .loaded(let config): loaded = config
    case .missing: loaded = nil
    case .broken(let error):
      notify(
        .configBroken(
          path: configSource.path, error: "\(error)", consequence: "The current settings stay."))
      return .error("\(configSource.path): \(error) (the current settings stay)")
    }
    withdrawNotice(Notice.configKey)
    configChanges = []
    let summary =
      loaded == nil
      ? "no config file at \(configSource.path), using the defaults"
      : "reloaded \(configSource.path)"
    return apply(loaded ?? Config(), summary: summary)
  }

  /// What erwind found in its config file at the start: one it can't read is posted, since it
  /// starts with the defaults; one it can takes away a notice an earlier erwind left.
  package func configAtStart(_ load: ConfigLoad) {
    configWatching.remember(load)
    guard case .broken(let error) = load, let configSource else {
      withdrawNotice(Notice.configKey)
      return
    }
    notify(
      .configBroken(path: configSource.path, error: "\(error)", consequence: "Using the defaults."))
  }

  package func configValue(_ name: String?) -> Response {
    do throws(Refusal) {
      return .message(try ConfigController(context: context).value(name))
    } catch {
      return Response(error)
    }
  }

  /// Until erwind stops or the config is reloaded.
  package func setConfig(_ name: String, to text: String) -> Response {
    let changed: ConfigController.ChangedSetting
    do throws(Refusal) {
      changed = try ConfigController(context: context).setting(name, to: text)
    } catch {
      return Response(error)
    }
    if !configChanges.contains(changed.name) { configChanges.append(changed.name) }
    let until = "(until erwind stops or reads the config file again)"
    return apply(changed.config, summary: "\(changed.name) = \(changed.value.written) \(until)")
  }

  /// A config change re-tiles, which a drag in progress would fight, so it ends whatever runs.
  private func apply(_ new: Config, summary: String) -> Response {
    endInteraction()
    let previous = config
    config = new
    return respond {
      ConfigController(context: context).apply(replacing: previous, summary: summary, model: &model)
    }
  }
}
