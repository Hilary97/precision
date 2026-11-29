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
| T1 | S2,S4,S5,S6 | Core: motor de tecleo + estado de sesión (tests RED→GREEN) | `d23a151` |
| T2 | S3,S8 | Core: currículum español + tests de contenido | `2569429` |
| T3 | S2,S6 | Core: progreso persistente + perfil de teclas flojas + tests | `cbb1678` |
| T4 | S8 | UI: teclado QWERTY español (shift, 123/símbolos, long-press con arrastre, háptica) | `c41993b` |
| T5 | S2,S5 | UI: pantalla de drill (objetivo por carácter, feedback, contador de pasadas) | `d78e748` |
| T6 | S2,S6 | UI: inicio con drills y desbloqueo + estadísticas de teclas flojas | `d78e748` |
| T7 | S1,S7 | Proyecto Xcode, firma, build e instalación en el iPhone | `3ec95f6` |
| T8 | S1 | Icono, tema y pulido final; verificación funcional en dispositivo | `3ec95f6` |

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

L5 — Core completo con 39 tests verdes (`./Scripts/test.sh`). Decisiones de implementación
tomadas durante T1-T3: la sesión no toca ningún reloj (S4 se cumple por construcción, no por
convención); un error no avanza el cursor, así que no hace falta tecla de borrar (S5); las
pasadas imperfectas no reinician el contador acumulado (S6); un archivo de progreso corrupto
se lee como historial vacío en lugar de romper la app.

L6 — Build firmado con el perfil automático "iOS Team Provisioning Profile:
com.hilario.precision" y app instalada en el iPhone (com.hilario.precision). El lanzamiento
remoto fue rechazado por SBMainWorkspace con motivo "Locked": el teléfono estaba bloqueado,
así que la verificación funcional en dispositivo (T8) queda pendiente de que el humano lo
desbloquee y abra el icono. No es un defecto de la app.

L7 — Correcciones de UI detectadas en revisión antes del deploy: el teclado pasa a ser un
`safeAreaInset` inferior para no dejar una franja muerta sobre el indicador de inicio, y un
error ahora también pinta el borde de la tarjeta de objetivo, no sólo el caret.

L8 — Una revisión independiente read-only de la capa SwiftUI (riesgo item 6: la UI no tiene
tests ejecutables y el dispositivo estaba bloqueado) encontró 10 defectos, 2 de ellos
verificados con ejecución. Corregidos: el hint de `ñ` apuntaba a la tecla `n` (el plegado de
diacríticos se comió la ñ, que en el layout español tiene tecla propia); deslizar el dedo
fuera de una tecla igual la insertaba y podía rearmar la pulsación larga; las pasadas
perfectas se perdían al salir del drill; `Character("")` en una estadística provocaba un
`Fatal error` con un progress.json malformado; el popup de variantes se salía del borde
derecho en la fila superior; deslizar para cerrar el resumen dejaba la sesión terminada e
inerte; la tecla ⌫ era decorativa y muerta; ⇧ sobrevivía a la barra espaciadora;
`storageError` nunca se mostraba. La tecla ⌫ se eliminó del layout porque con S5 no hay nada
que borrar. Suite en 40 tests verdes y build de dispositivo verde.
