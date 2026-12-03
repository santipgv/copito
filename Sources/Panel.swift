import SwiftUI
import AppKit

// MARK: - Panel de ajustes reutilizable
//
// El panel no sabe nada de la nieve: pinta lo que le describe un `PanelContent`
// (tema de la estación, interruptor principal, selectores, mosaicos, acciones y menús).
// Para otra estación (hojas en otoño, flores en primavera…) basta con otro
// `SeasonTheme` y otro constructor de contenido; la vista no cambia.

struct SeasonTheme {
    let name: String
    let symbol: String          // SF Symbol de la estación
    let colors: [Color]         // degradado de la cabecera
    let accent: Color           // mosaicos activos y botones

    static var christmas: SeasonTheme {
        SeasonTheme(name: L("Navidad", "Christmas"), symbol: "snowflake",
                    colors: [Color(red: 0.04, green: 0.20, blue: 0.30), Color(red: 0.50, green: 0.09, blue: 0.13)],
                    accent: Color(red: 0.82, green: 0.20, blue: 0.22))
    }
}

struct PanelChoice: Identifiable {
    var id: String { title }
    let title: String
    let options: [(tag: Int, title: String)]
    let selected: Int
    let set: (Int) -> Void
}

struct PanelTile: Identifiable {
    var id: String { title }
    let symbol: String
    let title: String
    let on: Bool
    let toggle: () -> Void
}

struct PanelAction: Identifiable {
    var id: String { title }
    let symbol: String
    let title: String
    var enabled = true
    var closesPanel = false
    let run: () -> Void
}

struct PanelMenuItem: Identifiable {
    var id: String { title }
    let title: String
    var checked = false
    var enabled = true
    var closesPanel = false
    let run: () -> Void
}

struct PanelMenu: Identifiable {
    var id: String { title }
    let symbol: String
    let title: String
    let items: [PanelMenuItem]
}

struct PanelContent {
    var theme: SeasonTheme
    var status: String
    var mainOn: Bool
    var mainToggle: () -> Void
    var choices: [PanelChoice] = []
    var tiles: [PanelTile] = []
    var actions: [PanelAction] = []
    var menus: [PanelMenu] = []
    var quit: () -> Void = { NSApp.terminate(nil) }
}

final class PanelModel: ObservableObject {
    @Published var content: PanelContent
    private let build: () -> PanelContent
    var close: () -> Void = {}

    init(build: @escaping () -> PanelContent) {
        self.build = build
        content = build()
    }

    func reload() { content = build() }

    /// Ejecuta una acción y vuelve a leer el estado (o cierra el panel antes, para avisos y ventanas).
    func perform(_ run: @escaping () -> Void, closing: Bool = false) {
        if closing {
            close()
            DispatchQueue.main.async { run() }
        } else {
            run()
            reload()
        }
    }
}

struct SettingsPanel: View {
    @ObservedObject var model: PanelModel
    private var c: PanelContent { model.content }

    var body: some View {
        VStack(spacing: 0) {
            header
            VStack(alignment: .leading, spacing: 14) {
                if !c.choices.isEmpty { choices }
                if !c.tiles.isEmpty { tiles }
                if !c.actions.isEmpty { actions }
            }
            .padding(14)
            Divider()
            footer
        }
        .frame(width: 356)
    }

    private var header: some View {
        ZStack {
            LinearGradient(colors: c.theme.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            HStack(spacing: 12) {
                // El icono de Copito, con la insignia de la estación.
                ZStack(alignment: .bottomTrailing) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 46, height: 46)
                        .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                    Image(systemName: c.theme.symbol)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white)
                        .padding(3)
                        .background(Circle().fill(c.theme.accent))
                        .offset(x: 2, y: 2)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("Copito").font(.system(size: 17, weight: .bold)).foregroundColor(.white)
                        Text("v\(AppVersion.short)")
                            .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                            .foregroundColor(.white.opacity(0.65))
                            .help(L("Versión \(AppVersion.full)", "Version \(AppVersion.full)"))
                    }
                    Text("\(c.theme.name) · \(c.status)")
                        .font(.system(size: 11.5)).foregroundColor(.white.opacity(0.85))
                        .lineLimit(1)
                }
                Spacer()
                Toggle("", isOn: Binding(get: { c.mainOn }, set: { _ in model.perform(c.mainToggle) }))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .tint(c.theme.accent)
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 76)
    }

    private var choices: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(c.choices) { ch in
                HStack {
                    Text(ch.title).font(.system(size: 12)).foregroundColor(.secondary)
                        .frame(width: 84, alignment: .leading)
                    Picker("", selection: Binding(get: { ch.selected }, set: { v in model.perform { ch.set(v) } })) {
                        ForEach(ch.options, id: \.tag) { o in Text(o.title).tag(o.tag) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
            }
        }
    }

    private var tiles: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(c.tiles) { t in
                Button { model.perform(t.toggle) } label: {
                    VStack(spacing: 5) {
                        Image(systemName: t.symbol).font(.system(size: 17, weight: .medium))
                        Text(t.title).font(.system(size: 10, weight: .medium))
                            .lineLimit(2).multilineTextAlignment(.center)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .foregroundColor(t.on ? .white : .primary)
                    .background(RoundedRectangle(cornerRadius: 10)
                        .fill(t.on ? c.theme.accent : Color.primary.opacity(0.06)))
                }
                .buttonStyle(.plain)
                .help(t.title)
            }
        }
    }

    private var actions: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(c.actions) { a in
                Button { model.perform(a.run, closing: a.closesPanel) } label: {
                    Label(a.title, systemImage: a.symbol)
                        .font(.system(size: 11.5))
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10).padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8).stroke(Color.primary.opacity(0.12)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!a.enabled)
                .opacity(a.enabled ? 1 : 0.4)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 0) {
            ForEach(c.menus) { m in
                Menu {
                    ForEach(m.items) { it in
                        Button { model.perform(it.run, closing: it.closesPanel) } label: {
                            if it.checked { Label(it.title, systemImage: "checkmark") } else { Text(it.title) }
                        }
                        .disabled(!it.enabled)
                    }
                } label: {
                    // Con más de cuatro menús (secretos), solo iconos para que quepan.
                    if c.menus.count > 4 {
                        Image(systemName: m.symbol).font(.system(size: 13))
                    } else {
                        Label(m.title, systemImage: m.symbol).font(.system(size: 11.5))
                    }
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .frame(maxWidth: .infinity)
            }
            Button { c.quit() } label: {
                Image(systemName: "power").font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.borderless)
            .frame(width: 28)
            .help(L("Salir de Copito", "Quit Copito"))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
    }
}
