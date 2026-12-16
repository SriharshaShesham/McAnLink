import AppKit
import SwiftUI

/// Clipboard: which way copies travel, how each direction is working, and the
/// last 20 copies between the devices (memory only, cleared at quit).
struct ClipboardPane: View {
    @EnvironmentObject private var model: AppModel

    private var mode: ClipboardMode { model.settings.clipboardMode }

    var body: some View {
        VStack(spacing: 0) {
            PaneHeader(title: "Clipboard") {
                if model.phone != nil && mode.toPhone {
                    Button { model.pasteMacClipboardToPhone() } label: { Label("Send Mac clipboard to phone", systemImage: "arrow.up.right") }
                        .buttonStyle(PeacockPrimaryButtonStyle())
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    directionCard
                    HStack(alignment: .top, spacing: 16) {
                        macToPhoneCard
                        phoneToMacCard
                    }
                    recentCard
                }
                .padding(.horizontal, 20).padding(.bottom, 20)
            }
        }
    }

    // MARK: Direction

    private var directionCard: some View {
        DashCard(eyebrow: "Share the clipboard", title: mode.label, subtitle: mode.detail) {
            HStack(spacing: 10) {
                ForEach(ClipboardMode.allCases) { m in
                    let on = m == mode
                    Button { model.setClipboardMode(m) } label: {
                        VStack(spacing: 6) {
                            Image(systemName: m.symbol).font(.system(size: 20, weight: .semibold))
                            Text(m.label).font(PFont.callout.weight(.semibold))
                        }
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .foregroundStyle(on ? Peacock.onOrange : Peacock.ivory)
                        .background(RoundedRectangle(cornerRadius: 12).fill(on ? AnyShapeStyle(Peacock.action) : AnyShapeStyle(Peacock.teal.opacity(0.18))))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(on ? Peacock.goldLight : Peacock.gold.opacity(0.35), lineWidth: on ? 1.5 : 1))
                        .shadow(color: on ? Peacock.orange.opacity(0.3) : .clear, radius: 8, y: 3)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    // MARK: Each direction

    private var macToPhoneCard: some View {
        DashCard(eyebrow: "Mac → phone", title: mode.toPhone ? "On, automatic" : "Off") {
            Text(mode.toPhone
                 ? "Text you copy on this Mac is on the phone's clipboard a moment later, ready to paste."
                 : "Copies on this Mac stay here. Choose Both ways or Mac → phone to send them.")
                .font(PFont.callout).foregroundStyle(Peacock.muted).fixedSize(horizontal: false, vertical: true)
            statusChip(on: mode.toPhone && model.phone != nil)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var phoneToMacCard: some View {
        let auto = model.has("CLIPBOARD_AUTO")
        return DashCard(eyebrow: "Phone → Mac", title: !mode.toMac ? "Off" : auto ? "On, automatic" : "On, one tap per copy") {
            if !mode.toMac {
                Text("Copies on the phone stay there. Choose Both ways or Phone → Mac to bring them here.")
                    .font(PFont.callout).foregroundStyle(Peacock.muted).fixedSize(horizontal: false, vertical: true)
            } else if auto {
                Text("Everything you copy on the phone, keyboard copies included, is on this Mac's clipboard too.")
                    .font(PFont.callout).foregroundStyle(Peacock.muted).fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Android doesn't let apps read the clipboard in the background. Until the setup below, send a copy from the phone with the McAnLink Copy tile in Quick Settings, a notification's Copy button, or Share › McAnLink.")
                    .font(PFont.callout).foregroundStyle(Peacock.muted).fixedSize(horizontal: false, vertical: true)
                if model.phone != nil {
                    Button { model.setUpAutoClipboard() } label: { Label("Set up clipboard and codes", systemImage: "arrow.left.arrow.right") }
                        .buttonStyle(PeacockPrimaryButtonStyle())
                        .help("A one-time setup over USB or wireless debugging so every copy comes over by itself")
                }
            }
            statusChip(on: mode.toMac && model.phone != nil)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func statusChip(on: Bool) -> some View {
        Chip(text: model.phone == nil ? "Phone not connected" : on ? "Sharing" : "Not sharing",
             symbol: model.phone == nil ? "iphone.slash" : on ? "checkmark.circle.fill" : "pause.circle",
             tint: model.phone == nil ? Peacock.muted : on ? Peacock.okText : Peacock.muted)
    }

    // MARK: Recent clips

    private var recentCard: some View {
        DashCard(eyebrow: "Recent clips", title: "Copied between your devices",
                 subtitle: "The last 20, newest first. Kept only while McAnLink is open, never saved.") {
            if model.recentClips.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "doc.on.clipboard").font(.system(size: 22)).foregroundStyle(Peacock.goldLight)
                    Text("Nothing yet. Copy something on either device.").font(PFont.callout).foregroundStyle(Peacock.muted)
                }
                .padding(.vertical, 6)
            } else {
                VStack(spacing: 0) {
                    ForEach(model.recentClips) { clip in
                        clipRow(clip)
                        if clip != model.recentClips.last { Divider().overlay(Peacock.gold.opacity(0.18)) }
                    }
                }
                HStack {
                    Spacer()
                    Button("Clear") { model.recentClips = [] }.buttonStyle(PeacockSecondaryButtonStyle())
                }
            }
        }
    }

    private func clipRow(_ clip: Clip) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle().fill(clip.fromPhone ? Peacock.teal.opacity(0.35) : Peacock.orange.opacity(0.25))
                Image(systemName: clip.fromPhone ? "iphone" : "laptopcomputer").font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(clip.fromPhone ? Peacock.tealText : Peacock.orangeText)
            }
            .frame(width: 30, height: 30)
            .help(clip.fromPhone ? "Copied on the phone" : "Copied on this Mac")
            VStack(alignment: .leading, spacing: 3) {
                Text(clip.text.trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(PFont.callout).lineLimit(2).textSelection(.enabled)
                Text((clip.fromPhone ? "Phone → Mac · " : "Mac → phone · ") + clip.date.formatted(.relative(presentation: .named)))
                    .font(PFont.caption).foregroundStyle(Peacock.muted)
            }
            Spacer(minLength: 8)
            Button { model.copyToMac(clip) } label: { Image(systemName: "doc.on.doc") }
                .buttonStyle(PeacockSecondaryButtonStyle()).help("Copy on this Mac")
            Button { model.sendToPhone(clip) } label: { Image(systemName: "iphone.and.arrow.forward") }
                .buttonStyle(PeacockSecondaryButtonStyle())
                .disabled(model.phone == nil)
                .help(model.phone == nil ? "Connect the phone to send it" : "Put it on the phone's clipboard")
        }
        .padding(.vertical, 8)
    }
}
