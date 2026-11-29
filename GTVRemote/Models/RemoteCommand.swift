import Foundation
import AndroidTVRemoteControl

/// A button on the remote mapped to an Android `KeyEvent` key code.
enum RemoteCommand: String, Identifiable {
    case dpadUp
    case dpadDown
    case dpadLeft
    case dpadRight
    case select
    case back
    case home
    case menu
    case power
    case volumeUp
    case volumeDown
    case mute
    case playPause
    case stop
    case previous
    case next
    case rewind
    case fastForward

    var id: String { rawValue }

    var key: Key {
        switch self {
        case .dpadUp:        return .KEYCODE_DPAD_UP
        case .dpadDown:      return .KEYCODE_DPAD_DOWN
        case .dpadLeft:      return .KEYCODE_DPAD_LEFT
        case .dpadRight:     return .KEYCODE_DPAD_RIGHT
        case .select:        return .KEYCODE_DPAD_CENTER
        case .back:          return .KEYCODE_BACK
        case .home:          return .KEYCODE_HOME
        case .menu:          return .KEYCODE_MENU
        case .power:         return .KEYCODE_POWER
        case .volumeUp:      return .KEYCODE_VOLUME_UP
        case .volumeDown:    return .KEYCODE_VOLUME_DOWN
        case .mute:          return .KEYCODE_VOLUME_MUTE
        case .playPause:     return .KEYCODE_MEDIA_PLAY_PAUSE
        case .stop:          return .KEYCODE_MEDIA_STOP
        case .previous:      return .KEYCODE_MEDIA_PREVIOUS
        case .next:          return .KEYCODE_MEDIA_NEXT
        case .rewind:        return .KEYCODE_MEDIA_REWIND
        case .fastForward:   return .KEYCODE_MEDIA_FAST_FORWARD
        }
    }

    var symbol: String {
        switch self {
        case .dpadUp:        return "chevron.up"
        case .dpadDown:      return "chevron.down"
        case .dpadLeft:      return "chevron.left"
        case .dpadRight:     return "chevron.right"
        case .select:        return "circle.circle.fill"
        case .back:          return "arrow.uturn.left"
        case .home:          return "house.fill"
        case .menu:          return "ellipsis.circle"
        case .power:         return "power"
        case .volumeUp:      return "speaker.wave.2.fill"
        case .volumeDown:    return "speaker.wave.1.fill"
        case .mute:          return "speaker.slash.fill"
        case .playPause:     return "playpause.fill"
        case .stop:          return "stop.fill"
        case .previous:      return "backward.fill"
        case .next:          return "forward.fill"
        case .rewind:        return "gobackward.10"
        case .fastForward:   return "goforward.10"
        }
    }

    /// D-pad directions and volume are useful to hold down; the TV repeats them
    /// between `START_LONG` and `END_LONG`.
    var supportsLongPress: Bool {
        switch self {
        case .dpadUp, .dpadDown, .dpadLeft, .dpadRight,
             .volumeUp, .volumeDown, .rewind, .fastForward:
            return true
        default:
            return false
        }
    }
}
