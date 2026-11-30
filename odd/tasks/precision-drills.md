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

S9 — Teclado nativo (pedido explícito):
> "Utiliza el teclado nativo del iphone"
El juego se maneja con el teclado del sistema iOS, no con uno dibujado por la app.

S10 — Nueva mecánica arcade (pedido explícito):
> "vamos a agregar el juefo de completar letras antes de que toquen abajo para que me sirva de practica y entretenimiento"
Palabras que caen: hay que completarlas antes de que toquen el fondo. Sirve como práctica y
como entretenimiento.

S11 — Derivada de S9: el teclado del sistema se configura sin corrección automática,
sin diccionario, sin comillas ni guiones inteligentes y sin predicción en línea, para que
cada pulsación registrada sea del jugador. No se fuerza un teclado ASCII: ñ y acentos tienen
que seguir siendo alcanzables en el layout español real (S3, S8).

S12 — Derivada de S10: una palabra que llega al fondo cuesta una vida y la partida termina
al quedarse sin vidas; el puntaje premia palabras completadas y combos seguidos.

S13 — Derivada de S9: si el jugador tiene un teclado de terceros con escritura por deslizado,
el teclado puede insertar varios caracteres a la vez; el motor acepta inserciones de más de
un carácter y las evalúa en orden, en lugar de descartarlas.

S14 — Modo test cronometrado (pedido explícito):
> "vamos a gregar ahora un tipo monkeytype también, para completar palabras con tiempo si sabes que es monkey type te paso el link https://monkeytype.com/ para que lol rebices solo agrega el de elegir tiempo para completar palabras y revisar la precion y palabras por minuto"
Un test estilo monkeytype: se elige el tiempo, se completan palabras, y al final se muestran
precisión y palabras por minuto.

S15 — Fórmulas tomadas de la referencia (monkeytype `frontend/src/ts/test/test-stats.ts`): PPM =
(caracteres correctos / 5) / minutos transcurridos; PPM bruto = ((correctos + incorrectos) / 5) /
minutos; precisión = correctos / (correctos + incorrectos), 100% cuando no se tecleó nada. El
tipado es permisivo, no estricto como en los drills: equivocarse no bloquea, se contabiliza.

S16 — Derivada de S14: el test no escribe dominio de drills; guarda el mejor PPM y la mejor
precisión por duración elegida, y un progreso guardado antes de existir esta función se sigue
leyendo sin perder nada.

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
| T9 | S10,S12,S13 | Core: motor de palabras que caen (sin reloj propio, con tests) | `db82716` |
| T10 | S9,S11 | UI: capa de entrada con teclado nativo + ajuste (nativo por defecto) + drills | `8dbbed9` |
| T11 | S10,S12 | UI: pantalla Cascada, entrada desde el inicio y fin de partida | `bf9f976` |
| T12 | S14,S15,S16 | Core: motor de test cronometrado + mejores marcas + tests | `d81719b` |
| T13 | S14,S15 | UI: pantalla de test estilo monkeytype (elegir tiempo, PPM, precisión) | `34e343d` |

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

L9 — "Utiliza el teclado nativo del iphone y vamos a agregar el juefo de completar letras antes de que toquen abajo para que me sirva de practica y entretenimiento."

L10 — Consecuencias del teclado nativo, dichas al usuario antes de implementar: la app no
puede iluminar la tecla siguiente ni manejar la háptica del teclado del sistema, y con un
teclado de terceros en modo deslizado las palabras entran de golpe (el motor las acepta, la
medición por tecla se vuelve aproximada). Decisión: el teclado nativo es el modo por defecto
y el teclado dibujado queda como opción en ajustes. Los drills conservan la regla dura: en
error, el campo de texto se corrige y el cursor no avanza (S5).

L11 — T9-T11 entregados: motor de palabras que caen con 22 tests nuevos (62 en total, verdes),
teclado del sistema como entrada por defecto de los drills y pantalla Cascada con entrada
desde el inicio. Decisiones tomadas acá: el primer spawn ocurre en el primer `advance` (si no
la pantalla queda vacía un intervalo); pausa y fin de partida congelan el motor y sueltan el
primer responder para que el teclado no pelee con el overlay; la Cascada no escribe en
`Progress` ni afecta el dominio de drills, es práctica y entretenimiento (S10). En el teclado
del sistema se bloquean copiar/pegar/seleccionar y la barra de predicción, y se mantiene
`keyboardType` en el layout real para no perder ñ ni acentos (S11). El texto del campo se
sincroniza por `.editingChanged`, que no dispara cuando la app escribe el texto: esa es la
guarda contra reentrada.

L12 — "Colaca palabras que al azar no puras con n".

L13 — "y quta con acentos".

Causa del primer reporte: `standard()` ciclaba `WordBank.spanish` por índice desde 0 y el banco
arranca con ocho palabras con ñ, así que cada partida abría con el mismo bloque de ñ. Corregido
con reparto barajado por ciclo, sin repetir palabra seguida y salteando una segunda ñ
consecutiva, más 55 palabras nuevas. Segundo reporte: el pool de Cascada ahora admite solo
letras sin acento, ñ y espacios, porque un acento exige mantener apretada la tecla y en un
juego en tiempo real eso es injugable; la ñ se conserva porque en el layout español tiene tecla
propia y el guard anti-agrupación ya evita que domine. Los drills de ñ y de acentos no se
tocan: ahí el acento es el objetivo, no un obstáculo. 73 tests verdes.

L14 — "ahora en ñrecision hay micho error al escribir con el teclado nativo corrige eso".

Causa: el teclado del sistema entrega el texto completo del campo, no la pulsación, y
`handleSystemInput` alimentaba el motor con ese texto entero. Cada pulsación después de la
primera volvía a juzgar el prefijo ya aceptado contra el carácter siguiente, así que contaba un
error por cada tecla: una línea de 30 caracteres era imposible de escribir. Corregido con
`TypingDelta.appended(accepted:incoming:)` en el core, con tests propios (acentos, inserciones
de varios caracteres, borrado, texto divergente) y el drill alimentando solo la cola nueva.
82 tests verdes.

L15 — "Muy bien vamos a gregar ahora un tipo monkeytype también, para completar palabras con tiempo si sabes que es monkey type te paso el link https://monkeytype.com/ para que lol rebices solo agrega el de elegir tiempo para completar palabras y revisar la precion y palabras por minuto"

Referencia revisada: el frontend de monkeytype (frontend/src/ts/test/test-stats.ts) calcula
wpm y raw desde caracteres correctos sobre 5 por minuto, y la precisión como
correctos/(correctos+incorrectos). Decisiones: duraciones 15/30/60 s; tipado permisivo; el
espacio final de una palabra completada sin errores cuenta como carácter correcto; el pool de
palabras es el mismo del arcade (sin acentos) para que el PPM sea comparable.

L15 — "Muy bien vamos a gregar ahora un tipo monkeytype también, para completar palabras con
tiempo si sabes que es monkey type te paso el link https://monkeytype.com/ para que lol rebices
solo agrega el de elegir tiempo para completar palabras y revisar la precion y palabras por
minuto"

Referencia revisada: el frontend de monkeytype (frontend/src/ts/test/test-stats.ts) calcula wpm y
raw desde caracteres correctos sobre 5 por minuto, y la precisión como
correctos/(correctos+incorrectos). Decisiones: duraciones 15/30/60 s; tipado permisivo; el
espacio final de una palabra completada sin errores cuenta como carácter correcto; el pool es el
mismo del arcade (sin acentos) para que el PPM sea comparable.

L16 — T12/T13 entregados: motor de test cronometrado con 20 tests nuevos (102 en total, verdes),
pantalla estilo monkeytype con selector 15/30/60 s, PPM, precisión, PPM bruto y mejor marca por
duración. Decisiones: el reloj arranca con la primera tecla (como monkeytype), el campo de texto
es permisivo —un error queda visible y se contabiliza en lugar de rebotar—, y al completar una
palabra solo queda en el campo la cola posterior al último espacio, para no desincronizar el
buffer del motor. El progreso guardado antes de esta función se sigue leyendo: `testBests` se
decodifica con `decodeIfPresent` y hay un test de migración con un JSON viejo.

L17 — "Si como un hueco que no se un caracter y que en cada cambio de progresion y palabra no tenga que colocar dos espacios para quitar las """ (reporte previo: "o que significan los dos .. despues de cada palabra?").

Causa: las líneas de lista del curriculum separaban las palabras con dos espacios
(`asdf  jklñ`), y el drill estricto pide una pulsación por carácter, así que cambiar de palabra
costaba dos espacios; el separador de los drills remediales (`joined(separator: "  ")`) hacía lo
mismo. Encima `CharacterStrip.display(_:)` dibujaba cada espacio como `·`, que se lee como un
carácter a teclear. Corregido: un solo espacio en todo el texto de los drills y en el separador
remedial, y el espacio ahora se dibuja como celda vacía (hueco) que conserva ancho y alto, así
el subrayado sigue marcando la próxima tecla sin mostrar un glifo. Test nuevo: ninguna línea de
drill pide dos espacios (103 verdes).
