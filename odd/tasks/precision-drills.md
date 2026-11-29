# Precisión — entrenador de mecanografía para iPhone

App iOS nativa (SwiftUI) de drills de precisión de tecleo, en español rioplatense.
Core puro testeable + teclado QWERTY propio dibujado en pantalla.

## Specs

S1 — Pedido original:
> "Vamos a crear un juego para ios en mi iphone, quiero crear un juego de mecanografia para mejorar la escritura en mi iphone"

S2 — Mecánica elegida: Precisión pura (drills).
> "Entrenador por filas y teclas: ejercicios cortos, sin reloj, obsesionado con no fallar nunca."
> Preview: "**Drill: fila media**"
> "asdf  jklñ  asdf  jklñ"
> "Se repite hasta 3 pasadas perfectas."
> "Sin tiempo, solo exactitud."

S3 — Contenido elegido: Español.
> "Palabras y frases en español rioplatense, incluyendo ñ y acentos, que son justo las teclas que más se fallan."

S4 — Derivada de S2 (sin reloj): la sesión no tiene cuenta regresiva, límite de tiempo ni
condición de fallo por lentitud. El tiempo transcurrido se registra en silencio y solo se
muestra como estadística histórica, nunca como presión durante el drill.

S5 — Derivada de S2 (no fallar nunca): una tecla incorrecta cuenta como error y **el cursor no
avanza**; hay que teclear el carácter correcto para continuar. La pasada es perfecta cuando
termina con cero errores.

S6 — Derivada de S2 (3 pasadas perfectas): un drill se domina al acumular 3 pasadas
perfectas. Una pasada con errores no suma ni reinicia el contador.

S7 — Derivada de S1 (en mi iphone): la app se compila y se instala en el iPhone 16 Pro Max
físico del usuario (iOS 27.2.1), no sólo en simulador.

S8 — Derivada de S3: el teclado replica el layout español de iOS (ñ en su propia tecla, vocales
acentuadas por pulsación larga con arrastre), y el currículum cubre ñ y acentos como drills
propios.

## Tasks

| ID | Spec | Ruta | Commit |
| --- | --- | --- | --- |
| T1 | S2,S4,S5,S6 | Core: motor de tecleo + estado de sesión (tests RED→GREEN) | — |
| T2 | S3,S8 | Core: currículum español (filas, ñ, acentos, mayúsculas, números, signos, frases) + tests | — |
| T3 | S2,S6 | Core: progreso persistente + perfil de teclas flojas + tests | — |
| T4 | S8 | UI: teclado QWERTY español (shift, 123/símbolos, long-press con arrastre, háptica) | — |
| T5 | S2,S5 | UI: pantalla de drill (objetivo por carácter, feedback, contador de pasadas) | — |
| T6 | S2,S6 | UI: inicio con drills y desbloqueo + estadísticas de teclas flojas | — |
| T7 | S1,S7 | Proyecto Xcode, firma, build e instalación en el iPhone | — |
| T8 | S1 | Icono, tema y pulido final; verificación funcional en dispositivo | — |

## Log

L1 — "Vamos a crear un juego para ios en mi iphone, quiero crear un juego de mecanografia para mejorar la escritura en mi iphone"

L2 — Entorno verificado: Xcode 27.2, SDK iOS 27.2, iPhone 16 Pro Max (iPhone17,2) con
iOS 27.2.1 y developer mode on. Sin runtimes de simulador instalados. Identidad de firma
"Apple Development: navahilario499@gmail.com" con Personal Team 26FK2RH8F9 (perfil gratis:
la app caduca a los 7 días y se reinstala con un build).

L3 — Decisiones de producto del usuario: mecánica "Precisión pura (drills)"; contenido
"Español (ñ, acentos)".

L4 — Decisiones técnicas del agente (no consultadas, son de implementación):
teclado propio dibujado porque iOS no permite leer ni reemplazar el teclado del sistema y una
extensión de teclado no puede tener campo de texto; core como paquete SwiftPM sin UI para
poder testear headless sin simulador; error no avanza el cursor (S5).
