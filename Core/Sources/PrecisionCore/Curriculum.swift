/// The ordered drill set for the Spanish (Rioplatense) curriculum.
///
/// Spec S3 asks for Spanish words and phrases including `ñ` and accents, because those are
/// the keys an iPhone keyboard gets wrong most often. Spec S8 asks for `ñ` and accents to be
/// drills of their own, so the curriculum teaches one key family at a time and then mixes.
public struct Curriculum: Sendable {
    public let drills: [Drill]

    public init(drills: [Drill]) {
        self.drills = drills
    }

    public func drill(id: String) -> Drill? {
        drills.first { $0.id == id }
    }

    public func index(of drillID: String) -> Int? {
        drills.firstIndex { $0.id == drillID }
    }

    public static let standard = Curriculum(drills: [
        Drill(
            id: "media",
            title: "Fila media",
            subtitle: "asdf · jklñ",
            text: """
            asdf  jklñ  asdf  jklñ
            ala  sal  las  sala  salga  halla
            falla  falsa  daga  hada  gala  jala
            """,
            focusKeys: "asdfghjklñ"
        ),
        Drill(
            id: "superior",
            title: "Fila superior",
            subtitle: "qwertyuiop",
            text: """
            qwertyuiop  qwertyuiop  qpwoeiruty
            que  por  tu  tipo  tuyo  yuyo  pero
            quiero  porque  puerto  trote  repito
            """,
            focusKeys: "qwertyuiop"
        ),
        Drill(
            id: "inferior",
            title: "Fila inferior",
            subtitle: "zxcvbnm",
            text: """
            zxcvbnm  zxcvbnm  zxmcnvb
            vez  come  nunca  banco  combo
            vencen  mezcla  bizcocho  cambia
            """,
            focusKeys: "zxcvbnm"
        ),
        Drill(
            id: "ene",
            title: "La Ñ",
            subtitle: "la tecla más olvidada",
            text: """
            ñ  ñ  ñ  ñññ
            año  niño  mañana  señal  muñeca
            mañana la niña le enseña la mano al niño
            """,
            focusKeys: "ñ"
        ),
        Drill(
            id: "acentos",
            title: "Acentos",
            subtitle: "mantené la vocal",
            text: """
            á  é  í  ó  ú  ü
            más  está  también  aquí  después
            el pingüino comió maíz en el jardín
            """,
            focusKeys: "áéíóúü"
        ),
        Drill(
            id: "mayusculas",
            title: "Mayúsculas",
            subtitle: "⇧ a tiempo",
            text: """
            Hola  Chau  Buenos  Aires
            Hilario Nava vive en Buenos Aires
            El Río de la Plata es ancho
            """,
            focusKeys: "ABCEHNPR"
        ),
        Drill(
            id: "numeros",
            title: "Números",
            subtitle: "123",
            text: """
            123  456  789  0
            2026  1927  3050  4112
            Compré 2 kilos y pagué 3500 pesos
            """,
            focusKeys: "0123456789"
        ),
        Drill(
            id: "signos",
            title: "Signos",
            subtitle: "¿ ¡ ? ! , .",
            text: """
            ,  .  ?  !  ¿  ¡
            ¿Cómo estás?  ¡Buenísimo!
            Che, ¿vamos a tomar unos mates?
            """,
            focusKeys: ",.?!¿¡"
        ),
        Drill(
            id: "frases",
            title: "Frases",
            subtitle: "todo junto",
            text: """
            Che, ¿vamos a tomar unos mates?
            Mañana arranco temprano, ¿vos?
            Dale que sí, nos vemos en la esquina.
            """,
            focusKeys: "abcdefghijklmnñopqrstuvwxyz¿?!,."
        ),
    ])
}

// MARK: - Remedial drills

extension Curriculum {
    /// Builds a practice drill from the keys the player actually gets wrong.
    ///
    /// This is the payoff of strict accuracy accounting (S5): the keyboard tells us which keys
    /// fail, and the player can drill exactly those instead of guessing.
    public static func remedial(
        for keys: [Character],
        wordBank: [String] = WordBank.spanish,
        limit: Int = 12
    ) -> Drill? {
        let targets = Set(keys.filter { $0 != " " })
        guard !targets.isEmpty else { return nil }

        let chosen = wordBank
            .filter { word in targets.contains { word.contains($0) } }
            .sorted { lhs, rhs in
                let lhsHits = lhs.filter { targets.contains($0) }.count
                let rhsHits = rhs.filter { targets.contains($0) }.count
                if lhsHits != rhsHits { return lhsHits > rhsHits }
                return lhs.count < rhs.count
            }
            .prefix(limit)

        guard !chosen.isEmpty else { return nil }

        let rows = stride(from: 0, to: chosen.count, by: 4).map { start in
            chosen[start..<min(start + 4, chosen.count)].joined(separator: "  ")
        }

        return Drill(
            id: "remedial",
            title: "Tus teclas flojas",
            subtitle: targets.sorted().map(String.init).joined(separator: " · "),
            text: rows.joined(separator: "\n"),
            focusKeys: String(targets.sorted())
        )
    }
}

/// Spanish words for generated drills, chosen to cover every finger and both hands.
public enum WordBank {
    public static let spanish: [String] = [
        "año", "niño", "niña", "mañana", "señal", "muñeca", "enseñar", "bañar",
        "más", "está", "también", "aquí", "después", "comió", "jardín", "canción",
        "pingüino", "vergüenza", "casa", "perro", "gato", "mesa", "silla", "ventana",
        "teclado", "pantalla", "mensaje", "palabra", "dedo", "pulgar", "rápido", "lento",
        "nunca", "siempre", "temprano", "tarde", "mate", "asado", "bondi", "laburo",
        "quilombo", "che", "dale", "buenísimo", "lindo", "zapato", "camisa", "viernes",
        "jueves", "sábado", "domingo", "invierno", "verano", "ciudad", "esquina", "vereda",
        "kiosco", "yogur", "whisky", "xilofón", "váter", "kilómetro", "número", "física",
        "género", "público", "rápidamente", "difícil", "fácil", "árbol", "azúcar", "lápiz",
        "auto", "moto", "tren", "colectivo", "camioneta", "alfajor", "empanada", "fideos",
        "arroz", "queso", "chicle", "churro", "mondongo", "locro", "milanesa", "pelota",
        "golazo", "arquero", "jugada", "gaucho", "pampa", "estancia", "barrilete", "alambrado",
        "tranquera", "puente", "guantes", "gorra", "nube", "sereno", "pecho", "bicicleta",
        "radio", "café", "ñoqui",
        "abuela", "amigo", "barrio", "avenida", "botella", "bolsa", "pizarra",
        "percha", "llave", "golpe", "turno", "jugar", "correr", "pintar",
        "pegar", "dibujo", "cartel", "globo", "campana", "alfombra", "vitrina",
    ]
}
