import AVFoundation
import PomodoroCore
import SwiftUI

@MainActor
protocol LoopingSound: AnyObject {
    var isPlaying: Bool { get }
    func fadeIn(to volume: Float)
    func fadeOut()
    func stop()
}

extension AVAudioPlayer: LoopingSound {
    static let fade: TimeInterval = 0.4

    static func softNoise() -> AVAudioPlayer? {
        guard let player = try? AVAudioPlayer(data: SoftNoise.wave()) else { return nil }
        player.numberOfLoops = -1
        player.volume = 0
        return player
    }

    func fadeIn(to volume: Float) {
        play()
        setVolume(volume, fadeDuration: Self.fade)
    }

    func fadeOut() {
        setVolume(0, fadeDuration: Self.fade)
    }
}

@MainActor
public final class FocusSound {
    private let controller: TimerController
    private let isOn: () -> Bool
    private let level: () -> FocusSoundLevel
    private let makeSound: () -> LoopingSound?
    private var sound: LoopingSound?
    private var playingLevel: FocusSoundLevel?
    private var isFadingOut = false

    public convenience init(
        controller: TimerController,
        isOn: @escaping () -> Bool,
        level: @escaping () -> FocusSoundLevel
    ) {
        self.init(controller: controller, isOn: isOn, level: level, makeSound: { AVAudioPlayer.softNoise() })
    }

    init(
        controller: TimerController,
        isOn: @escaping () -> Bool,
        level: @escaping () -> FocusSoundLevel,
        makeSound: @escaping () -> LoopingSound?
    ) {
        self.controller = controller
        self.isOn = isOn
        self.level = level
        self.makeSound = makeSound
    }

    public func update() {
        let timer = controller.timer
        if isOn(), timer.phase == .focus, timer.isRunning {
            if sound == nil { sound = makeSound() }
            let chosen = level()
            guard let sound, !sound.isPlaying || isFadingOut || chosen != playingLevel else { return }
            isFadingOut = false
            playingLevel = chosen
            sound.fadeIn(to: chosen.volume)
        } else if let sound, sound.isPlaying {
            if isFadingOut { sound.stop() } else { sound.fadeOut() }
            isFadingOut.toggle()
        }
    }
}

struct FocusSoundButton: View {
    @Environment(\.strings) private var strings
    let preferences: AppPreferences

    var body: some View {
        Toggle(isOn: Binding(
            get: { preferences.playsFocusSound },
            set: { preferences.setPlaysFocusSound($0) }
        )) {
            Label(
                strings("Soft noise during focus"),
                systemImage: preferences.playsFocusSound ? "speaker.wave.2.fill" : "speaker.slash"
            )
            .labelStyle(.iconOnly)
            .frame(width: 20)
        }
        .toggleStyle(.button)
        .buttonStyle(.borderless)
        .help(strings("Plays a soft noise while focus runs. Right-click to set the volume."))
        .contextMenu {
            Picker(strings("Volume"), selection: Binding(
                get: { preferences.focusSoundLevel },
                set: { level in
                    preferences.setFocusSoundLevel(level)
                    preferences.setPlaysFocusSound(true)
                }
            )) {
                ForEach(FocusSoundLevel.allCases, id: \.self) { Text(name(of: $0)).tag($0) }
            }
            .pickerStyle(.inline)
        }
    }

    private func name(of level: FocusSoundLevel) -> String {
        switch level {
        case .quiet: return strings("Quiet")
        case .medium: return strings("Medium")
        case .loud: return strings("Loud")
        }
    }
}
