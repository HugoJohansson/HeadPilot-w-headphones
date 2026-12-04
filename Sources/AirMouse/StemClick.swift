import MediaPlayer

/// EXPERIMENTAL: turn the AirPods stem press (play/pause) into a click.
///
/// macOS routes play/pause to the current "Now Playing" app. We claim that
/// role while mouse mode is on. If another app is actively playing audio,
/// macOS may keep sending the command there instead.
final class StemClick {
    var onPress: (() -> Void)?

    private var registrations: [(MPRemoteCommand, Any)] = []

    func enable() {
        guard registrations.isEmpty else { return }
        let c = MPRemoteCommandCenter.shared()
        for cmd in [c.togglePlayPauseCommand, c.playCommand, c.pauseCommand] {
            cmd.isEnabled = true
            let token = cmd.addTarget { [weak self] _ in
                self?.onPress?()
                return .success
            }
            registrations.append((cmd, token))
        }
        let info = MPNowPlayingInfoCenter.default()
        info.nowPlayingInfo = [MPMediaItemPropertyTitle: "AirMouse"]
        info.playbackState = .playing
    }

    func disable() {
        for (cmd, token) in registrations { cmd.removeTarget(token) }
        registrations.removeAll()
        let info = MPNowPlayingInfoCenter.default()
        info.nowPlayingInfo = nil
        info.playbackState = .stopped
    }
}
