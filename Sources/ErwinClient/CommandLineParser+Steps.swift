import ErwinCore

/// The arguments of a command that steps with `prev` and `next`: one target and, before or after
/// it, the options the command takes (`--follow`, `--within <scope>`).
extension CommandLineParser {
  /// What a stepping command takes besides its target.
  struct StepOptions {
    let targets: String
    var takesFollow = false
    let scopes: [StepScope]
    let defaultScope: StepScope

    var usage: String {
      "\(targets)\(takesFollow ? " [--follow]" : "") [--within \(choices(scopes))]"
    }
  }

  struct StepArguments {
    let target: String
    let follow: Bool
    let scope: StepScope
    /// Whether `--within` was given, which only `prev` and `next` take.
    let namesScope: Bool
  }

  static func parseStep(_ arguments: [String], for command: String, options: StepOptions) throws
    -> StepArguments
  {
    var targets: [String] = []
    var follow = false
    var scope: StepScope?
    var remaining = arguments[...]
    while let word = remaining.popFirst() {
      // An option given twice counts as a second target, which is refused below.
      switch word {
      case "--follow" where options.takesFollow && !follow: follow = true
      case "--within" where scope == nil:
        scope = try parseScope(remaining.popFirst(), for: command, options: options)
      default: targets.append(word)
      }
    }
    guard targets.count == 1, let target = targets.first, !target.hasPrefix("--") else {
      let others = options.takesFollow ? "--follow and --within" : "--within"
      throw CommandLineError.usage(
        "\(command) takes one target (\(options.targets)) and optionally \(others)")
    }
    return StepArguments(
      target: target, follow: follow, scope: scope ?? options.defaultScope, namesScope: scope != nil
    )
  }

  /// Refuses `--within` with a target that doesn't step.
  static func checkStepping(_ arguments: StepArguments, steps: Bool, for command: String) throws {
    guard arguments.namesScope, !steps else { return }
    throw CommandLineError.usage(
      "\(command) takes --within only with prev and next, not '\(arguments.target)'")
  }

  private static func parseScope(_ word: String?, for command: String, options: StepOptions)
    throws -> StepScope
  {
    let names = choices(options.scopes)
    guard let word else { throw CommandLineError.usage("\(command) --within takes \(names)") }
    guard let scope = options.scopes.first(where: { $0.rawValue == word }) else {
      throw CommandLineError.usage("unknown \(command) --within '\(word)' (use \(names))")
    }
    return scope
  }
}
