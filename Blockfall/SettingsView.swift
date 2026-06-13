import SwiftUI

struct SettingsView: View {
    @AppStorage(SettingsKey.haptics) private var haptics = true
    @AppStorage(SettingsKey.sound) private var sound = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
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
