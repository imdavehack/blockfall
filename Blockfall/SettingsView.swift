import SwiftUI

struct SettingsView: View {
    @AppStorage(SettingsKey.haptics) private var haptics = true
    @AppStorage(SettingsKey.sound) private var sound = true
    @AppStorage(SettingsKey.themeIndex) private var themeIndex = 0
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        ThemePickerView()
                    } label: {
                        LabeledContent {
                            Text("\(ThemeCatalog.theme(at: themeIndex).charm) \(ThemeCatalog.theme(at: themeIndex).name)")
                        } label: {
                            Label("Tile Theme", systemImage: "paintpalette.fill")
                        }
                    }
                } footer: {
                    Text("The game hops to the next theme every time you sweep the board completely clear.")
                }

                Section {
                    Toggle(isOn: $haptics) {
                        Label("Haptics", systemImage: "hand.tap.fill")
                    }
                    .onChange(of: haptics) { _, on in
                        if on { Haptics.lineClear(2) }   // let the player feel it
                    }

                    Toggle(isOn: $sound) {
                        Label("Sound Effects", systemImage: "speaker.wave.2.fill")
                    }
                    .onChange(of: sound) { _, on in
                        if on { SoundPlayer.shared.play(.clear2) }
                    }
                } footer: {
                    Text("Haptics and sound build with the number of lines you clear at once. Sound respects the silent switch and mixes with your music.")
                }
            }
            .tint(Theme.color(for: .mint))
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.fontWeight(.bold)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

/// A swatch grid of every tile theme. Picking one jumps the game straight to
/// it; board clears keep rotating onward from there.
struct ThemePickerView: View {
    @AppStorage(SettingsKey.themeIndex) private var themeIndex = 0

    private let columns = [GridItem(.adaptive(minimum: 108), spacing: 12)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(ThemeCatalog.all) { theme in
                    swatch(theme)
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle("Tile Theme")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
    }

    private func swatch(_ theme: TileTheme) -> some View {
        let selected = theme.id == themeIndex
        return Button {
            themeIndex = theme.id
            Haptics.pickUp()
        } label: {
            VStack(spacing: 8) {
                HStack(spacing: 4) {
                    theme.tile(.coral, 26)
                    theme.tile(.sky, 26)
                    theme.tile(.mint, 26)
                }
                .frame(height: 32)

                Text(theme.name)
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(theme.background)
            )
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(.white, Theme.color(for: .mint))
                        .padding(6)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(selected ? Theme.color(for: .mint) : .white.opacity(0.1),
                                  lineWidth: selected ? 3 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}
