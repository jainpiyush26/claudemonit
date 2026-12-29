import AppKit
import ClaudemonitCore
import ServiceManagement
import SwiftUI

struct UsagePanel: View {
  enum Tab: String, CaseIterable {
    case usage = "Usage"
    case cost = "Cost & session"
  }

  @Bindable var model: UsageModel
  @State var tab = Tab.usage
  @State private var period = Period.today
  @State private var startsAtLogin = SMAppService.mainApp.status == .enabled
  @State private var loginError: String?

  @State var showsAdvanced = false
  @State private var host = ""
  @State private var folder = ""

  private let width: CGFloat = 320
  /// Room to the right of the scrolling text for the scroll bar.
  private let gutter: CGFloat = 14

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Picker("Tab", selection: $tab) {
        ForEach(Tab.allCases, id: \.self) { Text($0.rawValue) }
      }
      .pickerStyle(.segmented)
      .labelsHidden()

      ZStack {
        ScrollView {
          VStack(alignment: .leading, spacing: 12) {
            let summary = Summary(model.data.requests, period: period, now: .now)
            switch tab {
            case .usage:
              LimitList(model: model, width: width)
              Divider()
              periodPicker
              tokens(summary.total)
              if !model.remoteHost.isEmpty { breakdown("By machine", summary.machines) }
              breakdown("By app", summary.apps)
              breakdown("By model", summary.models)
              breakdown("By project", summary.projects)
            case .cost:
              periodPicker
              cost(summary.total)
              session
            }
          }
          .frame(width: width, alignment: .leading)
          .padding(.trailing, gutter)
        }
        .frame(width: width + gutter)
        // Puts the scroll bar in the panel's margin, so the text stays aligned.
        .padding(.trailing, -gutter)
        // A new identity per tab fades it in, scrolled to the top.
        .id(tab)
        .transition(.opacity)
      }
      .animation(.easeInOut(duration: 0.2), value: tab)

      Divider()
      footer.frame(width: width)
    }
    // A fixed height: the menu bar window moves away from the bar if it resizes,
    // so opening the advanced options shrinks the scrolling area instead.
    .frame(height: 640)
    .padding()
    .appFont(style)
    .windowTransparency(model.transparency)
  }

  private var style: FontStyle { model.fontStyle }

  private var periodPicker: some View {
    Picker("Period", selection: $period) {
      ForEach(Period.allCases, id: \.self) { Text($0.rawValue) }
    }
    .pickerStyle(.segmented)
    .labelsHidden()
  }

  private func tokens(_ total: Totals) -> some View {
    section("Tokens") {
      StatRow("Total", count(total.tokens.total)).font(style.font(weight: .bold))
      StatRow("Input", count(total.tokens.input))
      StatRow(
        "Output", count(total.tokens.output),
        note: total.thinking > 0 ? "includes \(count(total.thinking)) thinking" : nil)
      StatRow("Cache write", count(total.tokens.cacheWrite))
      StatRow("Cache read", count(total.tokens.cacheRead))
      Divider()
      StatRow("Requests", total.requests.formatted())
      StatRow("Sessions", total.sessions.formatted())
      StatRow("Web searches / fetches", "\(total.webSearches) / \(total.webFetches)")
    }
  }

  private func cost(_ total: Totals) -> some View {
    section("Estimated cost") {
      Text(money(total.cost)).font(style.font(.largeTitle, weight: .bold)).monospacedDigit()
      Text(
        total.unpriced == 0
          ? "At API list prices, not your subscription bill"
          : "At API list prices; \(total.unpriced) requests have no known price"
      )
      .font(style.font(.caption1)).foregroundStyle(.secondary)
    }
  }

  @ViewBuilder private func breakdown(_ title: String, _ list: [ClaudemonitCore.Group])
    -> some View
  {
    if !list.isEmpty {
      section(title) {
        ForEach(list) { group in
          VStack(alignment: .leading, spacing: 3) {
            StatRow(group.id, money(group.totals.cost))
            Text(
              "\(count(group.totals.tokens.total)) tokens · \(group.totals.requests) requests"
            )
            .font(style.font(.caption1)).foregroundStyle(.secondary)
          }
        }
      }
    }
  }

  @ViewBuilder private var session: some View {
    let terminal = model.data.session
    if let desktop = model.data.desktopSession, isLatest(desktop, over: terminal) {
      desktopSession(desktop)
    } else if let terminal {
      terminalSession(terminal)
    } else {
      Text("No session data yet. Send a message in Claude Code.")
        .font(style.font(.caption1)).foregroundStyle(.secondary)
    }
  }

  private func isLatest(_ desktop: DesktopSession, over terminal: StatusSnapshot?) -> Bool {
    guard let terminal else { return true }
    return terminal.sessionID == desktop.id || desktop.lastActive > terminal.observed
  }

  private func desktopSession(_ session: DesktopSession) -> some View {
    section("Latest session") {
      StatRow("App", "Desktop")
      if let title = session.title { StatRow("Title", title) }
      if let project = session.project { StatRow("Project", project) }
      StatRow("Model", session.model)
      if let turns = session.turns { StatRow("Turns", turns.formatted()) }
      sessionTotals(session.id, showsCost: true)
      StatRow(
        "Last active", session.lastActive.formatted(date: .abbreviated, time: .shortened))
    }
  }

  private func terminalSession(_ session: StatusSnapshot) -> some View {
    section("Latest session") {
      StatRow("App", "Terminal")
      if let machine = session.machine { StatRow("Machine", machine) }
      if let project = session.project { StatRow("Project", project) }
      if let name = session.model { StatRow("Model", name) }
      if let id = session.sessionID { sessionTotals(id, showsCost: session.costUSD == nil) }
      if let percent = session.contextPercent {
        let size = session.contextSize.map { " of \(count($0))" } ?? ""
        StatRow("Context used", "\(Int(percent.rounded()))%\(size)")
      }
      if let cost = session.costUSD { StatRow("Cost", money(cost)) }
      if let duration = session.durationMS { StatRow("Duration", time(duration)) }
      if let duration = session.apiDurationMS { StatRow("API time", time(duration)) }
      if let added = session.linesAdded, let removed = session.linesRemoved {
        StatRow("Lines added / removed", "\(added) / \(removed)")
      }
      if let version = session.version { StatRow("Claude Code", version) }
    }
  }

  /// Tokens, and optionally the estimated cost, of one session in the logs.
  @ViewBuilder private func sessionTotals(_ id: String, showsCost: Bool) -> some View {
    let total = Totals(model.data.requests.filter { $0.session == id })
    if total.requests > 0 {
      StatRow("Tokens", count(total.tokens.total))
      if showsCost { StatRow("Estimated cost", money(total.cost)) }
    }
  }

  private var footer: some View {
    VStack(alignment: .leading, spacing: 10) {
      Toggle("Show limits on screen", isOn: $model.isPinned)
      // Login items only work from the installed app, not `swift run`.
      Toggle("Start at login", isOn: Binding(get: { startsAtLogin }, set: setStartsAtLogin))
        .disabled(Bundle.main.bundleIdentifier == nil)
      if let loginError {
        Text(loginError).font(style.font(.caption1)).foregroundStyle(.red)
      }
      if let error = model.syncError {
        Text(error).font(style.font(.caption1)).foregroundStyle(.red).lineLimit(3)
          .textSelection(.enabled)
      }
      advanced
      HStack {
        if let updated = model.updated {
          Text("Updated \(updated.formatted(date: .omitted, time: .shortened))")
            .font(style.font(.caption1)).foregroundStyle(.secondary)
        }
        Spacer()
        Button("Refresh") { Task { await model.refresh() } }
        Button("Quit") { NSApplication.shared.terminate(nil) }
      }
    }
  }

  private var advanced: some View {
    VStack(alignment: .leading, spacing: 0) {
      Button {
        withAnimation(.smooth(duration: 0.3)) { showsAdvanced.toggle() }
      } label: {
        HStack(spacing: 6) {
          Image(systemName: "chevron.right")
            .rotationEffect(.degrees(showsAdvanced ? 90 : 0))
          Text("Advanced options")
          Spacer()
        }
        .contentShape(.rect)
      }
      .buttonStyle(.plain)

      if showsAdvanced {
        VStack(alignment: .leading, spacing: 14) {
          Picker("Font", selection: $model.fontStyle) {
            ForEach(FontStyle.allCases, id: \.self) { Text($0.rawValue) }
          }
          .pickerStyle(.segmented)
          HStack {
            Text("Transparency")
            Slider(value: $model.transparency, in: 0...UsageModel.maxTransparency)
              .accessibilityLabel("Transparency")
            Text(model.transparency.formatted(.percent.precision(.fractionLength(0))))
              .monospacedDigit()
              .frame(width: 44, alignment: .trailing)
          }
          remoteSettings
          Button(model.isRebuilding ? "Rebuilding…" : "Rebuild & relaunch") { model.rebuild() }
            .disabled(model.source == nil || model.isRebuilding)
            .help("Build the latest code, reinstall and reopen. Needs the installed app.")
          if let error = model.rebuildError {
            Text(error).font(style.font(.caption1)).foregroundStyle(.red).textSelection(.enabled)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 12)
        .padding(.leading, 16)
        .padding(.bottom, 6)
        .transition(.opacity)
      }
    }
  }

  private var remoteSettings: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("Also read from a machine over SSH")
      TextField("SSH host", text: $host, prompt: Text("user@host (empty for none)"))
      TextField("Claude folder", text: $folder, prompt: Text(Remote.defaultFolder))
      HStack {
        Button("Save") { model.setRemote(host: host, folder: folder) }
          .disabled(host == model.remoteHost && folder == model.remoteFolder)
        if model.isSyncing {
          ProgressView().controlSize(.small)
          Text("Reading…").font(style.font(.caption1)).foregroundStyle(.secondary)
        }
      }
    }
    .textFieldStyle(.roundedBorder)
    .labelsHidden()
    .autocorrectionDisabled()
    .onSubmit { model.setRemote(host: host, folder: folder) }
    .onAppear {
      host = model.remoteHost
      folder = model.remoteFolder
    }
  }

  private func setStartsAtLogin(_ enabled: Bool) {
    do {
      if enabled {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
      loginError = nil
    } catch {
      loginError = error.localizedDescription
    }
    startsAtLogin = SMAppService.mainApp.status == .enabled
  }

  private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(title).font(style.font(.headline, weight: .bold))
      VStack(alignment: .leading, spacing: 8) { content() }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
    }
  }

  private func count(_ number: Int) -> String {
    number.formatted(.number.notation(.compactName))
  }

  private func money(_ amount: Double) -> String {
    amount.formatted(.currency(code: "USD"))
  }

  private func time(_ milliseconds: Double) -> String {
    Duration.seconds(milliseconds / 1000).formatted(.units(allowed: [.hours, .minutes, .seconds]))
  }
}
