/// How the player enters text in a drill: the iPhone's own keyboard (S9, the default) or the
/// QWERTY drawn by the app, kept as an option.
enum InputMode: String, CaseIterable, Sendable {
    case system
    case game

    var title: String {
        switch self {
        case .system: return "Teclado del sistema"
        case .game: return "Teclado del juego"
        }
    }

    var explanation: String {
        switch self {
        case .system:
            return "El teclado del iPhone, sin autocorrección ni sugerencias. La app no ilumina la tecla siguiente ni hace vibrar cada tecla."
        case .game:
            return "El teclado QWERTY dibujado por la app, con la tecla siguiente iluminada y vibración al pulsar."
        }
    }
}
