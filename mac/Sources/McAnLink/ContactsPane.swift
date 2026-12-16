import AppKit
import SwiftUI

// MARK: - Contacts (design canvas: "Mac app refresh", Contacts)

/// Feather-coloured gradients for initials avatars.
private let avatarGradients: [[Color]] = [
    [Color(hex: 0x0E7C86), Color(hex: 0x0B3D63)],
    [Color(hex: 0x138A6B), Color(hex: 0x0E7C86)],
    [Color(hex: 0xD9A441), Color(hex: 0xB5530F)],
    [Color(hex: 0xF07F2E), Color(hex: 0xB5530F)],
    [Color(hex: 0x0B3D63), Color(hex: 0x082A47)],
]

struct ContactAvatar: View {
    let contact: PhoneContact
    let photo: NSImage?
    var size: CGFloat = 40
    var body: some View {
        Group {
            if let photo {
                Image(nsImage: photo).resizable().scaledToFill()
            } else {
                let g = avatarGradients[Int(contact.id % Int64(avatarGradients.count))]
                ZStack {
                    LinearGradient(colors: g, startPoint: .topLeading, endPoint: .bottomTrailing)
                    Text(contact.initials).font(.system(size: size * 0.38, weight: .semibold, design: .serif)).foregroundStyle(Peacock.onHero)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Peacock.gold.opacity(0.55), lineWidth: size > 60 ? 2 : 1))
    }
}

struct ContactsPane: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var nav: Navigation
    @State private var query = ""
    @State private var selected: Int64?

    var body: some View {
        Group {
            if model.contactsPermission == false || (model.contactsPermission == nil && !model.contactsLoading) {
                if model.contactsPermission == nil {
                    ProgressView().onAppear { model.requestContacts() }
                } else {
                    allowState
                }
            } else {
                HStack(alignment: .top, spacing: 20) {
                    list.frame(width: 330)
                    detail.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
                .padding(.horizontal, 32).padding(.vertical, 28)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { if model.contacts.isEmpty { model.requestContacts() } }
    }

    private var shown: [PhoneContact] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return model.contacts }
        let digits = q.filter(\.isNumber)
        return model.contacts.filter { c in
            c.name.lowercased().contains(q) || (!digits.isEmpty && c.numbers.contains { $0.number.filter(\.isNumber).contains(digits) })
                || c.emails.contains { $0.lowercased().contains(q) }
        }
    }

    private var grouped: [(String, [PhoneContact])] {
        let favourites = shown.filter(\.starred)
        var groups = Dictionary(grouping: shown) { c -> String in
            let f = c.name.prefix(1).uppercased()
            return f.rangeOfCharacter(from: .letters) != nil ? f : "#"
        }.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
        if !favourites.isEmpty && query.isEmpty { groups.insert(("★ Favourites", favourites), at: 0) }
        return groups
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Contacts").font(PFont.display(32))
                Spacer()
                Text("\(model.contacts.count)").font(PFont.caption.weight(.semibold)).foregroundStyle(Peacock.goldLight)
                    .padding(.horizontal, 9).frame(height: 24).background(Peacock.chip, in: Capsule())
            }
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Peacock.muted)
                TextField("Search names, numbers, email", text: $query).textFieldStyle(.plain)
            }
            .padding(.horizontal, 12).frame(height: 40)
            .background(Peacock.input, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Peacock.gold.opacity(0.35)))
            if model.contactsLoading && model.contacts.isEmpty {
                ProgressView().frame(maxWidth: .infinity).padding(.top, 30)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2, pinnedViews: [.sectionHeaders]) {
                    ForEach(grouped, id: \.0) { letter, contacts in
                        SwiftUI.Section {
                            // A favourite also appears under its letter: key rows by section too.
                            ForEach(contacts, id: \.self) { c in row(c).id("\(letter)-\(c.id)") }
                        } header: {
                            Text(letter).font(PFont.eyebrow).kerning(1.2).foregroundStyle(Peacock.goldLight)
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Peacock.surface)
                        }
                    }
                }
                .padding(6)
            }
            .background(Peacock.surface, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Peacock.gold.opacity(0.35)))
        }
    }

    private func row(_ c: PhoneContact) -> some View {
        let isSelected = selected == c.id
        return Button { selected = c.id } label: {
            HStack(spacing: 12) {
                ContactAvatar(contact: c, photo: model.contactPhotos[c.id])
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.name).font(PFont.body.weight(.semibold)).lineLimit(1)
                    if let n = c.numbers.first { Text(n.number).font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(1) }
                }
                Spacer()
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .contentShape(Rectangle())
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 11).fill(Peacock.selection)
                        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Peacock.gold.opacity(0.6)))
                }
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var detail: some View {
        if let c = model.contacts.first(where: { $0.id == selected }) ?? (selected == nil ? nil : nil) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 22) {
                        ContactAvatar(contact: c, photo: model.contactPhotos[c.id], size: 96)
                        VStack(alignment: .leading, spacing: 10) {
                            if c.starred { Eyebrow(text: "Favourite", color: Color(hex: 0xE9C77E)) }
                            Text(c.name).font(PFont.display(32)).lineLimit(2)
                            HStack(spacing: 10) {
                                if let n = c.numbers.first {
                                    if model.has("CALLS") {
                                        Button { model.dial(n.number) } label: { Label("Call", systemImage: "phone.fill") }
                                            .buttonStyle(PeacockPrimaryButtonStyle())
                                    }
                                    if model.has("SMS") {
                                        Button { message(n.number) } label: { Label("Message", systemImage: "message.fill") }
                                            .buttonStyle(HeroGlassButtonStyle())
                                    }
                                }
                            }
                        }
                        Spacer()
                    }
                    .foregroundStyle(Peacock.onHero)
                    .padding(26)
                    .background(Peacock.heroDeep, in: RoundedRectangle(cornerRadius: 20))
                    .overlay(alignment: .topTrailing) { Peacock.FeatherEye().frame(height: 140).opacity(0.2).padding(18) }
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Peacock.gold.opacity(0.6)))

                    DashCard(eyebrow: "Details") {
                        VStack(spacing: 0) {
                            ForEach(Array(c.numbers.enumerated()), id: \.offset) { i, n in
                                if i > 0 { divider }
                                detailRow(symbol: "phone", label: n.label.isEmpty ? "Phone" : n.label, value: n.number) {
                                    if model.has("CALLS") { small("Call", "phone") { model.dial(n.number) } }
                                    if model.has("SMS") { small("Message", "message") { message(n.number) } }
                                    small("Copy", "doc.on.doc") { copy(n.number) }
                                }
                            }
                            ForEach(Array(c.emails.enumerated()), id: \.offset) { i, e in
                                if i > 0 || !c.numbers.isEmpty { divider }
                                detailRow(symbol: "envelope", label: "Email", value: e) {
                                    small("Email", "envelope") { if let u = URL(string: "mailto:\(e)") { NSWorkspace.shared.open(u) } }
                                    small("Copy", "doc.on.doc") { copy(e) }
                                }
                            }
                            if c.numbers.isEmpty && c.emails.isEmpty {
                                Text("No numbers or email for this contact.").font(PFont.caption).foregroundStyle(Peacock.muted)
                            }
                        }
                    }
                }
            }
        } else {
            VStack(spacing: 14) {
                Peacock.FeatherEye().frame(height: 64).shadow(color: Peacock.gold.opacity(0.4), radius: 14)
                Text("Choose a contact").font(PFont.display(22))
                Text("Call or message anyone from your phone's contacts, right here.").font(PFont.body).foregroundStyle(Peacock.muted)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var divider: some View { Rectangle().fill(Peacock.gold.opacity(0.2)).frame(height: 1) }

    private func detailRow<Actions: View>(symbol: String, label: String, value: String, @ViewBuilder actions: () -> Actions) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(Peacock.onHero)
                .frame(width: 38, height: 38).background(Peacock.hero, in: RoundedRectangle(cornerRadius: 11))
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(PFont.caption).foregroundStyle(Peacock.muted)
                Text(value).font(PFont.body.weight(.semibold)).textSelection(.enabled)
            }
            Spacer()
            actions()
        }
        .padding(.vertical, 10)
    }

    private func small(_ title: String, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: symbol).labelStyle(.iconOnly).frame(width: 18, height: 16) }
            .buttonStyle(PeacockSecondaryButtonStyle()).help(title)
    }

    private func message(_ number: String) {
        nav.composeTo = number
        nav.selection = .messages
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string)
        model.flash("Copied")
    }

    private var allowState: some View {
        VStack(spacing: 16) {
            Peacock.FeatherEye().frame(height: 84).shadow(color: Peacock.gold.opacity(0.5), radius: 18)
            Text("Allow Contacts on the phone").font(PFont.display(26))
            Text("McAnLink shows your phone's contacts here so you can call and message them from this Mac. They stay on your devices; nothing is uploaded.")
                .font(PFont.body).foregroundStyle(Peacock.muted).multilineTextAlignment(.center).frame(maxWidth: 440)
            HStack(spacing: 12) {
                Button("Allow on the phone") { model.allowPermission("CONTACTS") }.buttonStyle(PeacockPrimaryButtonStyle())
                Button("Not now") { model.skipPermission("CONTACTS"); nav.selection = .home }.buttonStyle(PeacockSecondaryButtonStyle())
            }
            Text("You can change this any time in Settings › Permissions on the phone.").font(PFont.caption).foregroundStyle(Peacock.muted)
        }
        .padding(36)
        .frame(maxWidth: 560)
        .background(Peacock.surface, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Peacock.gold.opacity(0.4)))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Translucent capsule for secondary actions on the hero gradient.
struct HeroGlassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(PFont.body.weight(.semibold))
            .foregroundStyle(Peacock.onHero)
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(Color.white.opacity(configuration.isPressed ? 0.22 : 0.12), in: Capsule())
            .overlay(Capsule().strokeBorder(Peacock.onHero.opacity(0.3)))
    }
}
