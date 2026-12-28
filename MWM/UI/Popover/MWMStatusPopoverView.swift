//
//  MWMStatusPopoverView.swift
//  MWM
//

import SwiftUI

private let accent = Color(red: 0.55, green: 0.53, blue: 1.0)

enum ShortcutCategory: String, CaseIterable, Identifiable {
    case windows = "Windows"
    case displays = "Displays"
    case apps = "Apps & Focus"
    case tools = "Tools"
    case other = "Other"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .windows: return "rectangle.split.2x1"
        case .displays: return "display.2"
        case .apps: return "app.badge"
        case .tools: return "wand.and.stars"
        case .other: return "command"
        }
    }
}

/// Finds an app's icon from the name a focus action uses.
private enum AppIcons {
    private static var cache: [String: NSImage] = [:]

    static func icon(named name: String) -> NSImage? {
        if let cached = cache[name] { return cached }
        let running = NSWorkspace.shared.runningApplications.first {
            $0.localizedName?.caseInsensitiveCompare(name) == .orderedSame
        }
        // Looks in the Applications folders for an app that isn't open.
        guard let path = running?.bundleURL?.path ?? NSWorkspace.shared.fullPath(forApplication: name) else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: path)
        cache[name] = icon
        return icon
    }
}

struct ShortcutItem: Identifiable {
    let id = UUID()
    let info: MWMShortcutInfo
    let title: String
    let detail: String?
    let category: ShortcutCategory
    let iconName: String
    /// Where the window lands, as fractions of the screen, when it can be worked out.
    let preview: CGRect?
    /// The app's own icon, for a shortcut that focuses an app.
    let appIcon: NSImage?
    let modifierSymbols: [String]
    let keyName: String
    let keyDisplay: String
    /// The name the file gives this set of modifiers ("Hyper"), if any.
    let groupName: String?
    let color: Color
    let conflict: Bool

    var modifierText: String { modifierSymbols.joined() }
    static func displayName(group: String) -> String {
        if group.lowercased() == "shyper" { return "S-Hyper" }
        let spaced = group.replacingOccurrences(of: "_", with: " ")
        return spaced.prefix(1).uppercased() + spaced.dropFirst()
    }

    func matches(_ query: String) -> Bool {
        let words = query.split(separator: " ")
        let text = [title, detail ?? "", keyDisplay, modifierText, groupName ?? "", category.rawValue].joined(separator: " ")
        return words.allSatisfy { text.localizedCaseInsensitiveContains($0) }
    }

    init(info: MWMShortcutInfo) {
        self.info = info
        modifierSymbols = info.modifierNames.map { MWMShortcut.symbol(forModifierName: $0) }
        keyName = info.keyName
        keyDisplay = MWMShortcut.display(forKeyName: info.keyName)
        groupName = info.groupName.map { ShortcutItem.displayName(group: $0) }
        conflict = info.conflict
        color = Color(nsColor: info.conflict ? MWMTheme.warning() : ConfigurationKeyViews.color(for: info.kind))

        let action = MWMAction.parse(info.binding.action)
        var rect = CGRect.zero
        // The same calculation the Settings window previews with.
        var applies = ObjCBool(false)
        preview = MWMAction.getWindowRect(&rect, forActionText: info.binding.action, applies: &applies, error: nil) && applies.boolValue
            ? rect : nil

        appIcon = action.kind == .focusApp ? AppIcons.icon(named: action.a) : nil

        if action.kind == .throw {
            // The file counts screens from 0.
            if let number = Int(action.a) {
                title = "To screen \(number + 1)"
            } else {
                title = "To screen: \(action.a)"
            }
            detail = nil
            category = .displays
            iconName = "rectangle.portrait.and.arrow.right"
            return
        }
        title = info.title
        detail = info.detail
        switch info.kind {
        case .moveToSlot:
            category = .windows
            iconName = "rectangle.split.2x2"
        case .resizeNudge:
            category = .windows
            iconName = "arrow.up.left.and.arrow.down.right"
        case .focusApp:
            category = .apps
            iconName = "app.badge"
        case .focusWindow:
            category = .apps
            iconName = "macwindow"
        case .feature:
            category = .tools
            iconName = "wand.and.stars"
        default:
            category = .other
            iconName = "command"
        }
    }
}

private enum ViewMode: String {
    case list, keyboard
}

/// A rounded panel with a small triangle on top, pointing at its menu bar icon.
private struct PanelShape: Shape {
    static let arrowHeight: CGFloat = 10
    let arrowX: CGFloat

    func path(in rect: CGRect) -> Path {
        let radius: CGFloat = 18
        let half: CGFloat = 12
        let top = rect.minY + Self.arrowHeight
        // Kept clear of the rounded corners.
        let tip = min(max(arrowX, rect.minX + radius + half), rect.maxX - radius - half)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + radius, y: top))
        path.addLine(to: CGPoint(x: tip - half, y: top))
        path.addLine(to: CGPoint(x: tip - 2, y: rect.minY + 1.5))
        path.addQuadCurve(to: CGPoint(x: tip + 2, y: rect.minY + 1.5), control: CGPoint(x: tip, y: rect.minY))
        path.addLine(to: CGPoint(x: tip + half, y: top))
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: top), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY), radius: radius)
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.maxY), radius: radius)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: top), radius: radius)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: top), tangent2End: CGPoint(x: rect.maxX, y: top), radius: radius)
        path.closeSubpath()
        return path
    }
}

struct MWMStatusPopoverView: View {
    /// Where the icon the panel belongs to is, from the panel's left edge.
    let arrowX: CGFloat
    let shortcuts: [ShortcutItem]
    let onOpenSettings: () -> Void
    let onOpenMenu: () -> Void
    let onManageScreens: () -> Void
    let onReload: () -> Void
    let onNewShortcut: () -> Void
    let onEdit: (MWMShortcutInfo, Bool) -> Void
    let onDelete: ([MWMShortcutInfo]) -> Void

    @State private var query = ""
    @FocusState private var searching: Bool

    /// nil shows every category.
    @State private var category: ShortcutCategory?
    // Opens on the list; the launch argument is for trying the other view.
    @State private var mode = UserDefaults.standard.string(forKey: "mwmPopoverMode") ?? ViewMode.list.rawValue

    private var visible: [ShortcutItem] {
        shortcuts.filter { (category == nil || $0.category == category) && (query.isEmpty || $0.matches(query)) }
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            VStack(alignment: .leading, spacing: 0) {
                header
                searchField
                if shortcuts.isEmpty {
                    Text("No shortcuts configured")
                        .foregroundColor(.white.opacity(0.6))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if visible.isEmpty {
                    Text("Nothing matches")
                        .foregroundColor(.white.opacity(0.6))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if mode == ViewMode.keyboard.rawValue {
                    KeyboardOverview(items: visible)
                } else {
                    list
                }
            }
        }
        .padding(.top, PanelShape.arrowHeight)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.14, green: 0.19, blue: 0.48),
                    Color(red: 0.08, green: 0.10, blue: 0.28),
                    Color(red: 0.05, green: 0.06, blue: 0.16)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(PanelShape(arrowX: arrowX))
        .overlay(PanelShape(arrowX: arrowX).stroke(Color.white.opacity(0.18), lineWidth: 1))
    }

    // MARK: Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 32, height: 32)
                Text("MWM").font(.system(size: 15, weight: .semibold))
            }
            .foregroundColor(.white)
            .padding(.bottom, 14)
            .padding(.leading, 4)

            sidebarRow(nil, title: "All", icon: "square.grid.2x2", count: shortcuts.count)
            ForEach(ShortcutCategory.allCases) { entry in
                let count = shortcuts.filter { $0.category == entry }.count
                if count > 0 {
                    sidebarRow(entry, title: entry.rawValue, icon: entry.iconName, count: count)
                }
            }

            Spacer()

            footerButton("Manage screens…", icon: "display.2", action: onManageScreens)
            footerButton("Settings…", icon: "gearshape.fill", action: onOpenSettings)
            footerButton("Reload", icon: "arrow.clockwise", action: onReload)
            footerButton("More", icon: "ellipsis.circle", action: onOpenMenu)
        }
        .padding(12)
        .frame(width: 188)
        .background(Color.black.opacity(0.22))
    }

    private func sidebarRow(_ value: ShortcutCategory?, title: String, icon: String, count: Int) -> some View {
        let selected = category == value
        return Button(action: { category = value }) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(selected ? .white : accent)
                    .frame(width: 18)
                Text(title).font(.system(size: 12, weight: .medium)).lineLimit(1)
                Spacer()
                Text("\(count)")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.5))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(selected ? accent.opacity(0.35) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func footerButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon).frame(width: 18)
                Text(title)
                Spacer()
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(.white.opacity(0.7))
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Content

    private var header: some View {
        ZStack {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(category?.rawValue ?? "All shortcuts")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                Text("\(visible.count)")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.5))
                Spacer()
            }
            HStack(spacing: 2) {
                modeTab("List", .list)
                modeTab("Keyboard", .keyboard)
            }
            .padding(3)
            .background(Capsule().fill(Color.white.opacity(0.09)))
            HStack {
                Spacer()
                Button(action: onNewShortcut) {
                    Label("New Key Binding", systemImage: "plus")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(accent.opacity(0.85)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 12)
    }

    private func modeTab(_ title: String, _ value: ViewMode) -> some View {
        let selected = mode == value.rawValue
        return Button(action: { mode = value.rawValue }) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(selected ? 1 : 0.65))
                .frame(width: 84)
                .padding(.vertical, 5)
                .background(Capsule().fill(selected ? accent.opacity(0.7) : .clear))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var searchField: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass").foregroundColor(.white.opacity(0.5))
            TextField("Filter by action, key or group", text: $query)
                .textFieldStyle(.plain)
                .foregroundColor(.white)
                .focused($searching)
            if !query.isEmpty {
                Button(action: { query = "" }) {
                    Image(systemName: "xmark.circle.fill").foregroundColor(.white.opacity(0.5))
                }
                .buttonStyle(.plain)
            }
        }
        .font(.system(size: 12))
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.white.opacity(0.08)))
        .padding(.horizontal, 18)
        .padding(.bottom, 12)
        .onAppear { DispatchQueue.main.async { searching = true } }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(ShortcutCategory.allCases) { entry in
                    let items = visible.filter { $0.category == entry }
                    if !items.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            if category == nil {
                                Text(entry.rawValue.uppercased())
                                    .font(.system(size: 10, weight: .semibold))
                                    .tracking(0.8)
                                    .foregroundColor(.white.opacity(0.45))
                            }
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 10) {
                                ForEach(ShortcutRowModel.merging(items)) { ShortcutRow(row: $0, onEdit: onEdit, onDelete: onDelete) }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 18)
        }
    }
}

private struct ShortcutGlyph: View {
    let item: ShortcutItem
    var width: CGFloat = 28

    private var height: CGFloat { (width * 0.64).rounded() }

    var body: some View {
        if let icon = item.appIcon {
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: width, height: min(width, height * 1.25))
        } else if let rect = item.preview {
            let inset = max(1.5, width * 0.05)
            let inner = CGSize(width: width - inset * 2, height: height - inset * 2)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: width * 0.12, style: .continuous)
                    .fill(Color.black.opacity(0.28))
                RoundedRectangle(cornerRadius: width * 0.12, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
                RoundedRectangle(cornerRadius: width * 0.07, style: .continuous)
                    .fill(item.color)
                    .frame(width: max(4, rect.width * inner.width), height: max(3, rect.height * inner.height))
                    .offset(x: inset + rect.minX * inner.width, y: inset + rect.minY * inner.height)
            }
            .frame(width: width, height: height)
        } else {
            Image(systemName: item.iconName)
                .font(.system(size: width * 0.42, weight: .medium))
                .foregroundColor(item.color)
                .frame(width: width, height: height)
        }
    }
}

/// One row of the list: an action and every key that does it with the same modifiers.
private struct ShortcutRowModel: Identifiable {
    struct Entry {
        let key: String
        let info: MWMShortcutInfo
    }

    let item: ShortcutItem
    var entries: [Entry]
    var id: UUID { item.id }

    /// The keys, once each.
    var keys: [String] {
        entries.reduce(into: []) { keys, entry in
            if !keys.contains(entry.key) { keys.append(entry.key) }
        }
    }

    static func merging(_ items: [ShortcutItem]) -> [ShortcutRowModel] {
        var rows: [ShortcutRowModel] = []
        var index: [String: Int] = [:]
        for item in items {
            let same = "\(item.title)|\(item.detail ?? "")|\(item.modifierText)|\(String(describing: item.preview))"
            let entry = Entry(key: item.keyDisplay, info: item.info)
            if let found = index[same] {
                rows[found].entries.append(entry)
            } else {
                index[same] = rows.count
                rows.append(ShortcutRowModel(item: item, entries: [entry]))
            }
        }
        return rows
    }
}

private struct ShortcutRow: View {
    let row: ShortcutRowModel
    let onEdit: (MWMShortcutInfo, Bool) -> Void
    let onDelete: ([MWMShortcutInfo]) -> Void
    @State private var hovering = false

    private var item: ShortcutItem { row.item }

    var body: some View {
        HStack(spacing: 12) {
            ShortcutGlyph(item: item, width: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                if let detail = item.detail, !detail.isEmpty {
                    Text(detail)
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.5))
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            keyPills
        }
        .padding(.leading, 12)
        .padding(.trailing, 10)
        .frame(height: 68)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(hovering ? 0.12 : 0.055)))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .contextMenu { menuItems }
        .help([item.title, item.detail].compactMap { $0 }.joined(separator: " "))
    }

    /// One pill for the combination, captioned with the group's name, and one for the alternative keys.
    private var keyPills: some View {
        HStack(spacing: 4) {
            if !item.modifierSymbols.isEmpty {
                KeyPill(filled: true) {
                    VStack(spacing: 0) {
                        Text(item.modifierText)
                        if let name = item.groupName { AliasName(name: name) }
                    }
                }
            }
            KeyPill {
                HStack(spacing: 5) {
                    ForEach(Array(row.keys.enumerated()), id: \.offset) { position, key in
                        if position > 0 {
                            Text("or")
                                .font(.system(size: 10, weight: .light))
                                .foregroundColor(.white.opacity(0.5))
                        }
                        Text(key)
                    }
                }
            }
        }
        .fixedSize()
    }

    @ViewBuilder private var menuItems: some View {
        if row.entries.count == 1 {
            Button("Edit…") { onEdit(row.entries[0].info, false) }
            Button("Change keys…") { onEdit(row.entries[0].info, true) }
            Divider()
            Button("Delete…") { onDelete([row.entries[0].info]) }
        } else {
            ForEach(Array(row.entries.enumerated()), id: \.offset) { _, entry in
                Menu(entry.key) {
                    Button("Edit…") { onEdit(entry.info, false) }
                    Button("Change keys…") { onEdit(entry.info, true) }
                    Button("Delete…") { onDelete([entry.info]) }
                }
            }
            Divider()
            Button("Delete all…") { onDelete(row.entries.map(\.info)) }
        }
    }
}

/// The outlined shape around keys, the same height for every one.
private struct KeyPill<Content: View>: View {
    var filled = false
    @ViewBuilder let content: Content

    var body: some View {
        content
            .font(.system(size: 11.5, weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .frame(minWidth: 26, minHeight: 34)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(filled ? 0.12 : 0)))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
    }
}

/// The name the file gives a combination. A light caption: it isn't a key.
private struct AliasName: View {
    let name: String

    var body: some View {
        Text(name)
            .font(.system(size: 9.5, weight: .light))
            .foregroundColor(.white.opacity(0.6))
            .lineLimit(1)
            .fixedSize()
    }
}

private struct KeyCap: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundColor(.white)
            .padding(.horizontal, 5)
            .frame(minWidth: 22, minHeight: 21)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.white.opacity(0.17)))
            .fixedSize()
    }
}

// MARK: - Keyboard view

/// One key of the Settings window's Mac keyboard, so both show the same layout.
private struct Key: Identifiable {
    let id: Int
    let name: String
    let label: String
    /// x, y, width and height in key units.
    let units: CGRect

    /// The modifier this key is, if it is one.
    var modifier: String? {
        for (prefix, name) in [("ctrl", "ctrl"), ("opt", "alt"), ("shift", "shift"), ("cmd", "cmd")] where self.name.hasPrefix(prefix) {
            return name
        }
        return nil
    }

    static let all: [Key] = ConfigurationMacKeyboard.buildKeys().enumerated().map {
        Key(id: $0.offset, name: $0.element.keyName, label: $0.element.label, units: $0.element.units)
    }
}

private struct KeyboardOverview: View {
    let items: [ShortcutItem]

    @State private var chosen: String?
    @State private var hovered: ShortcutItem?

    private struct ModifierSet: Identifiable {
        let id: String      // the symbols, "⌃⌥⌘"
        let name: String?
        let count: Int
    }

    /// Modifier sets in use: the named groups first, each kind by how busy it is.
    private var modifierSets: [ModifierSet] {
        Dictionary(grouping: items, by: \.modifierText)
            .map { ModifierSet(id: $0.key, name: $0.value.first?.groupName, count: $0.value.count) }
            .sorted { ($0.name != nil ? 1 : 0, $0.count, $1.id) > ($1.name != nil ? 1 : 0, $1.count, $0.id) }
    }

    var body: some View {
        let sets = modifierSets
        let current = chosen.flatMap { id in sets.contains { $0.id == id } ? id : nil } ?? sets.first?.id ?? ""
        let active = items.filter { $0.modifierText == current }
        let byKey = Dictionary(active.map { ($0.keyName, $0) }, uniquingKeysWith: { first, _ in first })
        let onBoard = Set(Key.all.map(\.name))
        let offBoard = active.filter { !onBoard.contains($0.keyName) }

        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(sets) { set in chip(set, selected: set.id == current) }
                }
            }

            GeometryReader { geometry in
                let unit = geometry.size.width / kMacKeyboardUnitsWide
                let gap = unit * 0.12
                ZStack(alignment: .topLeading) {
                    ForEach(Key.all) { key in
                        keyView(key, item: byKey[key.name], held: current, unit: unit)
                            .frame(width: key.units.width * unit - gap, height: key.units.height * unit - gap)
                            .offset(x: key.units.minX * unit + gap / 2, y: key.units.minY * unit + gap / 2)
                    }
                }
            }
            .aspectRatio(kMacKeyboardUnitsWide / kMacKeyboardUnitsTall, contentMode: .fit)

            legend

            if !offBoard.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(offBoard) { item in
                            HStack(spacing: 5) {
                                KeyCap(text: item.keyDisplay)
                                Text(item.title).font(.system(size: 11)).foregroundColor(.white)
                            }
                            .padding(5)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.07)))
                        }
                    }
                }
            }

            HStack(spacing: 10) {
                if let item = hovered {
                    ShortcutGlyph(item: item)
                    if let name = item.groupName { AliasName(name: name) }
                    if !item.modifierSymbols.isEmpty { KeyCap(text: item.modifierText) }
                    KeyCap(text: item.keyDisplay)
                    Text(item.title).font(.system(size: 13, weight: .medium)).foregroundColor(.white)
                } else {
                    Text("Hover a lit key to see what it does")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.45))
                }
            }
            .frame(height: 24)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 14)
    }

    private func chip(_ set: ModifierSet, selected: Bool) -> some View {
        Button(action: { chosen = set.id }) {
            HStack(spacing: 5) {
                if let name = set.name {
                    AliasName(name: name)
                }
                if set.id.isEmpty {
                    Text("No modifier")
                } else {
                    KeyCap(text: set.id)
                }
            }
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(selected ? accent.opacity(0.55) : Color.white.opacity(0.08)))
        }
        .buttonStyle(.plain)
    }

    private var legend: some View {
        HStack(spacing: 14) {
            ForEach(Array([("Move to slot", MWMShortcutKind.moveToSlot), ("Windows and apps", .focusApp), ("Features", .feature)].enumerated()), id: \.offset) { _, entry in
                dot(Color(nsColor: ConfigurationKeyViews.color(for: entry.1)), entry.0)
            }
            dot(Color(nsColor: MWMTheme.warning()), "Conflict")
        }
    }

    private func dot(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title).font(.system(size: 10)).foregroundColor(.white.opacity(0.6))
        }
    }

    private func keyView(_ key: Key, item: ShortcutItem?, held: String, unit: CGFloat) -> some View {
        let isHeld = key.modifier.map { held.contains(MWMShortcut.symbol(forModifierName: $0)) } ?? false
        let fill = item.map { $0.color.opacity(0.3) } ?? (isHeld ? accent.opacity(0.55) : Color.white.opacity(0.06))
        let tall = key.units.height >= 0.9
        return VStack(spacing: 2) {
            Text(key.label)
                .font(.system(size: max(7, unit * (key.label.count > 2 ? 0.26 : 0.34)), weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(item == nil && !isHeld ? 0.35 : 1))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let item = item, tall {
                ShortcutGlyph(item: item).scaleEffect(0.65).frame(height: 10)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(fill))
        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(item?.color.opacity(0.8) ?? .clear, lineWidth: 1))
        .contentShape(Rectangle())
        .onHover { inside in
            if inside { hovered = item }
        }
    }
}
