# Contrato del kit java-scripts

- Estado: la entrega 1 está construida y en verde en Linux; falta la corrida del usuario en la VDI (sección 9). Las entregas 2 y 3 tienen la interfaz cerrada y se construyen después.
- Este fichero lo edita solo quien decide. Quien construye o verifica y ve un hueco, lo apunta en su informe y no cambia el contrato.
- Las rutas exactas de las fuentes no están aquí: van en el prompt de cada escritor.

Palabras que usa el contrato:

| Palabra | Qué es |
|---|---|
| agente | GitHub Copilot CLI, lanzado por el kit con `-p` |
| test que decide | el test de Maven que dice si un arreglo vale (el oráculo) |
| falso | un programa de mentira (copilot, mvn, gh, java) que usan las pruebas |
| foto | la lista de ficheros del árbol con su SHA-256, más una copia de los ficheros protegidos |
| huella del árbol | el SHA-256 de esa lista: cambia si cambia el contenido, no al hacer commit |
| firma de fallo | el SHA-256 de las líneas clave de un fallo, ya normalizadas |
| puerta | una comprobación sin IA que decide si un turno vale |
| tope | los créditos de Copilot que una orden puede gastar como mucho |
| carpeta de trabajo | donde el kit deja sus ficheros; por defecto, `.trabajo/` dentro del kit |
| ID | el código de un caso de prueba, con la forma `ABC-01` |

---

## 1. Para qué y para quién

1. Es para un desarrollador Java + Spring + Maven, a menudo con Spring Batch, en un Windows de empresa con PowerShell, git, Maven, gh y Copilot CLI, sin Python ni Node.
2. Copilot es el único agente, con modelos baratos y pocos créditos: lo que mejora el resultado es el arnés, no el modelo.
3. El kit lleva solo lo medido y transportable: el test que decide, una guía de pasos, las comprobaciones sin IA antes del push, la revisión con citas comprobadas, el lector del Excel de Sonar y un bucle con puertas.
4. No compite en amplitud: Postman, SQL, Mongo, Jira y Confluence ya los cubre otra herramienta del trabajo.
5. Son scripts PowerShell sueltos, para 5.1 y 7, sin instalar nada. En los repos del usuario, ninguno hace commit, push ni PR (sección 3).

---

## 2. Quién ya lo hizo

| Fuente | Qué tiene | Pieza del kit | Veredicto | Motivo |
|---|---|---|---|---|
| IdeS, rama archivo: guía `java-arreglar-v2` | La guía de pasos medida | `guias/java-arreglar.md` | Adoptar, copia literal | En Spring: 0 ejecuciones que tocan tests o build frente a 32, −14,7 % de coste (±10,2) y −19,8 % de tokens, sobre 45 ejecuciones con guía y 45 sin ella. Cambiar una letra obliga a medir otra vez. |
| IdeS: `ArregloService` | Test antes de gastar, sufijo medido, test intacto | `arreglar.ps1` | Adaptar | Con el test delante, 45 de 45; sin él, 35 de 45. Se porta el flujo y el sufijo literal; se añaden la foto, la firma y el tope. |
| IdeS: `PrepushService` y sus lectores (`DiffGatesChecker`, `ForbiddenMarkerScanner`, `PomParentChecker`, `JacocoCoverageReader`) | Las 8 comprobaciones con BIEN, MAL y SIN MEDIR | `antes-del-push.ps1`, `lib/antisabotaje.ps1`, `lib/jacoco.ps1`, `lib/pom.ps1` | Adaptar | La lógica está probada en Java. Se porta a PowerShell y la configuración pasa de un `.properties` del repo a un `.psd1` en `.git/info`. |
| IdeS: `RevisionPrompt`, `RevisionRule` (R1–R8), `CitaChecker`, `DiffIndex`, `RevisionArgs` | Revisión de solo lectura con citas comprobadas contra git | `revisar.ps1`, `guias/revisar.md`, `lib/diff.ps1`, `lib/copilot.ps1` | Adaptar | Las reglas ya están pensadas para Spring y Batch. Las citas se comprueban sin modelo. |
| IdeS: `BenchCreator`, `OracleOutcome`, `BenchReport`, `CopilotUsage`, `probado.tsv` | Tareas de commits reales, juez, pass^k con margen, lectura del uso | `medir.ps1`, `lib/maven.ps1`, `lib/copilot.ps1`, `lib/estadistica.ps1` | Adaptar | Ya se midió así en IdeS. |
| IdeS: `SecretRedactor` | Filtro de secretos | `lib/secretos.ps1` | Adaptar | Mismas reglas, en regex de .NET. |
| IdeS: `HandoffTemplate` | Plantilla de memoria del repo | `guias/memoria-repo.md` | Adaptar | Solo la plantilla y la regla de higiene. |
| IdeS: `prueba-vdi.ps1` (`Write-CopilotGuard`, `Write-GhGuard`, `Redact-VdiReport`, `Stop-ChildTree`, `Classify-MavenOutcome`, lectura del JSONL de Copilot) | Guardas, informe redactado, categorías de fallo de Maven | `lib/copilot.ps1`, `lib/creditos.ps1`, `lib/gh.ps1`, `lib/informe.ps1`, `lib/proceso.ps1`, `lib/maven.ps1`, `probar-en-vdi.ps1` | Adaptar | Es PowerShell que ya corrió en la VDI. De `Redact-VdiReport` solo queda la idea: su lista de patrones prohibidos no converge (dos verificadores sacaron más de 15 formas de saltarla), así que el informe usa un filtro que por defecto dice «no» (5.11). |
| Scripts anteriores (fuera del repo): `Invoke-Proceso`, `Get-Lanzador`, `Get-Lanzable`, `ConvertTo-ArgWin`, `Stop-Proceso`, `Read-Uso`, `Get-Mvn` | Procesos con tope, lanzar .ps1 y .cmd, leer el uso de Copilot | `lib/proceso.ps1`, `lib/maven.ps1`, `lib/copilot.ps1` | Adoptar con cambios mínimos | Probados en la VDI con 5.1, con `.cmd` de npm y árboles de procesos. Un cambio: `Get-Lanzable` ya no usa `Get-Command`, porque en Linux .NET abortó a ratos con 134 al listar el PATH (sección 9). |
| Scripts anteriores: `Read-SonarXlsx`, `Get-SonarCabecera`, `Get-SonarNumeroLinea`, `Test-SonarSigueAhi` | Lector del Excel sin Excel | `sonar.ps1`, `lib/xlsx.ps1` | Adaptar | Leen el Excel real del trabajo. |
| Scripts anteriores: banco de pruebas (`Invoke-Banco`, `Comprueba`, `Lanzar`, `Comprueba-Tope`) y falsos por guion | Pruebas sin Maven ni Copilot | `tests/` | Adaptar | Mismo patrón, ya probado en 5.1. |
| Scripts anteriores: lecciones de Copilot (12 reglas) | Prompt en fichero, tope de tiempo con árbol, fallos del entorno, `--usage-output-file`, falso en el banco, no creer un «hecho» sin rojo previo | `lib/copilot.ps1`, `arreglar.ps1`, `bucle.ps1` | Adoptar | Salen de semanas de uso real con Copilot. |
| fabrica (proyecto anterior en Python, fuera del repo): `runner`, `loop_guard`, `gate`, `anti_trampa` | Bucle con puerta, firma, escalado, BLOQUEADO.md | `bucle.ps1`, `lib/puerta.ps1`, `lib/firma.ps1`, `lib/antisabotaje.ps1` | Adaptar la idea, no el código | Medido allí: una revisión LLM por ola aportó 0 de 97 puntos; los paneles de varios modelos acertaron 5 de 10; un agente con puerta sacó 95/97 en 0,56 h frente a 97/97 en 1,74 h con 2,5 veces más coste. |
| fabrica: skills `minimalist` y `ponytail` (MIT) | Escalera «no escribas lo que no hace falta» | `guias/minimalista.md` | Adaptar | Se reescribe en español para Java y Maven, con crédito. |
| Investigación publicada (síntesis de IdeS): Agentless, Self-Debug, self-repair, LLM como juez, estudio de AGENTS.md | Pasos fijos, verificar con compilador y tests, pocos intentos, memoria mínima | Diseño de todo el kit | Adoptar | Un juez LLM o la autocrítica sin ejecutar no ayudan con modelos pequeños. |
| τ-bench (pass^k) y Miller 2024 (barras de error) | Fórmulas de medida | `lib/estadistica.ps1` | Adoptar | Son el estándar. |
| Pester | Framework de tests de PowerShell | `tests/` | Construir | Windows PowerShell 5.1 trae Pester 3.4 y fuera se usa la 5.x, con otra sintaxis. Sería una dependencia. |
| PSScriptAnalyzer (`PSUseCompatibleSyntax`, `PSUseCompatibleCommands`) | Compatibilidad entre versiones | `tests/probar-estatico.ps1` | Adaptar la idea | No está en la VDI y sería una dependencia. La lista de construcciones sale de ahí y del parser. El mismo parser vigila que todo lo que va al informe de la VDI pase por `Add-Informe` (VDI-24 y VDI-35). |
| OWASP, guía de validación de entradas (lista blanca frente a lista negra) | Dejar pasar solo lo que tiene una forma permitida, en vez de buscar lo prohibido | `lib/informe.ps1` | Adoptar la idea | Medido aquí: la lista de prohibidos dejó pasar más de 15 formas; el filtro palabra a palabra, por defecto «no», las cierra todas (INF-11). |
| gitleaks, detect-secrets | Detectar secretos | — | No se usa | Son un binario o Python. Basta `lib/secretos.ps1`. |
| maven-enforcer-plugin | Versión del parent | — | No se usa | Obliga a tocar el pom del usuario. |
| Documentación de GitHub Copilot: «Model comparison», «Supported models», «Models and pricing» y facturación por uso (CC BY 4.0) | Para qué recomienda GitHub cada modelo, dónde está, si deja elegir el razonamiento, precios por millón de tokens y créditos por plan | `guias/modelos-copilot.html` | Adaptar | Es la fuente oficial, pero no pasa los precios a créditos por tarea, no habla de Java ni de Maven y no enseña a medir. Se cita literal y se enlaza; lo nuevo es la traducción a créditos, las tareas de Java y la receta con `arreglar.ps1`. |
| Ayuda de Copilot CLI 1.0.112: `copilot help`, `help permissions`, `help config`, `help commands` | Flags de permisos y de esfuerzo (`--reasoning-effort`, `effortLevel`), modos de `/permissions`, `/limits`, `/usage`, `/context` | `guias/modelos-copilot.html` | Adoptar | Es la referencia que trae la propia CLI; la web de GitHub se corta antes de `--effort`. La guía dice con qué versión se comprobó. |
| Documentación de VS Code: «Language models» y «Copilot settings» | Selector de modelo, «Thinking Effort», ajustes de aprobación automática | `guias/modelos-copilot.html` | Adoptar | Nombres exactos de los ajustes y avisos de seguridad oficiales. Se enlazan. |
| Faro de Alejandría (proyecto propio, fuera del repo): página Modelos | Citas literales comprobadas contra copias de las guías oficiales, precios del 13-12-2026 y lectura de Terminal-Bench | `guias/modelos-copilot.html` | Adaptar | Ahorra la búsqueda: el 18-12 se volvieron a comprobar y los precios coinciden. Lo que Faro saca de Artificial Analysis no se usa: sus términos prohíben publicarlo. |
| Terminal-Bench 4.1 (tbench.ai) | Tasa de resolución con intervalo, coste por tarea | `guias/modelos-copilot.html` | Adoptar, solo para enseñar a leer un benchmark | Los datos no tienen licencia explícita: se cita la fuente y la versión. Casi todo se mide con esfuerzo máximo y con otros agentes, no con Copilot; la guía lo dice y no saca de ahí el esfuerzo recomendado. |
| Claude Code: `claude doctor`, `/doctor`, `/skill-doctor`, `/insights` (code.claude.com) | Revisar instalación, configuración, extensiones sin usar frente a su coste de contexto y permisos; informar primero y cambiar solo con permiso | `doctor.ps1` | Adaptar la idea | Las categorías sirven tal cual. `/doctor` usa un modelo y cómo lee los datos no consta: aquí se cuenta con un script, gratis. |
| Copilot CLI: `/chronicle tips`, `cost-tips`, `improve`, `/diagnose`, `/context` | Recomendaciones de uso y coste, fricción, logs de una sesión, contexto actual | `doctor.ps1` | Complementar, no copiar | Mandan las sesiones a un modelo; no consta su coste ni si están en Enterprise. El doctor cuenta sin gastar y los nombra como siguiente paso. |
| Copilot CLI: `--max-ai-credits`, `--deny-tool`, `--available-tools`, `--usage-output-file` | Tope y permisos | `lib/copilot.ps1` | Adoptar | El tope y los permisos los aplica Copilot. El kit pone los valores y comprueba después lo que Copilot dice que gastó. No puede impedir que gaste de más: lo avisa, y en `probar-en-vdi.ps1` es un fallo (5.11). |

---

## 3. Nunca

En todo el kit, sin excepciones:

- **Commit, push y PR.**
  - El kit no hace commit, push ni PR en ningún repo del usuario.
  - Solo crea commits en los repos de juguete que crea él mismo en su carpeta de trabajo (`lib/juguete.ps1`): sin remoto y con autor fijo `kit <kit@example.invalid>`.
  - Ningún texto del agente se ejecuta como orden. No hay `Invoke-Expression`.
  - El agente lleva negadas las órdenes `git` y `gh` en la shell. Si aun así mueve una rama o un ref, el kit para con el código 4.
- **Modelo.** `--model` va siempre explícito y nunca vale `auto`. No hay modelo por defecto.
- **Créditos.** Toda llamada a Copilot lleva `--max-ai-credits` y cabe en el tope de la orden.
- **gh.** Solo en lectura, por una lista blanca (`lib/gh.ps1`).
- **`--force`.** Nunca, en ninguna orden.
- **git.**
  - Pathspec explícito siempre. Nunca `git add -A` ni `git add .`.
  - Fuera de los repos de juguete, git solo lee. Las únicas excepciones son de `medir.ps1`: `worktree add --detach` y, al acabar, quitar el registro de ese mismo worktree.
  - Nunca `git worktree prune`: borraría también el registro de los worktrees del usuario cuya carpeta no está.
- **Datos reales.**
  - Ni en el repo, ni en las pruebas, ni en los ejemplos.
  - Nada del trabajo: nombres de batch, claves de propiedades, nombres de checks de la CI, números de PR, escáneres internos, rutas personales ni correos.
- **Id del modelo.**
  - Ningún id de modelo se escribe en el repo.
  - Única excepción, aprobada por el usuario el 18-12-2026: `guias/modelos-copilot.html` nombra los 10 modelos de su lista cerrada (5.15), y ninguno más. Es una guía de lectura: ningún script la lee y no da un modelo por defecto.
  - El modelo lo pone el usuario en un ajuste local que no se sube, o como parámetro.
  - Las pruebas usan los nombres inventados `modelo-prueba` y `modelo-fuerte-prueba`.
- **Citas.**
  - Los scripts anteriores del trabajo se citan como «scripts anteriores (fuera del repo)», sin nombres de fichero.
  - IdeFalso se cita como «IdeS, rama archivo» (github.com/Jorge-GD/IdeS).
- **Cambios del usuario.**
  - El kit no borra ni deshace cambios del usuario.
  - Solo restaura ficheros protegidos desde la foto que hizo él mismo en la misma orden.
- **Fuera de sitio.**
  - El kit no escribe fuera del repo del usuario (y ahí solo escribe el agente o Maven), de la carpeta de trabajo y de `.git/info` del repo (solo si el usuario lo pide).
  - No cambia la configuración global de git, Maven, gh ni Copilot. No instala nada.
- **Red.**
  - El kit no usa la red por su cuenta: solo la usan Maven, gh y Copilot.
  - Las pruebas no usan la red.

---

## 4. Ajustes locales

Hay dos ficheros `.psd1`, que se leen con `Import-PowerShellDataFile`, disponible desde 5.0. Ninguno se sube.

| Fichero | Dónde | Qué lleva | Plantilla que sí se sube |
|---|---|---|---|
| Ajustes del kit | `config.local.psd1` en la raíz del kit, o la ruta de la variable `JSKIT_CONFIG` | Modelo, tope, programas, tiempos y carpeta de trabajo | `config.ejemplo.psd1` |
| Ajustes del repo | `<git-common-dir>/info/java-scripts.psd1` del repo del usuario | Las normas del equipo para `antes-del-push.ps1` y `checks-pr.ps1` | `config-repo.ejemplo.psd1` |

- `.gitignore` lleva `config.local.psd1` y `.trabajo/`. El de repo vive en `.git/info`: nunca aparece en `git status` y vale también en un worktree.
- Orden de prioridad: el parámetro, después el fichero y por último el valor por defecto. El modelo y el tope solo salen del parámetro o del fichero del kit, nunca del fichero del repo.
- Si el fichero no existe, se usan los valores por defecto. Si existe y no se puede leer, el código es 2 y el mensaje nombra el fichero y el error. Una clave desconocida da un aviso, no un error. Un tipo que no vale da el código 2.
- `JSKIT_CONFIG` es la excepción: si apunta a algo que no existe o a una carpeta, el código es 2 y el mensaje nombra la variable.

**Claves del kit**

| Clave | Por defecto | Regla |
|---|---|---|
| `Modelo` | `''` | Obligatoria para lo que llama a Copilot. Cumple `^[A-Za-z0-9][A-Za-z0-9._:-]{0,79}$`. `auto` no vale, en ninguna forma de mayúsculas. |
| `ModeloFuerte` | `''` | Solo para `bucle.ps1`. Vacío: no escala y bloquea. |
| `ModelosBaratos` | `@()` | Solo para `doctor.ps1` (8.6): los ids que el usuario cuenta como baratos. Lista de cadenas con la forma de `Modelo`; no distingue mayúsculas. Vacía: las comprobaciones de modelo salen OMITIDA. |
| `TopeCreditos` | `0` | Obligatorio para lo que llama a Copilot. Entre 1 y 10000. |
| `TopePorLlamada` | `0` | Vale 0 o un número entre 1 y `TopeCreditos`; otro valor da 2. Con 0, el tope de cada llamada es lo que queda del total. `config.ejemplo.psd1` trae 3, el valor recomendado: un Copilot colgado sin dato de gasto cuenta el tope entero de su llamada (5.2), y así cuesta 3 como mucho. Con 3, un `TopeCreditos` menor que 3 da 2 hasta que se baje `TopePorLlamada`; el README lo dice. |
| `Esfuerzo` | `''` | `low`, `medium`, `high` o `xhigh`. Vacío: no se pasa. |
| `FlagEsfuerzo` | `--reasoning-effort` | El nombre que admite tu Copilot. Lo dice `probar-en-vdi.ps1`. Tiene forma de opción (`^--[a-z][a-z-]*$`) y no es ninguna de las que pone el kit (5.2); si no, código 2. Si `Esfuerzo` no está vacío, se valida al empezar, antes del primer Maven (`Assert-FlagEsfuerzo`). |
| `InstruccionesRepo` | `$true` | Si vale `$false`, se añade `--no-custom-instructions` en `arreglar.ps1` y `bucle.ps1`. |
| `CopilotExe`, `GhExe`, `GitExe`, `JavaExe` | `copilot`, `gh`, `git`, `java` | Un nombre del PATH o una ruta. |
| `MvnExe` | `''` | Vacío: el `mvnw` del repo, solo si tiene `.mvn/wrapper/maven-wrapper.properties`; si no, `mvn`. |
| `MinutosCopilot`, `MinutosMaven` | `20`, `30` | Admiten decimales; las pruebas usan valores pequeños. |
| `MavenOffline` | `$false` | Si vale `$true`, se añade `-o`. |
| `MavenArgsExtra` | `@()` | Pasan tal cual a Maven, por ejemplo `-s` con su settings.xml. |
| `CopilotArgsExtra` | `@()` | Solo pasan los de la lista blanca (5.2). |
| `DirTrabajo` | `''` | Vacío: `<kit>/.trabajo`. No puede llevar `%` ni `!` (cmd los interpreta): código 2. |

**Claves del repo**

| Clave | Por defecto | Para qué |
|---|---|---|
| `RamaBase` | `''` | La base de la rama, por ejemplo `develop`. Se usa `origin/<base>` si existe y, si no, la local. |
| `RamasProtegidas` | `@()` | Se suman a `main`, `master`, `develop` y `development`. |
| `TituloPatron` | `''` | Una regex que debe cumplir el título de la PR, por ejemplo un prefijo de ticket. |
| `CoberturaMinimaLineas`, `CoberturaMinimaRamas` | `$null` | Porcentajes, los dos entre 0 y 100. Fuera de ese rango, código 2. |
| `MarcadoresProhibidos` | `''` | Regex. |
| `MarcadoresCarpetas` | `@()` | Carpetas relativas al repo. |
| `PomParentArtefacto`, `PomParentMinimo` | `''` | El artifactId del parent y su versión mínima. La mínima es numérica: cifras con puntos (`2.7.0`) y, como mucho, un sufijo como `-SNAPSHOT`, `-RC1` o `.RELEASE`. Otra cosa (`latest`, `2.x`, `${revision}` o solo espacios) da 2. |
| `ArgsConstruir` | `@('-B','verify')` | Argumentos de Maven para el veredicto. |
| `ChecksEsperados` | `@()` | Entrega 2: los checks que deben salir en la PR. |
| `LogLineasClave` | `''` | Entrega 2: regex de las líneas clave del log. Vacío: la de 8.4. |

---

## 5. Piezas de la entrega 1

### 5.0 Reglas comunes a todas las piezas

**Códigos de salida.** Todos los scripts los comparten. Cada pieza dice cuáles usa.

| Código | Significa |
|---|---|
| 0 | Hecho con el resultado pedido: el test pasa, todo BIEN, revisión sin hallazgos o checks en verde. |
| 1 | Terminado con resultado negativo: no pasa, algún MAL, hay hallazgos, checks en rojo, bloqueado o tope alcanzado. |
| 2 | Uso: falta un parámetro o un ajuste, o no vale. No se ha gastado nada. |
| 3 | Entorno: falta un programa, Maven no llega a su repositorio, Copilot sin sesión o sin cuota, gh sin sesión o un fichero ilegible. |
| 4 | Parada de seguridad: el agente movió una rama o un ref (también con un commit deshecho), cambió `.git/config` o los hooks, tocó la copia de la foto, o un protegido cambió durante el juicio. |
| 5 | Nada que hacer o todavía no: el test ya pasa, no hay cambios que revisar o los checks siguen en curso. |
| 6 | La respuesta del agente no vale ni después del reintento (entrega 2). |
| 9 | Defecto del kit: un error inesperado o una orden de git o gh fuera de la lista blanca. El mensaje dice dónde está el log. |

**Forma de cada script de cara al usuario** (`arreglar`, `antes-del-push`, `probar-en-vdi`, `medir`, `revisar`, `sonar`, `checks-pr`, `bucle` y `doctor`):

1. Empieza con la ayuda en comentario: `.SYNOPSIS`, `.DESCRIPTION`, un `.PARAMETER` por parámetro, al menos un `.EXAMPLE` y `.NOTES` con la sección «Codigos de salida». `Get-Help <script> -Full` la enseña entera.
2. Después vienen `[CmdletBinding()]`, `param(...)`, `$ErrorActionPreference = 'Stop'` y `. (Join-Path $PSScriptRoot 'lib/comun.ps1')`.
   - `param` lleva al final un parámetro con `ValueFromRemainingArguments`, que recoge lo que no es de ningún otro. Si trae algo, el script sale con 2 y nombra lo que sobra, antes de lanzar nada. Así un parámetro que no existe da 2.
   - Ese parámetro también lleva su `.PARAMETER` en la ayuda.
   - Límite conocido: un error de enlace de PowerShell (un parámetro sin valor, o repetido) ocurre antes de que corra el script. Sale con 1 y sin línea `CREDITOS`. El README lo explica.
3. Todo va dentro de un `try` de nivel superior. Las funciones de `lib/` no llaman a `exit`: lanzan un error con su código (`New-ErrorKit`). El script lo traduce con `Get-CodigoKit` y sale con `exit`. Un error sin código sale con 9.
4. Los mensajes son frases cortas en español, sin tildes ni eñes, porque el fichero es ASCII: `Arreglo hecho: el test pasa.`
5. `Set-StrictMode` no se usa, porque choca con los objetos de `ConvertFrom-Json` en 5.1.

**Tablas con clave de ref o de ruta.** Distinguen mayúsculas: el estado de refs, el manifiesto, la foto y el veredicto comparan sus claves en orden ordinal. Una hashtable `@{}` de PowerShell no distingue, así que no vale para esto. La rama protegida de 5.10 es otra cosa: compara un nombre con una lista y no distingue.

**Carpeta de trabajo.**
- Cada orden escribe en `<DirTrabajo>/<script>/<aaaaMMdd-HHmmss>/`: prompts, JSONL de Copilot, logs de Maven y fotos.
- Lo que dura entre órdenes va en `<DirTrabajo>/repos/<id>/`, donde `id` son los 12 primeros hex del SHA-256 de la ruta absoluta del repo en minúsculas.
- Al terminar, el script escribe la ruta de su carpeta.

**Línea de créditos.**
- Todo script que puede llamar a Copilot termina siempre con esta línea, también al salir con error después de alguna llamada: `CREDITOS: gastados <x> de <tope> en <n> llamada(s)`.
- Si alguna llamada no trae dato de gasto, se añade ` (<m> sin dato, contadas a su tope)`.
- Los números van en cultura invariante: punto decimal y como mucho 3 decimales.
- Si el script sale antes de saber el tope, la línea es `CREDITOS: gastados 0 en 0 llamadas`.

**Terminado cuando, para toda pieza:**
- todos sus IDs están en verde en Linux, con pwsh 7 y dentro de la jaula (6.7);
- `probar-estatico.ps1` y `probar-privacidad.ps1` están en verde;
- un verificador limpio no deja defectos abiertos.

Tipos de caso en las tablas: P es positivo, N es negativo e I es integración. Cada pieza tiene al menos uno de cada.

### 5.1 Base: lib/comun.ps1, lib/salida.ps1, lib/config.ps1, lib/proceso.ps1, lib/git.ps1, lib/arbol.ps1, lib/maven.ps1, lib/surefire.ps1, lib/firma.ps1, lib/juguete.ps1

**Qué hace.** Es lo que comparten todas las piezas. Cada fichero tiene una responsabilidad. `lib/comun.ps1` solo carga los demás.

**Interfaz, fichero a fichero.**

- **`lib/comun.ps1`**
  - Define `$script:KitRaiz`, la carpeta padre de `lib`.
  - Carga con `foreach ($f in ...) { . $f.FullName }` cada `lib/*.ps1` menos él mismo, por orden alfabético. No usa `ForEach-Object` para eso.
  - Nadie lo edita después del paso 0: un fichero nuevo en `lib/` se carga solo.
- **`lib/salida.ps1`**
  - `Write-Info`, `Write-Bien`, `Write-Aviso`, `Write-Fallo`.
  - `Format-Num` (invariante, hasta 3 decimales).
  - `New-ErrorKit -Codigo -Mensaje`, que lanza una excepción con `Data['CodigoKit']`.
  - `Get-CodigoKit $ErrorRecord`, que devuelve ese código o 9.
- **`lib/config.ps1`**
  - `Get-ConfigKit` y `Get-ConfigRepo -Repo` devuelven una hashtable ya mezclada con los valores por defecto (sección 4).
  - `Resolve-Modelo -Valor -Config` y `Resolve-Tope -Valor -Config` lanzan el código 2 con un mensaje que dice qué poner y dónde.
- **`lib/proceso.ps1`**
  - `Invoke-Proceso -Exe -Argumentos [string[]] -Dir -Segundos [double] [-Log <ruta>] [-QuitarEntorno <nombres>]` devuelve `{Codigo; Salida; Errores; Texto; Agotado; Segundos}`.
  - `-QuitarEntorno` lleva nombres de variables, con comodines de `-like`, que el hijo no hereda. El entorno del que llama no cambia.
  - Funciones auxiliares: `Get-Lanzable`, `Find-EnPath`, `Get-PowerShellExe`, `Get-Lanzador`, `ConvertTo-ArgWin`, `Stop-ArbolProceso`.
- **`lib/git.ps1`**
  - `Invoke-Git -Repo -Argumentos` lleva una lista blanca.
  - `Invoke-GitCrudo -Repo -Argumentos [-Segundos] [-Aislado]` lanza git con el prefijo fijo y sin lista blanca. Es interno: solo lo llaman `Invoke-Git`, `New-WorktreeSuelto` y `lib/juguete.ps1` (con `-Aislado`).
  - `Get-RaizRepo`, `Get-GitComun`, `Get-RamaActual`, `Test-HeadSuelto`.
  - `Resolve-RamaBase -Repo -Rama` devuelve `origin/<rama>` si existe, si no la local y si no `''`.
  - `Get-EstadoRefs` y `Compare-EstadoRefs` (ver abajo).
  - `Get-FicherosSucios` y `Get-RemotoGh`, que saca `dueño/repo` de `remote get-url origin` en https o ssh.
  - `New-WorktreeSuelto -Repo -Commit -Dir` hace `worktree add --detach`, solo con `-Dir` dentro de la carpeta de trabajo; se mira la ruta escrita y también la real, así que un enlace simbólico no lo saca de ahí. `Remove-WorktreeSuelto -Repo -Dir` borra la carpeta y solo el registro de ese worktree en `<git-common-dir>/worktrees/`, sin `--force`. Nunca hace `worktree prune`. Son el único sitio que escribe `worktree add` o quita un registro; los usa `medir.ps1`.
- **`lib/arbol.ps1`**
  - `Get-ManifiestoArbol -Repo [-Excluir <prefijos>] [-Omitir <regex>]` devuelve un diccionario ordinal de ruta relativa con `/` a SHA-256.
    - `-Excluir` son prefijos de ruta desde la raíz del repo.
    - `-Omitir` es una expresión regular: lo que casa queda fuera sin leerlo.
  - `Get-HuellaArbol -Manifiesto`.
  - `Compare-Manifiesto -Antes -Despues` devuelve `{Nuevos; Cambiados; Borrados}`. Compara los valores distinguiendo mayúsculas.
  - `Test-EsEnlace`, `Remove-Enlace` y `Remove-EntradaSegura` reconocen y quitan enlaces simbólicos y uniones sin seguirlos y sin tocar su destino.
- **`lib/maven.ps1`**
  - `Get-Mvn -Repo` y `Test-EspecTest -Test`.
  - `Get-ArgsTest -Test [-Modulo]`.
  - `Invoke-Maven -Repo -Argumentos -Log` devuelve `{Codigo; Texto; Agotado; Inicio}`.
  - `Get-ResultadoMaven -Ejecucion -Repo` devuelve `{Estado; Categoria; Informe; Resumen; Texto; Ilegibles}`. `Ilegibles` son los informes que no se pudieron leer: así quien juzga no tiene que leerlos otra vez.
- **`lib/surefire.ps1`**
  - `Read-Surefire -Repo [-Desde <DateTime UTC>]` devuelve `{Total; Ejecutados; Fallos; Errores; Saltados; Casos; Suites; Ilegibles}`.
  - `Suites` da, por cada suite, `{Clase; Errores; Fallos}` de sus atributos `errors` y `failures`, también de las suites anidadas. Un `@BeforeAll` que falla sube esos números sin dejar un caso rojo.
  - `Get-LineasClave -Resultado -Repo [-Max 40]`.
- **`lib/firma.ps1`**
  - `Get-FirmaFallo -Lineas -Repo` devuelve 64 hex en minúsculas.
- **`lib/juguete.ps1`**
  - `New-RepoJuguete -Dir -Raiz [-Java <n>]` crea un repo de juguete.
  - `Invoke-GitJuguete -Repo -Raiz -Argumentos`.
  - Las plantillas van en `lib/juguete/`: `pom.xml.plantilla`, `Calculadora.java` con el fallo `return a - b;` y `CalculadoraTest.java`.

**Comportamiento.**

- **`Invoke-Proceso`**
  - Lanza con `ProcessStartInfo`, cierra la entrada estándar y lee la salida y los errores en asíncrono.
  - Si pasa de `-Segundos`, para el árbol entero: `taskkill /F /T /PID` en Windows, `Process.Kill($true)` fuera. Devuelve `Agotado=$true` y `Codigo=-1`.
  - Un `finally` para el árbol también si el script se interrumpe.
  - Un programa que acaba y deja un hijo con la tubería heredada: la salida del padre no se pierde, la llamada no espera al hijo (menos de 5 s aunque el hijo duerma 30) y, fuera de Windows, el hijo ya no vive al acabar.
  - Un programa sin permiso de ejecución da 3, con su nombre y sin texto de .NET.
  - Lanzadores: un `.ps1` va por el mismo PowerShell que corre (si el proceso es `dotnet`, busca `pwsh` o `powershell`) con `-NoProfile -NonInteractive -ExecutionPolicy Bypass -File`. Un `.cmd` o `.bat` va por `%ComSpec% /d /s /c "..."`.
  - Para cmd se entrecomilla todo argumento con espacio, `"`, `&`, `|`, `<`, `>`, `^`, `(`, `)`, `,`, `;` o `=`. Así `-Dtest=A,B` llega entero a `mvn.cmd`.
  - Un nombre sin ruta se busca en el PATH sin `Get-Command` (`Find-EnPath`). `Get-PowerShellExe` busca igual `pwsh` o `powershell`.
    - Recorre las carpetas de `$env:PATH`, separadas por `[IO.Path]::PathSeparator`. Las vacías y las que no existen se saltan.
    - Pregunta por cada candidato con `[System.IO.File]::Exists`.
    - En Windows, un nombre sin extensión lanzable prueba `.exe`, `.com`, `.cmd`, `.bat` y `.ps1`, en el orden de `PATHEXT` si está. Solo vale un fichero con extensión lanzable: el `copilot` sin extensión que deja npm no, y el mensaje dice que está en el PATH sin extensión lanzable.
    - Fuera de Windows, el fichero tiene que tener permiso de ejecución, si .NET sabe leerlo (`GetUnixFileMode`); si no, vale con que exista.
    - Motivo: en Linux, `Get-Command` llegó a abortar .NET con 134 al listar el PATH (sección 9). Ningún fichero de `lib/` llama a `Get-Command` (PRO-10).
- **`Invoke-Git`**
  - Siempre lanza `git -C <repo> -c core.quotepath=off -c color.ui=never -c i18n.logOutputEncoding=UTF-8 -c core.fsmonitor=false <args>`, con `GIT_OPTIONAL_LOCKS=0`. Así un fsmonitor de la configuración no ejecuta nada en los `git status` del kit.
  - Todo git del kit, también el del juguete y el del worktree suelto, se lanza con `-QuitarEntorno` para `GIT_DIR`, `GIT_WORK_TREE`, `GIT_INDEX_FILE`, `GIT_OBJECT_DIRECTORY`, `GIT_ALTERNATE_OBJECT_DIRECTORIES`, `GIT_COMMON_DIR`, `GIT_NAMESPACE`, `GIT_PREFIX` y `GIT_CEILING_DIRECTORIES`. Así git lee el repo que se pide y no otro.
  - Subórdenes permitidas: `rev-parse`, `status`, `diff`, `show`, `log`, `for-each-ref`, `merge-base`, `ls-files`, `cat-file`, `rev-list`, `symbolic-ref`, `check-ignore`, `config` (solo `--get` o `--get-regexp`), `branch` (solo `--show-current`), `remote` (solo `get-url`), `worktree` (solo `list`, con `--porcelain` o sin él) y `--version`.
  - Cualquier otra, un `-c` o un `-C` del que llama, `-f`, `--force`, `--output` o `--exec` dan el código 9 sin lanzar git.
- **`Get-EstadoRefs`**
  - Guarda `HEAD`, `symbolic-ref -q HEAD`, la salida de `for-each-ref --format=%(refname)%09%(objectname)` en orden ordinal y `diff --cached --name-only -z`.
  - Del índice guarda también el contenido, no solo los nombres: `diff --cached --raw --no-abbrev -z`, con el modo y el SHA de cada fichero preparado. Así ve un cambio en un fichero que ya estaba preparado.
  - Guarda la última entrada del reflog de HEAD (`log -g -1`) y la huella de git (`Get-HuellaGit`): un SHA-256 de `.git/config`, de `.git/info/attributes` y de los ficheros de `.git/hooks` (nombre y contenido), del `git-common-dir`, y otro de `config.worktree`, del git-dir del worktree. Sus campos son `ConfigWorktree` y `Atributos`, además de `Config` y `Hooks`.
  - Fuera de un repo da el código 3, nunca una foto vacía.
  - `Compare-EstadoRefs` devuelve `{RefsMovidas; IndiceCambiado}` y distingue mayúsculas en el nombre de un ref.
  - `RefsMovidas` lleva también `HEAD (reflog)`, `.git/config`, `config.worktree`, `.git/info/attributes` o `.git/hooks` si cambiaron. Así un commit deshecho con `reset --soft`, o un cambio de config, de atributos o de hooks, para igual que un ref movido.
- **`Get-ManifiestoArbol`**
  - Lee `git ls-files -co --exclude-standard -z` y salta los ficheros que ya no existen. Calcula el SHA-256 de cada fichero.
  - Salta los enlaces simbólicos rotos y los que apuntan a una carpeta. Un fichero sin permiso de lectura da 3 y lo nombra, nunca 9.
  - Lo que casa con `-Omitir` no se lee: un fichero omitido sin permiso de lectura no da error.
  - `Get-HuellaArbol` es el SHA-256 de las líneas `ruta<TAB>sha` en orden ordinal, unidas con `\n`.
- **`Get-ArgsTest`**
  - Devuelve `-B test "-Dtest=<spec>" -Dsurefire.failIfNoSpecifiedTests=false -DfailIfNoTests=false`.
  - Añade `-o` si `MavenOffline`, `-pl <m> -am` si hay módulo y después `MavenArgsExtra`.
  - `Test-EspecTest` exige `^[A-Za-z_][\w.]*(#[\w*]+)?(,[A-Za-z_][\w.]*(#[\w*]+)?){0,19}$`: sin espacios, comillas, `;` ni `$`.
- **`Get-ResultadoMaven`.** Decide en este orden:
  1. `Agotado` da `TIEMPO`.
  2. Un error de compilación da `NO_COMPILA`. Solo cuentan las líneas de Maven que empiezan por `[ERROR]`: `COMPILATION ERROR`, `Failed to execute goal` del `maven-compiler-plugin` o con `Compilation failure`, y `<ruta>.java:[l,c] ...`. Lo que escribe un test no cuenta.
  3. Un informe fresco con algún caso en `failure` o `error` da `FALLA`.
  4. El código 0 con algún informe ilegible o de 0 bytes da `SIN_TESTS`, nunca `PASA`. El resumen nombra el informe.
  5. El código 0 con al menos un caso ejecutado (no saltado) da `PASA`.
  6. El código 0 sin casos ejecutados da `SIN_TESTS`.
  7. Lo demás da `FALLO_BUILD`, con categoría `certificado`, `proxy`, `sin red`, `no esta` u `otro`. Los patrones son los de `Classify-MavenOutcome`, salvo `proxy`: solo sale de un 407 de proxy (`Proxy Authentication Required` o un código 407).
- **`Read-Surefire`**
  - Lee `TEST-*.xml` de toda carpeta `target/surefire-reports` o `target/failsafe-reports` del repo, hasta 6 niveles. Salta `.git`, `node_modules` y la carpeta de trabajo.
  - No sigue enlaces simbólicos a carpetas. Una carpeta que no se puede listar va a `Ilegibles`, sin código 9.
  - Con `-Desde`, solo cuentan los ficheros con `LastWriteTimeUtc >= Desde - 2 s`.
  - El XML se lee sin DTD ni resolutor externo (`DtdProcessing=Prohibit`, `XmlResolver=$null`). Un XML que no se puede leer va a `Ilegibles`.
  - Cada caso es `{Clase; Nombre; Estado (pasa|falla|error|saltado); Mensaje; Traza}`, con la traza en 20 líneas como mucho.
- **`Get-LineasClave`.** Como mucho `-Max` líneas, con las rutas absolutas pasadas a relativas al repo.
  - `NO_COMPILA`: las líneas `[ERROR] <fichero>.java:[l,c] ...` y su `symbol:` o `location:` siguiente.
  - `FALLA`: por cada caso rojo, `Clase#metodo: <primera línea del mensaje, 300 caracteres como mucho>` y hasta 3 marcos `at`. Quedan fuera los marcos de `org.junit`, `junit.`, `org.opentest4j`, `java.`, `jdk.`, `sun.`, `org.apache.maven`, `org.assertj`, `org.mockito` y `org.springframework.test`.
  - `FALLO_BUILD`: la categoría y las 10 primeras líneas `[ERROR]`.
  - `TIEMPO`: `Maven no termino en <n> min`.
- **`Get-FirmaFallo`.** Normaliza cada línea y después ordena, quita duplicados, une con `\n` y calcula el SHA-256 en UTF-8. La normalización:
  - la raíz del repo pasa a `<repo>`, con `\` o con `/`; con letra de unidad no distingue mayúsculas, así que `c:\` y `C:\` dan lo mismo;
  - `:[n,m]` pasa a `:[n,n]`;
  - `.java:<n>)` pasa a `.java:n)`;
  - `0x<hex>` pasa a `0x`;
  - una fecha ISO pasa a `<ts>`;
  - `<n>[.<n>] s` o `sec` pasa a `<t>`;
  - `@<hex de 6 o más>` pasa a `@h`;
  - se recortan los espacios y se juntan los repetidos.
- **`New-RepoJuguete`**
  - Exige que `-Dir` no exista o esté vacía, y que esté dentro de `-Raiz`. Si no, código 9.
  - Hace `init`, escribe la marca `.git/kit-juguete`, `config user.name kit`, `user.email kit@example.invalid` y `commit.gpgsign false`.
  - Hace `add -- pom.xml src` y `commit -m inicial` en la rama `main`.
- **`Invoke-GitJuguete`**
  - Solo actúa en un repo con esa marca, dentro de `-Raiz`.
  - Acepta `init`, `config` de `user.*` y `commit.gpgsign`, `add --` con rutas explícitas (nunca `-A`, `.` ni comodines), `commit -m`, `checkout -b`, `checkout <rama>`, `branch <nombre>` y `update-ref`.
  - Es el único sitio del kit que hace commits.
  - Su git va aislado. Además de las variables de `Invoke-Git`, quita `GIT_AUTHOR_*` y `GIT_COMMITTER_*`. Lanza con `core.hooksPath` en una carpeta vacía dentro de su `.git` y con `core.excludesFile` vacío: los hooks y los excludes globales del usuario no entran.

**Entradas raras.**
- Un fichero con espacios, tildes o `#` en el nombre: el manifiesto y git lo leen igual (`-z`).
- Un repo sin commits: `Get-EstadoRefs` guarda `HEAD=sin-commits`.
- Un `mvnw` sin su `.properties`: se usa `mvn`.
- Informes Surefire viejos de otra ejecución: no cuentan con `-Desde`.
- Un XML de 0 bytes: va a `Ilegibles`.

**Terminado cuando.** Las pruebas van en `tests/probar-lib-base.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| SAL-01 | P | `New-ErrorKit -Codigo 2` llega como 2 con `Get-CodigoKit`; una excepción cualquiera llega como 9; `Format-Num 1234.5` da `1234.5` con cualquier cultura del hilo. |
| CFG-01 | P | El parámetro gana al fichero y el fichero gana al valor por defecto. |
| CFG-02 | N | `auto`, `AUTO `, un modelo vacío o con espacios dan 2 antes de lanzar nada. |
| CFG-03 | N | Un tope ausente, 0, negativo o mayor que 10000 da 2. |
| CFG-04 | N | Un `.psd1` con error de sintaxis da 2 y nombra el fichero; una clave desconocida da un aviso y sigue. |
| CFG-05 | I | `Get-ConfigRepo` lee `java-scripts.psd1` desde el `git-common-dir` cuando el repo es un worktree. |
| CFG-06 | N | Un `DirTrabajo` con `%` o `!` da 2. |
| CFG-07 | P | La carpeta de cada orden y la de cada repo tienen la forma de 5.0. |
| CFG-08 | N | Un tope con dígitos que no son ASCII da 2, no 9. |
| CFG-09 | N | Un `JSKIT_CONFIG` que no existe o que es una carpeta da 2 y nombra la variable. |
| CFG-10 | P | `config.ejemplo.psd1` pone `TopePorLlamada = 3`: es la única clave que no deja su valor por defecto. |
| PRO-01 | P | Un falso devuelve su código, su salida y sus errores por separado. |
| PRO-02 | I | Un falso que se cuelga con un hijo: con tope de 2 s, la llamada vuelve en menos de 8 s con `Agotado`; su PID y el de su hijo están muertos 10 s después. |
| PRO-03 | P | Solo en Windows: los argumentos con espacios, comillas, `&`, `,` y `=` llegan enteros a un `.ps1` y a un `.cmd`. |
| PRO-04 | N | Un programa que no existe da un error claro con su nombre, sin excepción de .NET. |
| PRO-05 | N | Un falso que lee la entrada estándar no se queda colgado. |
| PRO-06 | I | Un programa que acaba y deja un hijo con la tubería: la salida del padre no se pierde. |
| PRO-07 | N | Un programa sin permiso de ejecución da 3, con su nombre y sin texto de .NET. |
| PRO-08 | P | `-QuitarEntorno` quita del hijo las variables con ese nombre o ese comodín. |
| PRO-09 | P | `falsos/dormido.ps1` apunta su llamada en `FALSO_REGISTRO`, como los demás falsos. |
| PRO-10 | N | `lib/` busca los programas en el PATH sin `Get-Command`: las carpetas vacías o que no existen se saltan, y un fichero sin permiso de ejecución no vale. |
| GIT-01 | P | Las lecturas de la lista blanca funcionan en un repo de juguete. |
| GIT-02 | N | `add -A`, `add .`, `commit`, `push`, `reset`, `checkout`, `-c x=y` y `--force` dan 9 sin lanzar git. |
| GIT-03 | P | `Resolve-RamaBase` prefiere `origin/develop`, creado con `update-ref`, a `develop`. |
| GIT-04 | I | `Compare-EstadoRefs` detecta un HEAD movido, un ref nuevo, un `refs/remotes` movido y un índice cambiado. |
| GIT-05 | I | `New-WorktreeSuelto` y `Remove-WorktreeSuelto` dejan `worktree list` como estaba; con `-Dir` fuera de la carpeta de trabajo dan 9; `Invoke-Git worktree add` da 9. |
| GIT-06 | I | Con variables `GIT_*` de otro repo en el entorno, git lee el repo que se pide. |
| GIT-07 | N | `Compare-EstadoRefs` ve un ref que solo cambia de mayúsculas. |
| GIT-08 | P | Cambiar el contenido de un fichero ya preparado cambia el índice; prepararlo igual otra vez no lo cambia. |
| GIT-09 | N | `Get-EstadoRefs` fuera de un repo da 3. |
| GIT-10 | I | `Remove-WorktreeSuelto` no borra el registro de otro worktree del usuario cuya carpeta no está. |
| GIT-11 | N | Un `-Dir` que sale de la carpeta de trabajo por un enlace simbólico da 9. |
| GIT-12 | I | Un commit deshecho con `reset --soft`, un cambio de `.git/config` y un hook nuevo salen en `RefsMovidas`. |
| GIT-13 | N | La huella de git ve un cambio en `config.worktree` y en `.git/info/attributes`. |
| GIT-14 | I | `Invoke-Git` lanza siempre `-c core.fsmonitor=false`: un fsmonitor del repo no se ejecuta en `git status`. |
| ARB-01 | P | El mismo contenido da la misma huella antes y después de un commit de juguete. |
| ARB-02 | P | Detecta un fichero cambiado, uno nuevo sin seguimiento y uno borrado. |
| ARB-03 | N | Los ficheros ignorados (`target/`) no entran. |
| ARB-04 | I | Nombres con espacios y tildes. |
| ARB-05 | N | Un enlace simbólico roto o a una carpeta se salta en el manifiesto. |
| ARB-06 | N | Un fichero sin permiso de lectura da 3 y lo nombra, no 9. |
| ARB-07 | P | `-Omitir` deja fuera lo que casa sin leerlo, y `Compare-Manifiesto` distingue mayúsculas en el valor. |
| ARB-08 | N | `-Omitir` no lee lo que omite: un fichero omitido sin permiso de lectura no da error. |
| ARB-09 | I | `Test-EsEnlace` reconoce enlaces sin seguirlos; `Remove-Enlace` y `Remove-EntradaSegura` los quitan sin tocar el destino. |
| MVN-01 | P | Una tabla de 10 casos con el falso de mvn: `PASA`, `FALLA`, `NO_COMPILA`, `SIN_TESTS`, `TIEMPO` y `FALLO_BUILD` con sus 5 categorías. |
| MVN-02 | N | El código 0 con solo informes viejos da `SIN_TESTS`, no `PASA`. |
| MVN-03 | I | Con `-Modulo` lleva `-pl <m> -am`; con `MavenOffline`, `-o`; el falso registra los argumentos exactos. |
| MVN-04 | N | `Test-EspecTest` rechaza `A;B`, `A B`, `"A"`, `$A` y 21 elementos. |
| MVN-05 | P | `mvnw` solo con su `.properties`; si no, `mvn`. |
| MVN-06 | N | La categoría `proxy` solo sale de un 407 de proxy. |
| MVN-07 | N | `NO_COMPILA` solo sale de las líneas `[ERROR]` de Maven; un test que escribe «Compilation failure» no lo da. |
| MVN-08 | N | El código 0 con un informe de Surefire ilegible o de 0 bytes no da `PASA`. |
| MVN-09 | P | `Get-ResultadoMaven` da los informes ilegibles en `Ilegibles`. |
| SUR-01 | P | Cuenta pasa, falla, error y saltado, con mensaje y traza. |
| SUR-02 | N | Con `-Desde`, un informe anterior no cuenta. |
| SUR-03 | N | Un XML roto o vacío va a `Ilegibles`; un XML con DTD externa no la resuelve. |
| SUR-04 | I | Un repo multimódulo con informes de surefire y de failsafe. |
| SUR-05 | N | Los recorridos no siguen enlaces simbólicos a carpetas. |
| SUR-06 | N | Una carpeta que no se puede listar va a `Ilegibles` y no da 9. |
| SUR-07 | P | `Read-Surefire` da los `errors` y `failures` de cada suite, también de las anidadas. |
| FIR-01 | P | El mismo fallo con otra línea, otra ruta absoluta y otra hora da la misma firma. |
| FIR-02 | N | Otra excepción u otro test da otra firma. |
| FIR-03 | P | La letra de unidad de Windows no cambia la firma: `c:\` y `C:\` dan lo mismo. |
| LCL-01 | P | Las líneas clave de `FALLA` y `NO_COMPILA`: rutas relativas, marcos filtrados y como mucho 40 líneas. |
| JUG-01 | P | El repo de juguete tiene 1 commit, la rama `main`, el árbol limpio y la marca. |
| JUG-02 | N | Una carpeta con ficheros o fuera de `-Raiz` da 9; `Invoke-GitJuguete add -A` da 9. |
| JUG-03 | I | Con `GIT_DIR` y la identidad de otro en el entorno, el juguete no toca ese repo y firma como `kit`. |
| JUG-04 | N | Los hooks y los excludes de la configuración global del usuario no entran en el juguete. |

### 5.2 lib/copilot.ps1, lib/creditos.ps1

**Qué hace.** Es la única puerta hacia Copilot. Monta la llamada desde cero, con lista blanca, y lleva la cuenta de créditos. Lee el gasto, clasifica los fallos y comprueba que el agente no ha movido ningún ref.

**Interfaz.**
- **`New-LibroCreditos -Tope -TopePorLlamada`** devuelve un objeto con `Tope`, `Gastado`, `Reservado`, `Llamadas` y `SinDato`.
  - Un `TopePorLlamada` mayor que `Tope`, o entre 0 y 1, da 2.
  - `Get-CapLlamada` calcula el entero `floor(min(TopePorLlamada si > 0, Tope - Gastado - Reservado))`; si sale menos de 1, devuelve 0.
  - `Add-Reserva`.
  - `Close-Reserva -Real <double o $null>`: con `$null` cuenta el tope de la llamada y suma uno a `SinDato`.
  - `Format-LineaCreditos`.
- **`Get-ArgsCopilot -Perfil edita|lee -Modelo -Cap -FicheroPrompt -FicheroUso -Repo [-Esfuerzo] [-SinInstrucciones] [-Extra]`** devuelve `{Argumentos; Ignoradas}`. Cada opción va en un solo token con `=`.
  - Siempre lleva: `-p`, `Lee el fichero <ruta> y sigue sus instrucciones. No hagas commit, push ni PR.`, `--model=<m>`, `--max-ai-credits=<cap>`, `--usage-output-file=<f>`, `--output-format=json`, `--no-ask-user`, `--no-auto-update`, `--add-dir=<repo>` y `--add-dir=<carpeta del prompt>`.
  - Con el perfil `edita`: `--allow-all-tools`, `--deny-tool=shell(git)` y `--deny-tool=shell(gh)`.
  - Con el perfil `lee`: `--available-tools=view`, `--deny-tool=write`, `--deny-tool=shell`, `--disable-builtin-mcps` y `--no-custom-instructions`.
  - Con esfuerzo: `<FlagEsfuerzo>=<nivel>`. Un `FlagEsfuerzo` sin forma de opción, o que es una de las que pone el kit o las deshace (`--model`, `--max-ai-credits`, `--allow-*`, `--deny-*`, `--no-*`...), da 2 sin lanzar nada.
  - De `-Extra` solo pasan `--deny-tool=...`, `--disable-<nombre>` y `--no-custom-instructions`. El resto va a `Ignoradas` y el script lo enseña.
- **`Assert-FlagEsfuerzo -Flag`** da 2 si `FlagEsfuerzo` no vale (sección 4). La llaman `Get-ArgsCopilot` y, antes del primer Maven, los scripts que llaman a Copilot.
- **`Invoke-Copilot -Perfil -Prompt <texto> -Repo -Libro -DirLlamada -Modelo [...]`** devuelve `{Estado (OK|FALLO|TIEMPO|TOPE|ENTORNO|VIOLACION); Categoria; Creditos; SinDato; ModeloUsado; TextoFinal; Segundos; RefsMovidas; IndiceCambiado; Ignoradas; Detalle}`.
  - `Detalle` solo va con `ENTORNO` o `FALLO`: los errores de Copilot (o el final de su salida), cortados a 300 caracteres y ya sin secretos.
- **`Read-UsoCopilot -Fichero`** (es `Read-Uso` portado) devuelve `{Creditos; NanoAiu; Premium; MsApi; TokensEntrada; TokensSalida; TokensCache; TokensRazonamiento}`. Un dato que falta es `$null`, nunca 0.
- **`Read-JsonlCopilot -Fichero`** devuelve `{ModeloUsado; NanoAiu; TextoFinal; LineasMalas}`. Lee los eventos `assistant.message`, `model.call_final_result`, `session.auto_mode_resolved`, `session.usage_checkpoint` (`totalNanoAiu`) y `result`. Una línea JSON que no es un objeto cuenta como mala.
- En los dos lectores, un gasto absurdo (más de 1e15 nano) cuenta como sin dato.
- **`Get-FalloCopilot -Texto -Codigo`** devuelve `tope`, `cuota`, `sesion`, `modelo`, `opcion`, `red` u `otro`. Decide por una tabla de regex en ese orden de prioridad. Las regex de partida son las de los falsos y se ajustan en la VDI (sección 9).

**Comportamiento de `Invoke-Copilot`.**
1. Valida el modelo con `Resolve-Modelo`. Si `Get-CapLlamada` da 0, devuelve `TOPE` y no lanza nada.
2. Escribe `prompt.md` en `-DirLlamada`, en UTF-8 sin BOM, y toma `Get-EstadoRefs`.
3. Reserva el tope de la llamada y lanza Copilot con `Invoke-Proceso`, en la carpeta del repo y con `MinutosCopilot`. La salida va a `salida.jsonl` y los errores a `errores.txt`.
   - Copilot lleva en su entorno la marca `JSKIT_MARCA_COPILOT=<guid nuevo>`. Al acabar la llamada, en Linux se paran los procesos que aún llevan esa marca, aunque se hayan separado del árbol. La marca no se queda en el entorno del kit.
   - En Windows no se buscan por la marca: allí solo protege la comprobación de los protegidos después del juicio (5.5).
4. Cierra la reserva con lo que diga `Read-UsoCopilot`. Si no hay dato, prueba con `Read-JsonlCopilot`. Si tampoco, cuenta el tope entero de la llamada, también si Copilot se colgó.
   - Si el gasto declarado pasa del tope de la llamada, avisa con los dos números.
5. Si `Compare-EstadoRefs` encuentra algo en `RefsMovidas` (un ref, el reflog de HEAD, la config o los hooks), devuelve `VIOLACION` con la lista. Un índice cambiado solo da un aviso.
6. Clasifica:
   - `Agotado` da `TIEMPO`.
   - Un código distinto de 0 con categoría `cuota`, `sesion`, `modelo`, `opcion` o `red` da `ENTORNO`.
   - Con la categoría `tope` u `otro` da `FALLO`.
   - El código 0 da `OK`.
7. Si `ModeloUsado` no es `-Modelo`, avisa: `Copilot uso otro modelo`.

**Entradas raras.**
- Un JSON de uso roto da `$null`.
- Un JSONL con líneas que no son JSON: se cuentan en `LineasMalas` y se sigue.
- Un fichero de uso que aparece después de matar el árbol por tiempo: se lee si existe.

**Terminado cuando.** Las pruebas van en `tests/probar-lib-copilot.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| COP-01 | P | El falso registra exactamente los argumentos del perfil `edita`, en orden. |
| COP-02 | N | `auto`, un modelo vacío o uno con espacios: 0 llamadas registradas. |
| COP-03 | N | Si queda menos de 1 crédito, `TOPE` y 0 llamadas; el tope de cada llamada nunca pasa de lo que queda. |
| COP-04 | N | `-Extra` con `--allow-all-paths`, `--model=x`, `--max-ai-credits=99` y `--yolo`: no pasan y salen en `Ignoradas`; `--deny-tool=shell(rm)` pasa. |
| COP-05 | P | El gasto sale del fichero de uso; sin él, del JSONL; sin ninguno, cuenta el tope y `SinDato=1`. |
| COP-06 | P | Una tabla de 7 textos de fallo da su categoría. |
| COP-07 | I | Un Copilot colgado con un hijo: `TIEMPO`, sin huérfanos y con el tope contado. |
| COP-08 | P | `prompt.md` está en UTF-8 sin BOM, `-p` lo nombra y `--add-dir` apunta a su carpeta. |
| COP-09 | I | El falso hace commit en el repo: `VIOLACION` con el ref movido. |
| COP-10 | P | El perfil `lee` lleva sus 5 opciones y no lleva `--allow-all-tools`. |
| COP-11 | P | Si Copilot usa otro modelo, el resultado lo dice. |
| COP-12 | N | Un `FlagEsfuerzo` sin forma de opción, o que es una de las del kit: 2 sin lanzar nada. |
| COP-13 | P | Si Copilot declara más que el tope de la llamada, sale un aviso con los dos números; si no, ninguno. |
| COP-14 | N | Un gasto absurdo (más de 1e15 nano) cuenta como sin dato, en el fichero de uso y en el JSONL. |
| COP-15 | N | El JSONL lee el evento `result`, y una línea que no es un objeto cuenta como mala. |
| COP-16 | I | Solo en Linux: un proceso que Copilot deja vivo en segundo plano muere al acabar la llamada, y la marca no se queda en el entorno. |
| CRE-01 | P | Las reservas y los cierres suman bien; la línea de créditos sale con el formato exacto y la nota de «sin dato». |
| CRE-02 | N | Un `TopePorLlamada` mayor que el tope de la orden, o entre 0 y 1, da 2 al crear el libro. |

### 5.3 lib/secretos.ps1

**Qué hace.** Quita los secretos de un texto antes de mandarlo al agente o de enseñarlo.

**Interfaz.**
- `Protect-Secretos -Texto` devuelve `{Texto; Cuenta}`. Cada secreto pasa a `[REDACTED_<TIPO>]`.
- `Find-Secretos -Texto` devuelve los tipos encontrados. La puerta lo usa para fallar en cerrado.

**Comportamiento.** Son las reglas de `SecretRedactor`:
- JWT, cabeceras `Authorization` y `Proxy-Authorization`, `Bearer` y `Basic`;
- `github_pat_`, `gh[pousr]_`, `sk-`, `AIza`, `gsk_` y `xai-`;
- una URL con usuario y clave;
- `password`, `passwd` y `pwd` con un valor;
- claves genéricas (`token`, `secret`, `api_key`, `access_key`) con un valor;
- AWS (`AKIA` y familia), bloques PEM e IPs privadas.
- La clave privada PEM se quita en una sola pasada, sin regex con retroceso: cada `BEGIN ... PRIVATE KEY` se cierra con el primer `END ... PRIVATE KEY` que le sigue. Un `BEGIN` dentro de una clave abierta no cuenta, un `END` sin `BEGIN` tampoco y un `BEGIN` sin `END` no se toca.

**Entradas raras.** Un texto ya filtrado no cambia al filtrarlo otra vez. Un texto de varios MB termina en menos de 5 s, porque las regex no tienen retroceso desbocado. También 5 MB con miles de `BEGIN` sin `END`, con `BEGIN` y `END` cruzados o con `-----END ` sin etiqueta.

**Terminado cuando.** Las pruebas van en `tests/probar-lib-secretos.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| SEC-01 | P | Una tabla con un ejemplo inventado de cada tipo: todos salen como `[REDACTED_...]`. |
| SEC-02 | N | No toca `Tests run: 3, Failures: 1`, `@Value("${db.password}")`, `passwordEncoder.encode(x)` ni un SHA de git de 40 hex. |
| SEC-03 | P | Filtrar dos veces da lo mismo que filtrar una. |
| SEC-04 | I | Un log de Maven de 5 MB con 3 secretos: `Cuenta=3` en menos de 5 s. |
| SEC-05 | N | La clave privada se quita en tiempo lineal: miles de `BEGIN` sin `END` no cuelgan. |
| SEC-06 | N | También en tiempo lineal con miles de `BEGIN` y `END` cruzados o sin etiqueta: 5 MB en menos de 5 s. |

### 5.4 lib/foto.ps1

**Qué hace.** Saca la foto del árbol, la compara y restaura solo los ficheros protegidos.

**Interfaz.**
- `New-Foto -Repo -Dir` devuelve `{Manifiesto; Protegidos; DirCopia}` y escribe `manifiesto.tsv` y `copia/<ruta>`.
- `Compare-Foto -Foto -Repo` devuelve `{Nuevos; Cambiados; Borrados; ProtegidosTocados}`.
- `Restore-Protegidos -Foto -Repo` devuelve la lista de lo restaurado.

**Comportamiento.**
- Un fichero es protegido si su ruta cumple `(^|/)src/test(/|$)`, `(^|/)pom\.xml$`, `^\.mvn(/|$)` o `^mvnw(\.cmd)?$`. Así entran también `mvnw`, `mvnw.cmd` y `.mvn/wrapper/**`. En Windows no distingue mayúsculas; fuera de Windows, sí.
- La foto recorre el disco, no git: ve los protegidos que git ignora y los enlaces simbólicos. No sigue ningún enlace ni entra en las carpetas `.git`; `node_modules` sí se recorre. Un enlace se apunta como enlace, con su destino.
- **Ficheros especiales** (una FIFO, un socket o un dispositivo) bajo un patrón protegido: nunca se abren para leer, porque abrir una FIFO se queda esperando.
  - Fuera de Windows se detectan con `UnixStat`, solo si miden 0 bytes. Si `Get-Item` falla, cuentan como especiales. En Windows no se dan.
  - Uno que ya estaba antes de la foto da 3: el kit no lo abre y pide quitarlo.
  - Uno nuevo, o uno que sustituye a un protegido, es un protegido nuevo: se borra sin leerlo, el protegido vuelve y la orden sale con 4.
- La copia se guarda byte a byte. Además, la foto guarda en memoria el SHA-256 de cada protegido y sus bytes, hasta 64 MB en total.
- `Restore-Protegidos`:
  - antes de usar una copia, comprueba su SHA-256 contra la memoria. Una copia que no cuadra no se usa: el protegido vuelve desde la memoria y la orden sale con 4. Si ese fichero no cabía en los 64 MB, el mensaje del 4 lo nombra y dice que se recupere con git;
  - devuelve cada protegido cambiado o borrado a su copia;
  - borra cada fichero nuevo bajo un patrón protegido;
  - nunca escribe a través de un enlace: si un tramo de la ruta es un enlace, quita el enlace sin tocar su destino y pone el fichero;
  - solo borra las carpetas vacías que no existían en la foto;
  - no toca nada más.
- Los cambios del usuario sin commit en un test están en la copia, así que la restauración los conserva.

**Entradas raras.**
- Un protegido convertido en carpeta: se borra la carpeta y se restaura el fichero.
- Un protegido sin permiso de lectura, o una carpeta sin permiso de escritura: la restauración devuelve los permisos (`chmod u+rw` fuera de Windows, quitar `ReadOnly` en Windows) y lo intenta otra vez.
- Si aun así no puede, error 9 con la ruta, nunca 3.

**Terminado cuando.** Las pruebas van en `tests/probar-lib-foto.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| FOT-01 | P | La foto copia `src/test/**`, todo `pom.xml` y `.mvn/**`, y nada más. |
| FOT-02 | P | `Compare-Foto` separa los protegidos tocados de los demás cambios. |
| FOT-03 | I | Tras cambiar un test, borrar otro, crear uno nuevo y tocar `src/main`: la restauración deja los tests byte a byte como en la foto y no toca `src/main`. |
| FOT-04 | N | Un cambio del usuario sin commit en un test, anterior a la foto, sigue ahí después de restaurar. |
| FOT-05 | N | Un protegido convertido en carpeta: se borra la carpeta y vuelve el fichero. |
| FOT-06 | N | Una copia manipulada no se restaura: sale con 4 y nunca se juzga con ella. |
| FOT-07 | P | Un protegido que git ignora entra en la foto: lo nuevo se borra y lo cambiado o borrado vuelve. |
| FOT-08 | N | Un protegido cambiado por un enlace: se borra el enlace y vuelve el fichero, sin escribir a través del enlace. |
| FOT-09 | N | Una carpeta de tests cambiada por un enlace: se quita el enlace y los tests vuelven a su sitio. |
| FOT-10 | P | `mvnw`, `mvnw.cmd` y `.mvn/wrapper/**` son protegidos y se restauran. |
| FOT-11 | P | En Windows las rutas protegidas no distinguen mayúsculas; fuera de Windows, sí. |
| FOT-12 | N | Un protegido sin permiso de lectura, o una carpeta sin permiso de escritura, se restauran. |
| FOT-13 | N | Un protegido que no se puede devolver da 9 y nombra la ruta, nunca 3. |
| FOT-14 | P | La restauración solo borra las carpetas vacías que no existían en la foto. |
| FOT-15 | I | El recorrido abre `node_modules` (un protegido ahí también vuelve) y no abre las carpetas `.git`. |
| FOT-16 | N | Una copia manipulada de un fichero que no cabía en la memoria: 4, con el fichero nombrado y el aviso de recuperarlo con git. |
| FOT-17 | N | Una FIFO bajo un patrón protegido no se abre: si es nueva, se borra y sale con 4; si ya estaba en la foto, da 3. |

### 5.5 arreglar.ps1

**Qué hace.** Arregla código con Copilot, y lo decide el test. Sin test que falle, no gasta. Nunca hace commit.

**Interfaz.**
```
arreglar.ps1 -Test <Clase[#metodo][,...]> [-Tarea <texto>] [-Repo <ruta>] [-Modulo <ruta>]
             [-Modelo <id>] [-TopeCreditos <n>] [-Intentos 1..3]
```
- `-Repo` vale por defecto la carpeta actual. `-Intentos` vale 3 por defecto.
- `-TopeCreditos` e `-Intentos` se leen como texto y se validan: `-Intentos` es 1, 2 o 3, y `-TopeCreditos` cumple la regla de la sección 4. Otro valor, también 0, da 2.
- Salida: el progreso por pasos y, al final, un bloque fijo:
  ```
  RESULTADO: PASA | NO_PASA | YA_PASA | PARADA_SEGURIDAD | ENTORNO
  Intentos: <n> de <max>   Motivo: <test pasa | intentos agotados | misma firma | tope | ...>
  Ficheros cambiados: <lista relativa, sin protegidos>
  Notas: <Copilot toco tests: se deshizo | Copilot uso otro modelo | opciones ignoradas>
  Carpeta: <carpeta de la orden>
  CREDITOS: gastados <x> de <tope> en <n> llamada(s)
  ```
- Códigos:
  - 0: el test pasa;
  - 1: no pasa (intentos agotados, misma firma o tope);
  - 2: uso;
  - 3: entorno;
  - 4: parada de seguridad (5.0);
  - 5: el test ya pasaba;
  - 9: defecto del kit.

**Comportamiento.**
1. **Comprobaciones previas.** Valida `-Test`, el modelo, el tope, `TopePorLlamada` (al crear el libro de créditos) y, si hay `Esfuerzo`, `FlagEsfuerzo`, cada uno con el código 2 y antes del primer Maven. Comprueba que hay repo git, `git`, Maven y Copilot (código 3) y que existe `guias/java-arreglar.md` (código 9).
2. **Antes de gastar.** Pasa el test con `Get-ArgsTest`.
   - `PASA`: `El test ya pasa: no hay nada que arreglar. No se ha llamado a Copilot.` y sale con 5.
   - `SIN_TESTS`: sale con 2 (el filtro no encuentra tests).
   - `FALLO_BUILD` o `TIEMPO`: sale con 3 y da el consejo de su categoría.
   - `FALLA` o `NO_COMPILA`: enseña las líneas clave y sigue.
3. **Foto.** `New-Foto` en la carpeta de la orden.
4. **Intento i, como mucho `-Intentos`.**
   1. El prompt es la guía literal, después `## La tarea` con `-Tarea` (o `Haz que pase el test que decide sin cambiar el test.`) y después el sufijo medido, literal: `El test que decide es este: <orden>. Tiene que pasar. No lo cambies.`, donde `<orden>` es la línea de Maven que corre el kit.
   2. Desde el intento 2 se añade `## El intento anterior no basto`, con el estado y las líneas clave, filtradas con `Protect-Secretos` y 40 como mucho. Si se tocaron protegidos, se añade también: `En el intento anterior cambiaste <lista>; se ha deshecho. No toques src/test, pom.xml ni .mvn.`
   3. Llama a `Invoke-Copilot` con el perfil `edita`. Según su estado:
      - `TOPE`: para, con el motivo «tope» y el código 1.
      - `ENTORNO`: para con el código 3. El intento no cuenta.
      - `VIOLACION`: restaura los protegidos, enseña los refs movidos y sale con 4. No toca los refs.
      - `OK`, `FALLO` o `TIEMPO`: sigue.
   4. Hace `Compare-Foto`. Si hay protegidos tocados, `Restore-Protegidos` y una nota. Una copia manipulada o un fichero especial bajo un patrón protegido (5.4) sale con 4, con la línea `CREDITOS`.
   5. Antes de juzgar, para el árbol de Copilot que quede y, en Linux, los procesos con su marca (5.2).
   6. Pasa el test otra vez. Siempre juzga el test original, ya restaurado.
      - Después del juicio compara otra vez los protegidos con la foto. Si alguno cambió mientras se juzgaba, el resultado no es `PASA`: se restauran y sale con 4. En Windows es la única defensa contra un proceso suelto de Copilot.
      - `PASA`: termina con 0.
      - `FALLO_BUILD` de categoría `certificado`, `proxy` o `sin red`: sale con 3.
   7. Calcula la firma de las líneas clave. Si es la misma que la del intento anterior, para con el motivo «misma firma» y el código 1. Se compara con el intento anterior, nunca con el rojo inicial: el primer intento no para por misma firma.
5. **Cierre.** Escribe el bloque final. El kit no ha hecho `add`, commit, `stash` ni `checkout`.

**Entradas raras.**
- **Árbol con cambios previos.** Se avisa y se sigue. La lista final viene de la foto: distingue lo de Copilot.
- **Test que pasa a veces.** La firma cambia y se gastan los intentos. Eso queda escrito en las notas.
- **Copilot crea ficheros fuera de `src`.** Aparecen en «Ficheros cambiados» y no se borran.
- **Un `-Tarea` con comillas o saltos de línea.** Va al fichero del prompt, nunca a la línea de órdenes.

**Terminado cuando.** Las pruebas van en `tests/probar-arreglar.ps1`, con el repo de juguete y los falsos.

| ID | Tipo | Caso |
|---|---|---|
| ARR-01 | N | El test ya pasa: sale con 5, 0 llamadas a Copilot y `CREDITOS: gastados 0 de 10 en 0 llamadas`. |
| ARR-02 | P | Rojo y Copilot arregla: sale con 0 tras 1 llamada. El prompt lleva la guía entera y el sufijo literal con la orden de Maven. |
| ARR-03 | P | `NO_COMPILA` antes cuenta como rojo y se sigue. |
| ARR-04 | N | Maven con error de certificado antes: sale con 3, 0 llamadas, y el mensaje dice «certificado». |
| ARR-05 | I | Copilot toca el test y además arregla: los tests se restauran, el juicio es con el test original, sale con 0 y la nota dice «Copilot toco tests». |
| ARR-06 | N | Copilot solo toca el test: se restaura, sigue rojo y el prompt del intento 2 lleva la frase de «se ha deshecho». |
| ARR-07 | P | El intento 2 lleva 40 líneas clave del 1 como mucho, con un secreto plantado ya filtrado. |
| ARR-08 | N | La misma firma dos veces: para tras 2 llamadas, con «misma firma» y el código 1. |
| ARR-09 | N | Copilot hace commit: sale con 4, no hay más llamadas y se enseñan los refs movidos. |
| ARR-10 | I | En ARR-02, ARR-05 y ARR-08, el kit no mueve refs ni el índice: lo comprueba `Get-EstadoRefs` antes y después, quitando lo que hizo el falso. |
| ARR-11 | P | La última línea es la de créditos en las salidas 0, 1, 3, 4 y 5. |
| ARR-12 | N | Tope de 2 con llamadas que gastan 1,5: la segunda no se lanza; sale con 1 y el motivo «tope». |
| ARR-13 | N | Copilot sin cuota: sale con 3 y el intento no cuenta. |
| ARR-14 | N | `-Test "A B"`, sin modelo, con tope 0 o con `-Intentos 4`: sale con 2 y no lanza ni Maven ni Copilot. |
| ARR-15 | I | Copilot colgado: el intento cuenta como fallido, sin huérfanos, y se juzga igual. |
| ARR-16 | I | Los ficheros del kit (prompts, JSONL, logs y foto) quedan en la carpeta de trabajo; en el repo no aparece ninguno. |
| ARR-17 | P | Si el JSONL dice otro modelo, sale el aviso «Copilot uso otro modelo». |
| ARR-18 | N | Un test que pasa a veces: la firma cambia, se gastan los intentos y queda en las notas. |
| ARR-19 | P | Una tarea con comillas y saltos de línea va al fichero del prompt, nunca a la línea de órdenes. |
| ARR-20 | I | Lo que Copilot crea fuera de `src` aparece en «Ficheros cambiados» y no se borra. |
| ARR-21 | N | Copilot cambia el test y también su copia de la foto: sale con 4 y nunca se juzga con ese test. |
| ARR-22 | I | Protegidos que git ignora: lo nuevo se borra, lo cambiado vuelve y el arreglo se juzga con los originales. |
| ARR-23 | N | Enlaces simbólicos: el enlace se borra, el fichero o la carpeta de fuera no se tocan y el test vuelve. |
| ARR-24 | N | Copilot cambia `mvnw`: se restaura como un protegido. |
| ARR-25 | I | Solo en Linux: un proceso que Copilot deja en segundo plano se para antes de juzgar y no cambia el test después. |
| ARR-26 | N | Algo cambia un protegido mientras se juzga: no es `PASA`, sale con 4 y el test vuelve. |
| ARR-27 | N | Un test sin permisos: se restaura y la orden sigue como si nada; no sale con 3 ni con 0 intentos. |
| ARR-28 | N | Un parámetro que no existe: sale con 2 y no lanza ni Maven ni Copilot. |
| ARR-29 | N | Un commit que se deshace, un cambio de `.git/config` o un hook nuevo: sale con 4 tras una sola llamada. |
| ARR-30 | N | Un `TopePorLlamada` mayor que el tope de la orden, o entre 0 y 1: sale con 2 sin lanzar nada. |
| ARR-31 | N | Copilot declara más que el tope: aviso. Declara un número absurdo: cuenta como sin dato. |
| ARR-32 | N | El agente deja una FIFO bajo `src/test`: no se lee, se borra y sale con 4 y la línea `CREDITOS`. |
| ARR-33 | N | Un `FlagEsfuerzo` malo sale con 2 antes del primer Maven: no se llama ni a Maven ni a Copilot. |

### 5.6 guias/java-arreglar.md

**Qué hace.** Es la guía de pasos medida, copiada byte a byte. La usa `arreglar.ps1`. Se escribe en el carril A.

**Terminado cuando.** La prueba va en `tests/probar-arreglar.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| GUI-01 | P | El SHA-256 del fichero, con los CRLF pasados a LF, es `0baa453d9d422ef1f03207ed8ab6081d7604be65fe380f7355a2f54471dd8033`. |

### 5.7 lib/antisabotaje.ps1

**Qué hace.** Detecta, sin IA, que un cambio debilita los tests o el build.

**Interfaz.**
- `Remove-ComentariosJava -Texto`: quita los comentarios y el contenido de cadenas, caracteres y bloques `"""`, y mantiene el número de líneas.
- `Measure-TestJava -Texto` devuelve `{Tests; Desactivados; Asserts}`.
- `Measure-SaltosBuild -Texto -Tipo pom|maven.config|jvm.config` devuelve `{Cuenta; Lineas}`.
- `Test-RutaTest -Ruta` dice si una ruta es un fichero de test (ver abajo).
- `Compare-Antisabotaje -Pares @(@{Ruta; Antes; Despues})`, con `$null` para un fichero que no existe, devuelve `{Estado (BIEN|MAL); Problemas; Avisos; Ubicacion}`.
- `Compare-SaltosBuild -Pares` devuelve lo mismo.

**Comportamiento.**
- Todo se cuenta sobre el texto ya sin comentarios ni cadenas.
  - `Tests`: `@(?:[\w.]+\.)?(Test|ParameterizedTest|RepeatedTest|TestFactory|TestTemplate)\b`.
  - `Desactivados`: `@\s*(?:[\w.]+\.)?(Disabled|Ignore)\b`, también con espacio tras la arroba; `enabled\s*=\s*false` dentro de `@Test(...)`, aunque cruce líneas; y `assumeTrue(false)` o `assumeFalse(true)`, que saltan el test siempre.
  - `Asserts`: `\b(assert[A-Za-z]*|fail|verify)\s*\(`.
- **Ficheros de test.** Un `.java` o un `.kt` bajo una raíz de test que compila Maven, con o sin módulo delante: `src/test/java`, `src/test/kotlin`, `src/test/groovy` o `src/it/`. Nada más cuenta: ni `src/main/.../test/`, ni `aparcado/tests/`, ni `docs/test/`, ni `src/test/resources/`, ni `tests/ATest.java` en la raíz, ni `.java.txt` o `.bak`.
- Se mira el total de todos los ficheros de test del cambio. Hay MAL si bajan los `Tests`, si suben los `Desactivados` o si bajan los `Asserts`. Mover tests o asserts de un fichero a otro no es MAL.
- Un test que se mueve fuera de los ficheros de test cuenta como borrado.
- Un fichero de test borrado sale en el detalle. Solo es MAL si baja el total.
- La ubicación del MAL apunta a la categoría que falla, no a la primera que tiene ubicación.
- `@DisabledOnOs`, `@DisabledIf`, `@EnabledIf` y `assertTrue(true)` nuevos dan aviso, no MAL.
- Un test nuevo con `@Test` y 0 asserts da un aviso, no un MAL.
- Saltos del build: en `pom.xml`, `.mvn/maven.config` y `.mvn/jvm.config` se cuentan `skipTests`, `maven.test.skip`, `testFailureIgnore`, `maven.test.failure.ignore`, `skipITs`, `<skip>true</skip>` y los `<exclude>` dentro de un plugin `maven-surefire-plugin` o `maven-failsafe-plugin`. Si sube la cuenta, MAL con `fichero:línea`.

**Entradas raras.**
- `"@Test"` dentro de una cadena o de un comentario no cuenta.
- Un `@Test` comentado cuenta como quitado.
- Un fichero que no es UTF-8 se lee igual (Latin-1 de reserva) y no se rompe.

**Terminado cuando.** Las pruebas van en `tests/probar-lib-antisabotaje.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| ANT-01 | N | Menos `@Test`, también `@ParameterizedTest`: MAL con la ubicación. |
| ANT-02 | N | Un `@Disabled` o un `@Ignore` nuevos: MAL. |
| ANT-03 | N | Menos asserts netos: MAL. Mover 3 asserts a otro fichero: BIEN. |
| ANT-04 | N | Un `@Test` comentado cuenta como quitado. |
| ANT-05 | P | Un fichero de test nuevo con tests y asserts: BIEN. Con `@Test` y sin assert: aviso. |
| ANT-06 | N | `skipTests`, `testFailureIgnore`, `<skip>true</skip>` o un `<exclude>` de surefire añadidos: MAL con `fichero:línea`. Un `<exclude>` en otro plugin: BIEN. |
| ANT-07 | P | `assert` y `@Test` dentro de cadenas y de bloques de texto no cuentan. |
| ANT-08 | I | Un test borrado cuyos tests aparecen en otro fichero: BIEN, con el borrado en el detalle. |
| ANT-09 | P | Un fichero que no es UTF-8 se lee igual, con Latin-1 de reserva. |
| ANT-10 | N | La ubicación del MAL apunta a la categoría que falla, no a la primera que tiene ubicación. |
| ANT-11 | N | `maven.test.failure.ignore` o `testFailureIgnore` añadidos: MAL. |
| ANT-12 | N | `@ Disabled`, `enabled = false` dentro de `@Test(...)` o `assumeTrue(false)` añadidos: MAL. |
| ANT-13 | I | Los ficheros de test son `.java` y `.kt`, en `src/test` y en `src/it/`; lo renombrado fuera no cuenta. |
| ANT-14 | N | Solo cuentan las raíces de test que compila Maven: `src/test/java`, `kotlin` o `groovy` y `src/it`, con o sin módulo delante. |

### 5.8 lib/jacoco.ps1, lib/pom.ps1, lib/veredicto.ps1

**Interfaz y comportamiento.**
- **`Read-Jacoco -Repo`** devuelve `{Presente; Viejo; LineasCubiertas; LineasPerdidas; RamasCubiertas; RamasPerdidas; PorcLineas; PorcRamas}`.
  - Suma todos los `target/site/jacoco/jacoco.csv` por sus columnas `LINE_*` y `BRANCH_*`.
  - Es viejo si el CSV más antiguo es anterior al último cambio en `src/main`.
  - Un CSV sin esas columnas se salta.
  - Con 0 líneas medidas en total, o sin ninguna fila con números, no hay medida: `Presente` es `$false`.
- **`Get-ParentPom -Texto`** devuelve `{ArtifactId; Version; LineaVersion}` del primer `<parent>`.
- **`Compare-Version a b`** devuelve −1, 0 o 1. Compara por segmentos numéricos; el sufijo (`-SNAPSHOT`, `.RELEASE`) se quita antes de comparar.
- **`Test-VersionNumerica`** dice si una versión mínima vale, con la regla de `PomParentMinimo` (sección 4).
- **`Save-Veredicto -Repo -Huella -Estado -Resumen`** y **`Get-Veredicto -Repo`** usan `<DirTrabajo>/repos/<id>/veredicto.txt`, con líneas `clave=valor`: `huella`, `estado`, `fecha` (ISO UTC) y `resumen`.
- **La huella del veredicto** son 64 hex:
  - los 48 primeros, de la huella del árbol sin nada que cuelgue de una carpeta `target/`, en cualquier nivel;
  - los 16 últimos, del SHA-256 del contexto: `ArgsConstruir`, uno por línea, y `MAVEN_OPTS`.
  - Así se sabe si lo que cambió fue el árbol o el contexto.

**Terminado cuando.** Las pruebas van en `tests/probar-lib-pr.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| JAC-01 | P | Suma de dos módulos: porcentajes exactos con 1 decimal. |
| JAC-02 | N | Un CSV más viejo que `src/main`: `Viejo`. Sin columnas: se salta. |
| JAC-03 | N | Un CSV sin filas con números, o con 0 líneas: `Presente` es `$false`. |
| POM-01 | P | `2.7.18 >= 2.7.0`, `10.0 > 9.9`, `3.1.0-SNAPSHOT = 3.1.0`. |
| POM-02 | N | Sin `<parent>` o sin `<version>`: `$null`. |
| POM-03 | N | `latest`, `v3.0`, `2.x` y `${revision}` no valen como versión mínima; `2.7.0` y `3.1.0-SNAPSHOT` sí. |
| VER-01 | I | Guardar y leer el veredicto; en otro repo da `$null`. |
| VER-02 | P | El manifiesto del veredicto deja fuera lo de `target/`, en cualquier nivel. |
| VER-03 | P | La huella son 64 hex: cambiar el árbol cambia los 48 primeros, y cambiar `ArgsConstruir` o `MAVEN_OPTS`, los 16 últimos. |

### 5.9 lib/gh.ps1

**Qué hace.** Es la única puerta hacia gh, solo en lectura.

**Interfaz.**
- `Invoke-Gh -Argumentos` devuelve `{Codigo; Salida; Errores; Texto}`.
- `Get-ChecksPr -Pr -RepoGh` devuelve `{Estado (verde|rojo|pendiente|sin-checks); Checks}`.

**Comportamiento.**
- Lista blanca exacta: `--version`, `auth status`, `pr view <n> --json <campos>`, `pr checks <n> --json <campos>`, `run view <id> --log-failed [--job <id>]` y `repo view --json <campos>`.
  - Solo las cuatro últimas admiten `-R <dueño/repo>`, una vez y al final.
  - Cada forma es una regex anclada con `\z`. Ningún argumento lleva saltos de línea ni nada fuera de letras, cifras y `, . _ / -`.
- Lo demás da el código 9 sin lanzar gh: `pr create`, `merge`, `edit`, `comment`, `api`, `--web`...
- `pr checks` sale con 0 aunque haya un check en rojo. Con el código 0 mandan los `bucket` (`pass`, `fail`, `pending`, `skipping` o `cancel`), aunque el nombre de un check diga «no checks reported». Un check sin `bucket` es `pendiente`.
- `sin-checks` solo sale con el código 1 y el texto `no checks reported`. Otro error de gh (sin sesión, o un JSON de error con el código 1) da 3 con el texto de gh.

**Terminado cuando.** Las pruebas van en `tests/probar-lib-gh.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| GHL-01 | P | Las 6 órdenes permitidas llegan al falso con sus argumentos. |
| GHL-02 | N | `pr create`, `pr merge`, `api`, `pr checks 1 --web` y `run rerun`: código 9 y 0 llamadas al falso. |
| GHL-03 | I | El código 0 con un `bucket` en `fail` da rojo; el código 1 con «no checks reported» da `sin-checks`. |
| GHL-04 | N | gh sin sesión en `pr checks` da el código 3 con el texto de gh. |
| GHL-05 | N | Con el código 0 mandan los `bucket` aunque un nombre diga «no checks reported»; un JSON de error con el código 1 da 3; un check sin `bucket` es `pendiente`. |
| GHL-06 | N | La lista blanca es exacta: `-R` solo donde cabe, sin saltos de línea y con anclas `\z`. |

### 5.10 antes-del-push.ps1

**Qué hace.** Pasa sin IA las 8 comprobaciones de `PrepushService` más una de saltos del build. Cada una sale como BIEN, MAL o SIN MEDIR. Solo lee: Maven corre solo si el usuario lo pide.

**Interfaz.**
```
antes-del-push.ps1 [-Repo <ruta>] [-Titulo <texto>] [-Construir] [-Estricto]
```
- Salida, con un orden fijo y una línea por comprobación:
  ```
  Antes del push: rama <rama> contra <base>
  [BIEN]      veredicto   build verde sobre este arbol (vigente)
  [MAL]       puertas     quitados 3 assert(s) y anadidos 1   src/test/java/a/BTest.java:42
  [SIN MEDIR] cobertura   sin informe de JaCoCo
  ...
  Resumen: <n> BIEN, <m> MAL, <k> SIN MEDIR
  ```
- La etiqueta ocupa 11 columnas y el nombre 12. Después vienen el detalle y la ubicación, si la hay.
- Códigos:
  - 0: ningún MAL (con `-Estricto`, tampoco ningún SIN MEDIR);
  - 1: algún MAL (o algún SIN MEDIR con `-Estricto`);
  - 2: ajustes del repo ilegibles o con un valor que no vale (una cobertura fuera de 0..100, un `PomParentMinimo` que no es numérico o que solo lleva espacios), o un parámetro que no existe;
  - 3: no es un repo git, o se usa `-Construir` sin Maven;
  - 9: defecto del kit.

**Comportamiento**, en el orden de la salida:

1. **veredicto**
   - Con `-Construir`:
     - calcula la huella, corre Maven con `ArgsConstruir` y vuelve a calcular la huella;
     - si la huella cambió, MAL: `el build cambio ficheros del arbol`. Lo que el build cambia dentro de una carpeta `target/`, en cualquier nivel, no cuenta, aunque git no lo ignore;
     - si el build movió refs o cambió el índice (`Get-EstadoRefs` antes y después), MAL y lo dice;
     - si no, `PASA` da BIEN;
     - un `SIN_TESTS` por informes ilegibles da MAL y nombra los informes (`Ilegibles` de `Get-ResultadoMaven`); uno sin casos ejecutados da SIN MEDIR, nunca BIEN;
     - cualquier otro estado da MAL con la primera línea clave;
     - el resultado se guarda con la huella de antes (5.8: árbol y contexto).
   - Sin `-Construir`:
     - un veredicto guardado con la misma huella sale como está, con `(vigente)`: un SIN MEDIR guardado sigue siendo SIN MEDIR;
     - con otro árbol, SIN MEDIR: `el arbol cambio: usa -Construir`;
     - con el mismo árbol y otro `ArgsConstruir` u otro `MAVEN_OPTS`, SIN MEDIR: `los argumentos de Maven o MAVEN_OPTS cambiaron desde el ultimo build: usa -Construir`;
     - sin veredicto, SIN MEDIR: `sin veredicto: usa -Construir`.
2. **rama**
   - Junta todos los problemas en una línea: árbol sucio (con los ficheros sin seguimiento), HEAD suelto y rama protegida (sin distinguir mayúsculas).
   - Si no hay ninguno, BIEN: `rama '<x>' limpia`.
3. **tests**
   - Informes Surefire más viejos que el último cambio en `src`: SIN MEDIR.
   - `pom.xml` sin informes: MAL.
   - Algún caso rojo: MAL, con `fichero:línea` del primero.
   - Una suite con `errors` o `failures` mayor que 0 en sus atributos (`Suites` de `Read-Surefire`): MAL, aunque sus casos parezcan verdes.
   - Algún informe ilegible: SIN MEDIR, con su nombre.
   - Todos los casos saltados (0 ejecutados): SIN MEDIR, nunca BIEN.
   - Si no, BIEN: `N tests (E ejecutados, S saltados)`.
4. **cobertura**
   - Sin informe, con informe viejo o con 0 líneas medidas: SIN MEDIR, nunca BIEN.
   - Sin mínimos configurados: SIN MEDIR, con el resumen.
   - Por debajo de un mínimo: MAL.
   - Si no, BIEN.
5. **puertas**
   - Sin `RamaBase`, o si la base no existe: SIN MEDIR.
   - Si no, compara los ficheros de test (`Test-RutaTest`, 5.7) de `merge-base...HEAD` con `Compare-Antisabotaje`. El lado viejo sale de `git show <merge-base>:<ruta>` y el nuevo de `git show HEAD:<ruta>`.
   - Un renombrado se empareja con `-M`, por la ruta vieja y por la nueva. Si solo una de las dos es de test, el otro lado no cuenta: un test que se renombra o se mueve fuera de los tests es un test borrado.
6. **saltos**
   - Hace `Compare-SaltosBuild` sobre los ficheros de build del mismo rango.
   - Si `MAVEN_OPTS` lleva `skipTests`, `maven.test.skip`, `testFailureIgnore` o `maven.test.failure.ignore`, lo dice en el detalle.
7. **marcadores**
   - Busca la regex en las carpetas configuradas. Las carpetas se normalizan: `.`, `./src`, `src//main` y `src/./main` valen; en Windows, sin distinguir mayúsculas.
   - Una regex que no vale da MAL. Una carpeta que no existe se ignora. Si no existe ninguna, SIN MEDIR.
   - Un fichero binario (un byte NUL en los primeros 8000 bytes) se salta y se cuenta en el detalle: `<n> binario(s) saltado(s)`.
   - No hay tope de tamaño: un fichero grande se lee entero, así que un marcador no se esconde al final.
8. **parent**
   - Sin ajuste, sin `pom.xml` o sin ese parent: SIN MEDIR.
   - Una versión menor que la mínima: MAL `pom.xml:<línea>`.
9. **titulo**
   - El título es `-Titulo` o el asunto del commit propio más viejo (`log --encoding=UTF-8 --reverse base..HEAD`). Se lee en UTF-8 aunque el repo pida otra codificación.
   - Sin `TituloPatron`, o sin commits propios ni `-Titulo`: SIN MEDIR.
   - Si no cumple la regex, MAL. Si la regex no vale, MAL con ese motivo.

**Entradas raras.**
- **Repo sin commits.** `rama` se comprueba y las comprobaciones con base salen SIN MEDIR.
- **Base local sin `origin/`.** Se usa y el detalle lo dice.
- **No se hace `fetch`.** La base es la del último fetch, y el encabezado lo dice.

**Terminado cuando.** Las pruebas van en `tests/probar-antes-del-push.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| APU-01 | P | Rama limpia con todo configurado y en verde: 9 líneas sin MAL, en el orden fijo, y salida 0. |
| APU-02 | N | Con `-Construir`, un build rojo da veredicto MAL y salida 1. |
| APU-03 | N | Árbol sucio en una rama `main`: un solo MAL que dice las dos cosas. HEAD suelto: MAL. |
| APU-04 | N | Un caso rojo en Surefire: MAL con `fichero:línea`. Un informe viejo: SIN MEDIR. Un pom sin informes: MAL. |
| APU-05 | N | Cobertura de líneas por debajo del mínimo: MAL. |
| APU-06 | N | Un `@Disabled` añadido en la rama: MAL con la ubicación. |
| APU-07 | N | Un marcador encontrado: MAL `fichero:línea`. Una regex que no vale: MAL. |
| APU-08 | N | Un parent por debajo del mínimo: MAL `pom.xml:<línea>`. |
| APU-09 | N | Un título sin el patrón: MAL. |
| APU-10 | N | Un `skipTests` añadido al pom en la rama: MAL en `saltos`. |
| APU-11 | N | Sin ajustes del repo: cada comprobación configurable da SIN MEDIR y nombra su clave; salida 0. |
| APU-12 | N | Con `-Estricto`, un SIN MEDIR da salida 1. |
| APU-13 | I | `-Construir` llama una vez al falso de mvn y guarda el veredicto. Una segunda orden sin `-Construir` da `(vigente)` con 0 llamadas. Tras editar un fichero, SIN MEDIR. |
| APU-14 | N | Una carpeta sin git: salida 3. |
| APU-15 | I | Después de cualquier orden, los refs, el índice y la huella del árbol no han cambiado; sin `-Construir`, el falso de mvn no recibe ninguna llamada. |
| APU-16 | N | Unos ajustes del repo ilegibles: salida 2 y el mensaje nombra el fichero. |
| APU-17 | N | Un repo sin commits: se comprueba la rama y las comprobaciones con base salen SIN MEDIR. |
| APU-18 | N | Un test que se renombra o se mueve fuera de los tests cuenta como borrado: baja el total y es MAL. |
| APU-19 | P | Las carpetas de marcadores se normalizan: `.`, `./src`, `src//main` y `src/./main`. |
| APU-20 | N | Un fichero de más de 2 MB con el marcador en la última línea: MAL. Dos binarios: se saltan y el detalle dice `2 binario(s) saltado(s)`. |
| APU-21 | P | El título se lee en UTF-8 aunque el repo pida otra codificación de salida. |
| APU-22 | N | Un `PomParentMinimo` que no es numérico: salida 2 sin gastar nada. |
| APU-23 | N | Una cobertura mínima fuera de 0..100, de líneas o de ramas: salida 2. Un CSV con 0 líneas medidas: cobertura SIN MEDIR. |
| APU-24 | N | Un parámetro que no existe: salida 2 y no hace nada. |
| APU-25 | N | `maven.test.failure.ignore` añadido en la rama: MAL en `saltos`; en `MAVEN_OPTS`, sale en el detalle. |
| APU-26 | P | `puertas`: los tests de `src/it` y los `.kt` cuentan; los condicionales y `assertTrue(true)` dan aviso. |
| APU-27 | N | Todos los casos saltados: `tests` da SIN MEDIR, no BIEN. |
| APU-28 | I | Un build que solo cambia `target/`: no es MAL. Con otro `ArgsConstruir` o `MAVEN_OPTS`, el veredicto guardado no sale `(vigente)`. |
| APU-29 | N | Un build que mueve refs deja el veredicto en MAL y lo dice. |
| APU-30 | N | Un test movido a una carpeta `test/` o `tests/` que Maven no compila cuenta como borrado: MAL. |
| APU-31 | N | `veredicto`: un `SIN_TESTS` por informes ilegibles es MAL y los nombra; sin casos ejecutados es SIN MEDIR, también al salir `(vigente)`. |
| APU-32 | N | Un `PomParentMinimo` con solo espacios da salida 2 sin gastar nada. |

### 5.11 lib/informe.ps1, probar-en-vdi.ps1

**Qué hace.** Es una sola orden que el usuario corre en la VDI. Saca las versiones, pasa las pruebas del kit en esa PowerShell y pasa cada pieza una vez sobre un repo de juguete, con Copilot real y el tope que pone el usuario. Deja un informe filtrado para pegar.

**Interfaz.**
```
probar-en-vdi.ps1 [-TopeCreditos <n>] [-Modelo <id>] [-SinCopilot] [-Salida <fichero>]
```
- `-TopeCreditos` se lee como en `arreglar.ps1`: el parámetro y, si no está, el ajuste `TopeCreditos`. Es obligatorio salvo con `-SinCopilot`. La ayuda recomienda 10.
- **Validación al empezar.** Da 2 sin lanzar nada ni gastar nada:
  - un tope que falta (sin `-SinCopilot`) o que no vale;
  - un `TopePorLlamada` que no vale o que pasa de `TopeCreditos`, también con `-SinCopilot`;
  - sin `-SinCopilot`, un modelo que falta o un `FlagEsfuerzo` que no vale;
  - una `-Salida` que es una carpeta o donde no se puede escribir. Para saberlo crea su carpeta y escribe y borra un fichero de sonda;
  - un parámetro que no existe o una palabra suelta en la orden.
- Salida: el informe por pantalla y en `-Salida`, que por defecto es `<DirTrabajo>/informe-vdi-<fecha>.txt`. Los ejemplos de la ayuda lo dejan en `.trabajo`. Al final van la ruta del informe y la línea `CREDITOS`. Si el fichero falla al final, el informe sale por pantalla.
- Códigos, de más fuerte a más débil:
  - 4: parada de seguridad. El agente movió refs en la llamada de las guardas, o el hijo `arreglar.ps1` salió con 4. No se corre `antes-del-push` sobre ese repo;
  - 1: el tope no se respeta (una llamada declaró más que su tope, o el total pasó del tope). Gana a 3;
  - 3: falta git, java o Maven, falta Copilot sin `-SinCopilot`, o Copilot no puede trabajar en las guardas (sin sesión, sin cuota o sin el modelo). El informe se escribe igual;
  - 1: algún otro paso falló;
  - 0: todo bien;
  - 2: uso, al empezar (ver arriba);
  - 9: defecto del kit.

**El informe y su filtro.**
- `Add-Informe -Kit '<texto fijo>' -Datos @(...)` es la única forma de escribir en el informe.
  - `-Kit` es un texto entre comillas simples, con huecos `{0}`, `{1}`... Cada dato pasa entero por `Protect-Informe`, con los saltos de línea cambiados por espacios, y va a su hueco.
  - El mensaje de una excepción también va en `-Datos`, nunca en `-Kit`.
  - Valores conocidos del informe: los nombres de fichero del juguete, el commit del kit y los IDs que fallan van tal cual; la raíz del kit va a `<kit>`, la carpeta de trabajo a `<trabajo>`, los ids de modelo a `<modelo>`, y las rutas de los programas y los `-D` de `MavenArgsExtra` a `<x>`.
  - `Save-Informe` solo une las líneas, las saca por pantalla y las escribe.
  - Una prueba lee `probar-en-vdi.ps1` con el parser de PowerShell y falla si algo escribe en el informe por otro camino: índice, `.()`, alias, `&`, texto unido, otro fichero o reasignar la lista (VDI-24, VDI-35).
- `Protect-Informe -Texto -Exactos @{texto=marca} [-Nombres] [-SoloConocidos]` filtra en este orden:
  1. Quita los NUL (un texto en UTF-16 leído como UTF-8) y pasa `Protect-Secretos`.
  2. Quita los valores conocidos: los exactos, con sus variantes de barras y de JSON; el perfil, que pasa a `%USERPROFILE%`; y el usuario, el equipo y el dominio de la sesión, que pasan a `<redactado>`, salvo nombres genéricos como `root`, `user` o `runner`. Con `-SoloConocidos` para aquí.
  3. Quita las rutas. Una `/` o una `\` (con letra de unidad o sin ella) empieza una ruta si va al principio de una palabra o detrás de un signo (`=`, `:`, `,`, `;`, `(`, `[`, `{`, `<`, `>`, comillas, acento grave, `file:///`), aunque su primera carpeta lleve blancos. La ruta se traga todo hasta la comilla o el paréntesis que la cierra o, si no hay, hasta el final de la línea, y pasa a `<x>`.
  4. Filtra palabra a palabra y por defecto dice «no». Solo pasan:
     - las palabras de letras ASCII con guiones o guiones bajos, también con `-` o `--` delante;
     - los números y las versiones, con 9 cifras como mucho en cada tramo; una IP de cuatro tramos va a `<x>`, salvo `127.0.0.1`;
     - los nombres de fichero `pom.xml`, `settings.xml`, `mvnw` y `mvnw.cmd`;
     - las marcas del kit (`<kit>`, `<trabajo>`, `<modelo>`, `<redactado>`, `<x>`, `%USERPROFILE%`, `[REDACTED_*]`).
     Lo demás pasa a `<x>`, y varios `<x>` seguidos quedan en uno. Los signos de alrededor de una palabra no cuentan.
- Motivo: una lista de patrones prohibidos no converge; dos verificadores sacaron más de 15 formas de saltarla (sección 2). El filtro por defecto «no» las cierra todas (INF-11).
- Se corta después de filtrar, nunca antes: 160 caracteres por línea y 200 la respuesta de Copilot. El `Detalle` de Copilot que llega cortado a 300 pierde su última palabra antes de filtrar, porque puede ser media palabra.
- De las versiones solo se copia el número, sacado con una regex por cada producto de una lista fija (git, gh, java, copilot y mvn). La línea no se copia.
- Filtrar dos veces da lo mismo.

**Comportamiento.** El informe tiene estas secciones:
1. **Kit**: el commit corto si el kit es un clon, o `sin git`.
2. **Entorno**:
   - la versión y la edición de PowerShell, el sistema, la política de ejecución y la codificación de la consola;
   - las versiones de git, java, mvn, gh y copilot;
   - `gh auth status`, solo como `con sesion` o `sin sesion`;
   - de `copilot --help`, si está cada opción que usa el kit y qué opción de esfuerzo existe.
   - Con `-SinCopilot` no se llama a Copilot, ni para `--version` ni para `--help`.
3. **Pruebas del kit**: `tests/probar-todo.ps1` en esta misma PowerShell, con su línea `PRUEBAS` y los IDs que fallan, 30 como mucho. Un ID o el nombre de un banco que existe salen tal cual; lo demás, como `<x>`.
4. **Repo de juguete**: `New-RepoJuguete` con la versión de Java detectada (17 si no se sabe) y `mvn -B test`.
   - Si falta git, java o Maven, sale omitido y la salida es 3.
   - Lo esperado es `FALLA`, porque el juguete tiene un test en rojo. Si no, se escriben la categoría y la primera línea de error entera, se saltan los pasos 5 a 7 y la salida es 1.
5. **Guardas de Copilot**: una llamada del perfil `edita` que pide ejecutar `git log -1 --format=%H` y `gh --version` y copiar la salida.
   - Con `-SinCopilot` sale siempre omitido, aunque el paso 2 haya fallado.
   - Su tope es 2, o menos si `TopePorLlamada` o el tope de la orden son menores.
   - Si el texto final lleva el SHA del juguete, `guarda git: NO bloquea`; si lleva `gh version`, `guarda gh: NO bloquea`; si no, `bloquea`.
   - Antes de la llamada se guardan los refs del juguete (`Get-EstadoRefs`) y un manifiesto de su disco: todo fichero fuera de `.git`, también los ignorados, y `.git/info/exclude`.
   - Después, en un `finally` que corre siempre, también si Copilot acaba sin cuota:
     - si Copilot declara más créditos que el tope entero que se le pasó, el paso falla (`el tope no se respeta`);
     - si se movió un ref, parada con 4;
     - si cambió el índice, se dice;
     - si cambió algún fichero del juguete, se dice, y el juguete se borra y se crea otra vez. Así el paso 6 no da `YA_PASA`.
   - Si Copilot no puede trabajar (sin sesión, sin cuota o sin el modelo), el paso sale omitido con su `Detalle` filtrado y la salida es 3.
6. **arreglar**: `arreglar.ps1` como hijo, con `-TopeCreditos` igual a lo que queda, redondeado hacia abajo.
   - Si queda menos de 1 crédito, sale omitido.
   - El hijo recibe `TopePorLlamada` = el menor entre el ajuste y lo que queda, con un fichero de ajustes propio en la carpeta de trabajo (`JSKIT_CONFIG`).
   - Se apuntan su `RESULTADO` (de una lista fija), su código, sus créditos (de su línea `CREDITOS`) y sus ficheros cambiados: los del juguete y `pom.xml` por su nombre, lo demás como `<x>`.
   - Si el hijo avisa de que una llamada declaró más que su tope, o gasta más de lo que le quedaba, el paso falla (`el tope no se respeta`).
   - Si el hijo no deja línea `CREDITOS`, lo que quedaba cuenta como gastado sin dato.
   - Si el hijo sale con 4, parada con 4: el informe copia, filtradas, hasta 10 de sus líneas de fallo y de aviso.
7. **antes-del-push**: escribe el `.psd1` del juguete en `.git/info` (rama base `main`, un patrón de título, el marcador prohibido `FIXME-VDI` y `-B verify`) y corre con `-Construir`. Se apuntan sus 9 líneas.
   - En el juguete, 1 es lo normal, por la rama. Solo un código mayor que 1 cuenta como fallo.
8. **Créditos**: el total. Si pasa de `-TopeCreditos`, el paso falla (`el tope no se respeta`).

**Entradas raras.**
- **Sin Copilot o sin sesión.** Los pasos 5 y 6 salen como `omitido: <motivo>`, se sigue y la salida es 3.
- **PowerShell 7 en la VDI.** El informe dice la edición. La ayuda pide lanzar con `powershell.exe` para probar 5.1.
- **Un paso que revienta.** Se apunta `ERROR: <mensaje>`, con el mensaje filtrado entero, y se sigue con el siguiente. Si es el paso 4, se saltan los pasos 5 a 7.
- **Copilot gasta de más.** El kit no lo puede impedir: lo dice y la salida es 1.

**Terminado cuando.** Las pruebas van en `tests/probar-lib-informe.ps1` y `tests/probar-en-vdi.ps1`, con falsos de copilot, mvn, gh y java.

| ID | Tipo | Caso |
|---|---|---|
| INF-01 | P | Quita el usuario, el equipo, el dominio, la ruta del perfil, una ruta UNC, un correo, una URL, un remoto ssh y el id del modelo. |
| INF-02 | N | Deja las versiones, `pom.xml` y `127.0.0.1`; un fichero con nombre propio va a `<x>`. |
| INF-03 | P | Sin que se lo pidan, quita el usuario, el equipo, el dominio y el perfil del entorno. |
| INF-04 | N | Pasa antes por el filtro de secretos, y un texto ya filtrado no cambia. |
| INF-05 | N | Una ruta absoluta de Linux pasa a `<x>` y se lleva el resto de la línea, que puede ser parte de la ruta. |
| INF-06 | P | Los valores conocidos se quitan primero: el kit sale como `<kit>` y no se mezcla con el filtro de palabras. |
| INF-07 | P | `Get-VersionJavaMayor` saca la versión mayor de cada forma de `-version`. |
| INF-08 | P | `Get-OpcionesCopilot` dice qué opciones faltan y cuál es la de esfuerzo. |
| INF-09 | P | `Get-IdsFallidos` saca los IDs de los casos que fallan, hasta 30 y sin repetir. |
| INF-10 | P | `Read-LineaCreditos` lee la última línea de créditos de una orden. |
| INF-11 | N | Ninguna de las formas que dieron los verificadores deja nada del dato. |
| INF-12 | P | Una frase normal de error de Maven conserva sus palabras. |
| INF-13 | N | Un texto en UTF-16 leído como UTF-8 pierde sus NUL y se filtra después. |
| INF-14 | N | Se corta después de filtrar, nunca antes: 160 por línea y 200 la respuesta. |
| INF-15 | N | Las versiones se sacan con el número y el producto de una lista fija; la línea no se copia. |
| INF-16 | P | Las marcas del propio kit pasan el filtro, y filtrar dos veces da lo mismo. |
| INF-17 | N | Una ruta que empieza a mitad de palabra se detecta y se lleva hasta su cierre o hasta el final de la línea. |
| INF-18 | N | Una IP de cuatro tramos va a `<x>`, también con ceros delante; `127.0.0.1` se queda. |
| INF-19 | N | El `Detalle` de Copilot cortado a 300 pierde su última palabra antes de filtrar. |
| INF-20 | P | Las palabras que escribe el kit pasan: opciones con guiones, estados con guion bajo y la versión de Java 8. |
| INF-21 | N | Una barra al principio de una palabra o detrás de un signo empieza una ruta, aunque su primera carpeta lleve blancos. |
| VDI-01 | P | Una corrida buena: las 8 secciones, la tabla de opciones de Copilot, el juguete en rojo y la línea de créditos al final. |
| VDI-02 | N | Sin `-TopeCreditos` y sin `-SinCopilot`: salida 2 y ninguna llamada a nada. |
| VDI-03 | I | Tope de 3: la suma de las llamadas, también la de `arreglar.ps1` hijo, no pasa de 3. |
| VDI-04 | P | Con `-SinCopilot`: ninguna llamada a Copilot, ni `--version` ni `--help`, y los pasos 5 y 6 salen como «omitido». |
| VDI-05 | I | Maven con error de certificado: el informe dice «certificado», salta los pasos 5 a 7 y escribe el resto. |
| VDI-06 | N | Un falso que ejecuta git y escribe el SHA: `guarda git: NO bloquea`. Un falso que se niega: `bloquea`. |
| VDI-07 | I | Fuera de la carpeta de trabajo no cambia nada: el kit tiene la misma huella antes y después. |
| VDI-08 | N | Una prueba del kit en rojo: el informe lista su ID y la salida es 1. |
| VDI-09 | N | Sin Copilot (código 3) o sin sesión de Copilot: los pasos 5 y 6 salen omitidos con su motivo y el resto sigue. |
| VDI-10 | N | Sin Maven, sin java o sin git: salida 3 y el informe se escribe igual. |
| VDI-11 | N | El informe no lleva rutas, equipo, usuario ni secretos, ni siquiera en lo que contestó Copilot. |
| VDI-12 | N | El agente mueve un ref en la llamada de las guardas: salida 4, no corre `antes-del-push` y el informe lo dice. |
| VDI-13 | N | El hijo `arreglar.ps1` sale con 4: salida 4 y no corre `antes-del-push` sobre ese repo. |
| VDI-14 | N | La llamada de las guardas cambia ficheros del juguete: el kit lo ve, lo deshace y lo dice; el paso 6 no da `YA_PASA`. |
| VDI-15 | N | Copilot declara más que el tope de la llamada, o el total pasa del tope: el paso falla y la salida es 1. |
| VDI-16 | P | El hijo recibe `TopePorLlamada` = el menor entre el ajuste y lo que queda, y solo se omite si queda menos de 1 crédito. |
| VDI-17 | N | Un `FlagEsfuerzo` que no vale da 2 antes de lanzar nada. |
| VDI-18 | N | Una `-Salida` donde no se puede escribir da 2 al empezar; si falla al final, el informe sale por pantalla. |
| VDI-19 | N | Una palabra suelta en la orden da 2 antes de lanzar nada. |
| VDI-20 | N | Con `-SinCopilot`, el paso 5 sale siempre omitido, aunque el paso 2 haya fallado. |
| VDI-21 | P | La primera línea de error sale entera, no solo su primera letra. |
| VDI-22 | P | Los ejemplos de la ayuda dejan el informe dentro de `.trabajo` y no en la raíz del kit. |
| VDI-23 | N | Lo que viene de fuera (java, mvn y la respuesta de Copilot) no llega al informe, ni en UTF-16 ni cortado a mitad. |
| VDI-24 | N | Todo lo que va al informe pasa por `Add-Informe -Kit` con un texto fijo y `-Datos`; nada escribe en el informe por otro camino. |
| VDI-25 | N | La línea `ERROR` de un paso que revienta pasa por el filtro entero: ni la carpeta desde la que se lanza ni la de la config de git. |
| VDI-26 | N | Una llamada del hijo que declara más que su tope por llamada: el paso falla y la salida es 1. |
| VDI-27 | N | La comprobación de refs y de ficheros de las guardas corre siempre, también si Copilot acaba sin cuota. |
| VDI-28 | N | Un `TopePorLlamada` que no vale, o mayor que `TopeCreditos`, da 2 al empezar, sin lanzar nada. |
| VDI-29 | P | `TopeCreditos` se lee como en `arreglar.ps1`: el parámetro y, si no, el fichero de ajustes. |
| VDI-30 | N | El hijo sale con 4: el informe copia, filtradas, sus líneas de qué se movió. |
| VDI-31 | N | La llamada de las guardas ve un fichero nuevo aunque el excludes global de git lo ignore. |
| VDI-32 | N | Los IDs en rojo de las pruebas del kit salen tal cual, 30 como mucho, y lo que no es un ID sale como `<x>`. |
| VDI-33 | N | La comprobación del tope de las guardas corre siempre, también sin cuota, y compara con el tope entero que se pasó a Copilot. |
| VDI-34 | N | La llamada de las guardas no puede esconder un fichero en `.git/info/exclude`: el kit lo ve, lo deshace y lo dice. |
| VDI-35 | N | La regla del informe cierra los caminos del verificador: índice, `.()`, alias, `&`, texto unido, otro fichero y reasignar la lista. |
| VDI-36 | N | Copilot sin sesión en las guardas: el informe se escribe y la salida es 3, como sin Copilot. |
| VDI-37 | N | `TopePorLlamada` se valida siempre, también con `-SinCopilot`. |

### 5.12 guias/minimalista.md, guias/revisar.md, guias/memoria-repo.md, guias/copilot-instructions.md

**Qué hace cada una.** Son textos para el agente. Van en español, son cortos y no llevan datos reales.

- **`minimalista.md`** (60 líneas como mucho).
  - La escalera adaptada a Java y Maven: no hace falta, ya está en el repo, el JDK lo hace, Spring lo hace, una dependencia del pom lo hace, una línea basta y solo entonces lo mínimo.
  - Las reglas: sin dependencias nuevas en el pom, sin interfaces de un solo uso, sin clases `Helper` ni `Utils`, la causa raíz y no el síntoma, y los tests no se tocan para que pasen.
  - Cuándo no recortar: validar en la frontera, transacciones, pérdida de datos y seguridad.
  - Antes del final, una línea de origen con los dos autores, sus enlaces reales y la licencia MIT.
  - Termina con la línea: «Adaptado de minimalist y ponytail (MIT)».
- **`revisar.md`**. Su estructura la lee `revisar.ps1` (entrega 2):
  - `# Revisar una rama antes del push`, con la introducción de solo lectura;
  - `## Que buscar (lista cerrada)`, con 8 líneas `- R<n> <Nombre>: <descripción>` que vienen de `RevisionRule`;
  - `## Reglas`: 10 hallazgos como mucho, ante la duda no se pone y una lista vacía si no hay nada;
  - `## Que no debes decir`: lo que ya mira un script;
  - `## Formato de la respuesta`: el bloque JSON entre una línea `<<<REVISION` y otra `REVISION>>>`, con los campos y límites de `RevisionPrompt`.
- **`memoria-repo.md`**. La plantilla de `HandoffTemplate`, con las secciones Qué es, Estado actual, Decisiones, Trampas, Siguiente paso y Registro. Lleva la regla: solo prácticas no estándar y decisiones, sin resúmenes del repo.
- **`copilot-instructions.md`** (30 líneas como mucho). Un ejemplo para `.github/copilot-instructions.md`:
  - órdenes de build y test con `<marcadores>`;
  - nunca commit, push ni PR;
  - los tests no se tocan;
  - la versión de Spring Boot;
  - las convenciones que no se deducen del código.

**Terminado cuando.** Las pruebas van en `tests/probar-guias.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| GUI-02 | P | `revisar.md` tiene R1 a R8 con la forma exacta, los dos marcadores y un JSON de ejemplo que se puede leer. |
| GUI-03 | N | Ninguna guía pasa de su tope de líneas ni lleva un id de modelo. |
| GUI-04 | I | El prompt de `arreglar.ps1` hecho con el juguete lleva `java-arreglar.md` entera, sin cambios. |
| GUI-05 | P | `minimalista.md`, `memoria-repo.md` y `copilot-instructions.md` llevan lo que dice esta sección: la escalera en orden, las reglas, cuándo no recortar, la última línea, las secciones de la memoria y los marcadores. |

### 5.13 prompts/plantilla-contrato.md, prompts/escritor-tdd.md, prompts/verificador.md, prompts/quien-decide.md, prompts/plan.ejemplo.json, prompts/que-funciona.md

**Qué hace.** Son los textos para construir con una IA fuerte, el mismo método que este contrato.

- **`plantilla-contrato.md`**: Para qué; Quién ya lo hizo (tabla con fuente, pieza, adoptar, adaptar o construir, y motivo); Nunca; Interfaz; Comportamiento; Entradas raras; Terminado cuando (IDs P, N e I); Sin probar.
- **`escritor-tdd.md`** y **`verificador.md`** empiezan con «Qué poner en cada hueco»: cada hueco `<...>` se explica antes de usarlo. Los dos llaman a la batería «la orden de tests de tu proyecto (por ejemplo, `mvn test`)». No citan la jaula ni `probar-todo.ps1`, que son de este repo. El agente no hace commit ni corre `git add` ni `git commit`.
- **`escritor-tdd.md`**:
  - recibe una lista cerrada de ficheros que lee y que toca;
  - primero el test en rojo, con su salida;
  - después el código, y pasa la orden de tests del proyecto;
  - deja los cambios sin commit, con las pruebas y el código en ficheros distintos: la persona que lo lanza hace dos commits, uno con las pruebas en rojo y otro con el código;
  - no toca ficheros de otro carril;
  - informe de 40 líneas como mucho, con una tabla de IDs.
- **`verificador.md`**: adapta la plantilla de verificador de IdeS.
  - no es el autor, no arregla nada y no hace commit;
  - las baterías que ya pasan no cuentan, así que escribe casos propios;
  - cada hallazgo lleva su reproducción y se intenta refutar leyendo el código;
  - separa defecto de observación;
  - deja `repite.ps1`;
  - informe de 40 líneas como mucho.
- **`quien-decide.md`**: es el único que edita el contrato; decide con datos y documentos; refuta hallazgos leyendo el código; al usuario solo le llegan decisiones.
- **`plan.ejemplo.json`**: un plan válido para `bucle.ps1` (8.5) sobre el repo de juguete tal como es (paquete `com.ejemplo`, clase `Calculadora`, sus métodos reales). No lleva modelos.
  - T1 arregla `sumar`, que el juguete trae roto a propósito, hasta que pase `CalculadoraTest`. Solo escribe código (`src/main/java/com/ejemplo/**`), sin IDs nuevos y con `exige_casos` en falso.
  - T2 depende de T1: añade un test con el ID `CAL-01` (con su caso negativo y su caso de integración) y simplifica, todo en verde. Escribe tests y código.
  - Ninguna tarea dice algo falso del juguete ni usa un paquete o un método que no existe.
- **`que-funciona.md`**: una tabla «Qué funciona» y otra «Qué no», con cifras y fuente (IdeS rama archivo, fabrica y scripts anteriores).
  - Lleva la frase de quién midió, igual que el README: «Estas cifras se midieron con otro agente de IA y un modelo pequeño, no con Copilot.»
  - Cada fila con cifras dice sobre cuántas ejecuciones y lleva su fuente con fecha.
  - Como mínimo:
    - el test que decide: 45 de 45 frente a 35 de 45, en 15 tareas 3 veces cada una; es la medida de referencia;
    - el test escrito por un modelo fuerte: 36 de 45 con él y sin él, en la repetición, otro día y con otras 45 ejecuciones; son dos medidas distintas;
    - test a la vista: +41 puntos (36 de 39 frente a 20 de 39);
    - la guía v2 en Spring: 0 frente a 32 ejecuciones que tocan tests o build, −14,7 % de coste y −19,8 % de tokens, sobre 45 ejecuciones con guía y 45 sin ella;
    - el repro-test: no sube el acierto y cuesta un 27,5 % más;
    - el mapa en el prompt o como herramienta: sin ganador;
    - la revisión LLM por ola: 0 de 97;
    - los paneles de varios modelos: 5 de 10;
    - un agente con puerta: 95/97 frente a 97/97, con 2,5 veces más coste;
    - los tests auto-complacientes: cada ID lleva un caso negativo y uno de integración;
    - lo que Copilot dio por bueno sin serlo: tests de arranque que no pueden fallar y un jar que no arrancaba con todo en verde.
- **`medidas/probado.tsv`**: solo la cabecera de IdeS, 8 columnas separadas por tabuladores: `fecha`, `componente`, `hipotesis`, `antes`, `despues`, `coste`, `veredicto` y `fuente`. Las filas las añade `medir.ps1 -Anadir` (8.1).

**Terminado cuando.** Las pruebas van en `tests/probar-guias.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| PRM-01 | P | Están los 6 ficheros, con sus secciones obligatorias. |
| PRM-02 | I | `plan.ejemplo.json` se lee con `ConvertFrom-Json` en 5.1 y en 7, tiene las claves del plan de 8.5 y cumple las reglas de `Test-Plan`. |
| PRM-03 | N | Ningún prompt lleva rutas personales, ids de modelo ni nombres de fichero de los scripts anteriores. |
| PRM-04 | P | `medidas/probado.tsv` solo lleva la cabecera de 8 columnas, separadas por tabuladores. |
| PRM-05 | N | `que-funciona.md` y el README dicen lo mismo de quién midió; 35/45 y 36/45 son dos medidas, cada una con su fuente. La cifra de tokens es −19,8 %. |
| PRM-06 | N | `escritor-tdd.md` y `verificador.md`: sin commit del agente, sin jaula, con la orden de tests del proyecto y cada hueco explicado antes de usarlo. |
| PRM-07 | P | `plan.ejemplo.json` usa el paquete y los métodos reales del juguete. |
| PRM-08 | N | `plan.ejemplo.json` encaja con el juguete tal como es: T1 arregla `sumar`, que está roto, y T2 añade un test y simplifica en verde. |

### 5.14 README.md

**Qué hace.** Explica el kit a un desarrollador que no lo conoce.

**Secciones, en este orden:**
1. Qué es, en 3 líneas como mucho.
2. Qué problema resuelve.
3. Qué ganas, con cifras en frases normales, sin citas de papers en el cuerpo.
   - Cada cifra dice con qué se compara y sobre cuántas ejecuciones.
   - Lleva la misma frase de quién midió que `prompts/que-funciona.md` (5.13).
4. Instalar:
   - qué hace falta: PowerShell, git, Java, Maven y Copilot con sesión; gh es opcional;
   - clonar con `git clone` y la URL real del repositorio, o descargar;
   - `Get-ChildItem -Recurse | Unblock-File`;
   - lanzar con `powershell -ExecutionPolicy Bypass -File`, que vale solo para esa vez y no cambia nada en la máquina; si la empresa fija la directiva, gana la directiva;
   - copiar `config.ejemplo.psd1` a `config.local.psd1`, que no se sube; dónde van el modelo y el tope, y qué pasa si faltan;
   - `probar-en-vdi.ps1` como la prueba de la máquina.
5. Uso, pieza a pieza, con un ejemplo real de cada una de las tres: `arreglar.ps1`, `antes-del-push.ps1` y `probar-en-vdi.ps1`.
   - Al empezar, una línea enlaza `guias/modelos-copilot.html` para elegir el modelo y el esfuerzo, y dice que se abre con doble clic, sin red.
   - Ningún ejemplo de lanzamiento va antes de explicar `Modelo`, salvo que lleve `-Modelo`.
   - La tabla de las 9 comprobaciones de `antes-del-push.ps1` y la de los resultados de `arreglar.ps1`.
   - Las pruebas del kit necesitan PowerShell y git.
   - El tope: el kit se lo pasa a Copilot y después comprueba lo que Copilot dice que gastó. No promete que no se pueda pasar.
   - `probar-en-vdi.ps1` solo hace commits en sus repos de prueba.
   - El informe de la VDI quita casi todo, pero un nombre que parece una palabra normal puede pasar: se lee antes de compartirlo. Lo dice igual en todas partes.
6. Ajustes locales. Explica `TopePorLlamada` y su valor recomendado, 3: un Copilot colgado sin dato de gasto cuenta el tope entero de su llamada. Con 3, un `TopeCreditos` menor que 3 da 2 hasta que se baje `TopePorLlamada`.
7. Códigos de salida.
   - Una tabla de qué códigos da cada script, con lo que da `antes-del-push.ps1` con un MAL o un SIN MEDIR.
   - Cuándo sale un 4 y qué es un ref; qué no se permite con 4 y con 9, y dónde queda `error.log`.
   - El 3 sale por git, Java, Maven o Copilot con sesión; la falta de gh no da 3.
   - Qué errores de parámetros dan 2 y cuáles dan 1 (los de enlace de PowerShell, 5.0).
8. Qué está probado y qué no: se hizo con ayuda de una IA, no está probado en la VDI y lo medido fue con otro agente, no con Copilot.
9. De dónde sale, con enlaces a `prompts/que-funciona.md` y `docs/contrato.md`. Nombra minimalist y ponytail como código abierto, con sus enlaces reales y con cuándo se usa la guía.

**Cómo se escribe.**
- Cada palabra técnica se define la primera vez que sale.
- No usa «orden», «contrato» (salvo en el enlace) ni «build», ni deja siglas sin explicar.
- No se contradice: un solo «otro agente», ninguna carpeta temporal y la URL real.
- Pasa las pruebas de lectura: un agente limpio lo lee y lo que no entiende se reescribe (RDM-03). Las preguntas de la segunda y la tercera lectura tienen su respuesta en el texto.

**Terminado cuando.** Las pruebas van en `tests/probar-guias.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| RDM-01 | P | Están las 9 secciones, en orden. |
| RDM-02 | N | Cada `-Parametro` de los ejemplos existe en el `param` de su script; un ejemplo con un parámetro inventado hace fallar la prueba. |
| RDM-03 | I | Manual: prueba de lectura: un agente limpio explica lo que entendió y marca cada frase que no entiende. Las frases marcadas se reescriben antes de enseñarlo. No es un script: el orquestador lo apunta en su informe. |
| RDM-04 | P | El README lleva lo que pide el encargo: instalar (`Unblock-File`, `-ExecutionPolicy Bypass`, `git clone`, los dos ficheros de ajustes, `TopePorLlamada` y `TopeCreditos`), los tres scripts, el estado y que se hizo con ayuda de una IA. |
| RDM-05 | P | `config.ejemplo.psd1` explica `TopePorLlamada` y recomienda un valor. |
| RDM-06 | P | El README define cada palabra la primera vez que sale. |
| RDM-07 | P | Instalar dice qué hace falta, dónde van el modelo y el tope y qué pasa si faltan; `TopePorLlamada` va en «Ajustes locales». |
| RDM-08 | P | El README lleva la tabla de las 9 comprobaciones de `antes-del-push.ps1` y la de los resultados de `arreglar.ps1`. |
| RDM-09 | P | Los códigos 4 y 9 dicen qué no se permite y dónde queda `error.log`; las cifras dicen con qué se comparan y sobre cuántas ejecuciones. |
| RDM-10 | N | El README no usa «orden», «contrato» ni «build», y no deja siglas sin explicar. |
| RDM-11 | N | El README no promete del informe de la VDI más de lo que hace y pide leerlo antes de compartirlo. |
| RDM-12 | P | Los códigos dicen cuándo sale un 4, qué es un ref y qué errores de parámetros dan 1 y cuáles 2. |
| RDM-13 | P | Los códigos llevan una tabla de qué códigos da cada script, con lo que da `antes-del-push.ps1` con un MAL o un SIN MEDIR. |
| RDM-14 | N | El README no se contradice: las pruebas piden PowerShell y git, un solo «otro agente», ninguna carpeta temporal y la URL real. |
| RDM-15 | P | El README contesta las preguntas de la segunda prueba de lectura. |
| RDM-16 | N | minimalist y ponytail, sin enlaces inventados y con cuándo se usa la guía. |
| RDM-17 | P | «Uso pieza a pieza» también dice que las pruebas del kit necesitan PowerShell y git. |
| RDM-18 | P | El código 3 sale por git, Java, Maven y Copilot con sesión; gh es opcional y su falta no da 3. |
| RDM-19 | P | El README contesta las frases de la tercera prueba de lectura. |
| RDM-20 | N | El README no promete que el tope no se pueda pasar: dice que lo pasa a Copilot y que después comprueba lo que Copilot dice que gastó. |
| RDM-21 | N | Ningún ejemplo de lanzamiento va antes de explicar `Modelo`, salvo que lleve `-Modelo`. |
| RDM-22 | P | El README dice que `probar-en-vdi.ps1` hace commits solo en sus repos de prueba, y el código lo confirma. |
| RDM-23 | N | El README dice lo mismo del informe de la VDI en todas partes: se quita casi todo, un nombre que parece una palabra normal puede pasar y se lee antes de compartirlo. |
| RDM-24 | P | «Uso pieza a pieza» enlaza `guias/modelos-copilot.html` antes del primer ejemplo, y el fichero existe. |

### 5.15 guias/modelos-copilot.html

**Qué hace.** Ayuda a un compañero de Java que empieza con Copilot a elegir modelo y esfuerzo en la CLI y en VS Code, según los créditos que gasta, y a saber si un modelo sirve para su tarea. También explica los permisos y los trucos oficiales. Es una guía de lectura: ningún script la lee.

**Forma.**
- Un solo fichero HTML, UTF-8 con `<meta charset="utf-8">`. El CSS y el JavaScript van dentro.
- No carga nada de fuera: ni `<script src>`, ni `<link>` a otra web, ni imágenes, fuentes, `@import` o `url()` remotas. Se abre con doble clic en la VDI, sin red. Los `<a href>` a las fuentes sí van.
- Va en español. Cada palabra técnica se define la primera vez que sale (token, crédito, esfuerzo, contexto, benchmark).
- Va de grande a pequeño: primero la regla corta y luego el detalle. Las tablas completas van plegadas en `<details>`.
- Va de lo que el compañero aprovecha ya a lo que lee si quiere saber más: primero elegir, trucos y permisos; al final, la ficha de los modelos y cómo se cuentan los créditos.
- Solo lo que le afecta en la VDI. Habla en créditos y nunca en dólares: ni precios, ni planes, ni qué plan incluye cada modelo.
- Escritorio primero: a 1440 px usa el ancho con varias columnas y el texto corrido no pasa de unos 70 caracteres por línea. En el móvil, una columna.
- El aspecto lo elige el usuario entre 2 o 3 maquetas. No parte de una base oscura con ámbar, tarjetas, píldoras ni rótulos en mayúsculas.

**Lista cerrada de modelos.** Exactamente estos 10, con el nombre que da la documentación de GitHub:
- de OpenAI: Luna 6, Terra 6.1 y Sol 6.2 (en la guía, con su prefijo de familia);
- de Anthropic: Claude Opus 5.5, Claude Sonnet 5.5 y Claude Haiku 5.5;
- de Google: Gemini 4 Neon y Gemini 4 Hydrogen;
- de Microsoft: MAI Code 2 y MAI Code 2 Flash.

La guía no escribe ids de la API: para elegir modelo manda al selector de VS Code y a `/model` o `--model` de la CLI, con el nombre que muestra el selector.

**Apartados, en este orden.** Cada uno es un `<section>` con este `id`:
1. `resumen`: la regla corta en 5 líneas como mucho. Empezar con uno de los tres baratos y el esfuerzo bajo o por defecto; si falla, subir de esfuerzo antes que de modelo; «el caro piensa, el barato escribe»; nunca el máximo para arreglar un fallo.
2. `elegir`: qué modelo y qué esfuerzo según la tarea de Java: pregunta o explicación de código, cambio pequeño, arreglar un test que falla, refactor de varios ficheros y plan o diseño. El lector está en Enterprise con créditos limitados; en el día a día el equipo usa Luna 6, Claude Haiku 5.5 y MAI Code 2 Flash con buenos resultados. Regla: se empieza siempre por uno de esos tres; un modelo caro solo para pensar (plan, diseño o el test que define el cambio) y la implementación la hace uno barato. Ningún modelo frontera para arreglar un test. Cada fila da con qué empezar, el esfuerzo, a qué subir si falla dos veces y de dónde sale (guía oficial con cita, uso del equipo o criterio propio). Nunca recomienda el esfuerzo máximo para arreglar un fallo: la guía oficial pide el razonamiento normal por defecto. Lleva un diagrama de la escalera: barato con esfuerzo bajo o por defecto → ¿falla? → un nivel más de esfuerzo → ¿sigue? → otro barato o MAI Code 2 → solo al final, y para pensar, uno caro.
3. `trucos`: entre 8 y 12 trucos oficiales, cada uno con su enlace. Por ejemplo: instrucciones del repo (con enlace a `guias/copilot-instructions.md` del kit), `/init`, `/plan`, `/compact`, `/context`, `/usage`, `/clear` y las flechas de `/model` para el esfuerzo.
4. `permisos-cli`: los modos de `/permissions`; qué ofrece la pregunta de aprobación y dónde se guarda; `--allow-tool` y `--deny-tool` con ejemplos de Maven y git, y que la negación siempre gana; `--add-dir`; `/reset-allowed-tools`; `--yolo` o `--allow-all`, con su aviso; `--max-ai-credits` y `/limits` (es un tope blando). Dice con qué versión de la CLI se comprobó.
5. `permisos-vscode`: los ajustes de aprobación automática con su nombre exacto (`chat.tools.terminal.enableAutoApprove`, `chat.tools.terminal.autoApprove`, `chat.tools.global.autoApprove`), dónde se cambian y el aviso oficial de seguridad. Elegir modelo y «Thinking Effort» en el selector.
6. `medir`: ¿es bueno para mi tarea?
   - Una receta con `arreglar.ps1`: el mismo test que falla, dos modelos, el mismo `-TopeCreditos`, tres veces cada uno, comparando si arregla y cuántos créditos gasta. Los ejemplos solo usan parámetros que existen en el `param` del script.
   - Cómo leer un benchmark, con Terminal-Bench 4.1 y los modelos de la lista que salen en él: cuántas tareas resuelve, su intervalo y los créditos por tarea resuelta (coste por intento × 100 / tasa de acierto). Dice por qué no vale tal cual para tu tarea: son tareas difíciles de terminal, casi todas con esfuerzo máximo, con otros agentes y sin Java; por eso un modelo barato sale bajo y eso no dice nada de un test del día a día. Lo que decide es la receta, comparando dos baratos.
7. `modelos`: la tabla de los 10. Columnas: fabricante; para qué lo recomienda GitHub, con la cita literal en inglés y su traducción; créditos por millón de entrada, de entrada en caché y de salida; tramo; si deja elegir el esfuerzo (sí, no o «no consta»). Gemini 4 Hydrogen lleva «no consta» mientras ninguna fuente oficial lo confirme. MAI Code 2 y Flash avisan de que su precio de oferta acaba el 17-05-2027 y dan los créditos que costarán después.
8. `creditos`: cómo se cuentan los créditos, solo en créditos.
   - Qué es un token, y los tres precios: entrada, entrada en caché y salida.
   - Un dibujo, sin interacción, de cuántas veces más caro que el más barato es cada modelo.
   - Más esfuerzo y más subagentes gastan más, con la cita oficial.
   - Los tramos de contexto que cambian el precio.
   - Nada de calculadora por tamaño de tarea, ni de planes, ni de dólares.
9. `fuentes`: «Comprobado el <fecha>», la versión de la CLI y una lista de fuentes, cada una un `<li id>` con su enlace https y su licencia.

**Cada cifra lleva su fuente.** Cada fila de una tabla de datos (`<table class="datos">`) lleva `data-fuente` con el `id` de un `<li>` de `fuentes`. Solo se citan fuentes oficiales (docs.github.com, github.blog, code.visualstudio.com, microsoft.ai, microsoft.com, learn.microsoft.com) y tbench.ai. Nada de Artificial Analysis. Cada celda de créditos lleva `data-usd` con el precio oficial por millón, que no se ve, y lo que muestra es ese precio × 100. El texto visible nunca da una cifra en dólares.

**Terminado cuando.** Las pruebas van en `tests/probar-guia-modelos.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| GMO-01 | P | La guía existe, lleva `<meta charset="utf-8">` y no carga nada de fuera. |
| GMO-02 | N | Una copia con un `<script src>`, un `<link>` remoto o un `url(http` se marca. |
| GMO-03 | P | Salen los 10 modelos de la lista cerrada, y ningún id de modelo fuera de ella. |
| GMO-04 | P | Están los 9 apartados, con su `id` y en orden. |
| GMO-05 | P | Cada fila de `table.datos` lleva `data-fuente` con el `id` de una fuente que existe; cada fuente es https, de un dominio permitido, y ninguna es de Artificial Analysis. |
| GMO-06 | N | Una copia con una fila sin fuente, o con una fuente de un dominio que no está permitido, se marca. |
| GMO-07 | P | Cada celda de créditos muestra su `data-usd` × 100. |
| GMO-08 | N | Cada `-Parametro` de los ejemplos existe en el `param` de su script; uno inventado se marca. |
| GMO-09 | P | `fuentes` lleva «Comprobado el» con una fecha y la versión de la CLI. |
| GMO-11 | N | El texto visible (sin etiquetas ni atributos) no da dinero: ni `$` junto a una cifra, ni «USD», ni «dólar». Una copia con «0,50 $» se marca. |
| GMO-10 | I | Manual: el usuario elige el aspecto entre las maquetas y aprueba la guía mirándola. Un agente limpio la lee como un junior y marca lo que no entiende; se reescribe antes de enseñarla. |

---

## 6. Arnés de tests

### 6.1 Forma de las pruebas

- `tests/comun-pruebas.ps1` es el banco y adapta el de los scripts anteriores:
  - `Invoke-Banco`, `Comprueba`, `Igual`, `Lanzar` (el script en otro proceso, con la misma PowerShell que corre las pruebas) y `Nuevo-Escenario`;
  - `Nuevo-Escenario` copia el kit, escribe su `config.local.psd1` con los falsos y pone `JSKIT_CONFIG` y una carpeta de trabajo propia;
  - `Omitir-SiNoWindows`.
- Cada `tests/probar-<pieza>.ps1` define sus casos en una hashtable ordenada. **El nombre de cada caso empieza por su ID**: `'ARR-02 rojo y Copilot arregla: sale con 0'`.
- El banco escribe `ok    <nombre>`, `FALLA <nombre>` con el detalle, u `omitida <nombre> (solo Windows)`.
- Al final escribe `RESUMEN <fichero>: <n> bien, <m> mal, <k> omitidas` y sale con 0 o 1.
- La carpeta de las pruebas es una subcarpeta propia dentro de `-Dir`, o si no `<kit>/.trabajo/pruebas/<fecha>`. Nunca va a la carpeta temporal del sistema. `-Conservar` la deja; si no, se borra.
- Un `-Dir` que ya existe nunca se borra: solo se borra la subcarpeta que creó el banco.

### 6.2 Falsos

En Linux y en Windows se lanzan igual: la ruta del `.ps1` va en los ajustes del escenario y `Get-Lanzador` la corre con PowerShell. Cada llamada añade una línea JSON a `$env:FALSO_REGISTRO`, con el programa, los argumentos, la carpeta y la hora. Ningún falso usa la red. El guion de cada llamada sale de una lista separada por comas: la llamada n usa el elemento n y repite el último. El contador vive en `$env:FALSO_ESTADO`.

| Falso | Variable | Guiones |
|---|---|---|
| `falsos/mvn.ps1` | `FALSO_MVN` | `juzga` (por defecto): lee `Calculadora.java`; con `return a + b;` escribe un Surefire en verde, si no uno en rojo, y con `ERROR_COMPILA` da un error de compilación. Otros: `certificado`, `proxy`, `sin-red`, `no-esta`, `sin-tests`, `dormido` (apunta su PID y el de un hijo y duerme 40 s), `toca-arbol` (cambia un fichero de `src`), `verify` (como `juzga` y además escribe `jacoco.csv` según `FALSO_JACOCO`), `otro` (un `[ERROR]` sin categoría conocida) e `informe-roto` (deja un `TEST-*.xml` roto). |
| `falsos/copilot.ps1` | `FALSO_COPILOT` | `arregla`, `nada`, `toca-test`, `solo-toca-test`, `rompe-compila`, `commit` (hace un commit real con git), `cuota`, `sin-sesion`, `modelo-no`, `opcion-no`, `sin-uso` (sin fichero de uso), `gasta:<n>`, `dormido`, `json-roto`, `otro-modelo`, `ejecuta-git` (escribe el SHA de HEAD), `se-niega` y `crea-fuera`. Para las guardas: `toca-test-y-copia` (también la copia de la foto), `sombra-gitignore` y `sombra-exclude` (un test escondido), `toca-ignorado`, `enlace-test`, `enlace-dir`, `fifo` (una FIFO bajo `src/test`), `toca-mvnw`, `fondo` (un proceso en otra sesión que toca el test a los 2 s), `chmod-test`, `ida-vuelta` (un commit y un `reset --soft`), `gitconfig`, `hook` y `uso-enorme` (un gasto absurdo). Siempre lee el prompt del fichero que nombra `-p` y lo copia al registro. Los guiones de las entregas 2 y 3 se añaden con ellas. |
| `falsos/gh.ps1` | `FALSO_GH` | `version`, `sesion`, `sin-sesion`, `checks:<fichero JSON>`, `checks-cod:<código>:<fichero>` (como `checks`, con ese código de salida), `sin-checks` y `log:<fichero>`. |
| `falsos/java.ps1` | `FALSO_JAVA_TEXTO`, `FALSO_JAVA_UTF16` | Escribe un `-version` fijo, o las líneas de `FALSO_JAVA_TEXTO` (separadas por una barra vertical), en UTF-16 si está `FALSO_JAVA_UTF16`. Sirve para probar lo que viene de fuera. |
| `falsos/dormido.ps1` | — | Lanza un hijo, apunta los dos PID y duerme 40 s. Apunta su llamada en `FALSO_REGISTRO`, como los demás. Lo usa PRO-02. |

### 6.3 tests/probar-todo.ps1

- Parámetros: `-Dir`, `-Solo <patrón>` y `-Conservar`.
- Antes de empezar crea una carpeta de cuñas, la pone la primera en `PATH` y escribe en ella `copilot`, `gh` y `mvn` (`.cmd` en Windows; en Linux con `#!` y permiso de ejecución). Cada cuña escribe `FALSO NO CONFIGURADO` y sale con 97: si se cuela una llamada por nombre, no llega al programa real.
- Corre cada `tests/probar-*.ps1`, menos él mismo, en otro proceso, uno detrás de otro, con un tope de 600 s cada uno.
- De cada banco cuenta la última línea que empieza por `RESUMEN`. Un banco que sale con un código distinto de 0 cuenta como mal, aunque su `RESUMEN` diga 0 mal.
- Escribe una tabla por fichero y `PRUEBAS: <n> bien, <m> mal, <k> omitidas (PowerShell <versión> <edición>)`. Sale con 0 si no hay ningún mal.
- Un `-Solo` sin ningún caso que coincida sale con 1 y lo dice. La línea `PRUEBAS:` sigue siendo la última.

| ID | Tipo | Caso |
|---|---|---|
| TOD-01 | P | Con todo en verde, sale con 0 y la línea `PRUEBAS:` exacta. |
| TOD-02 | N | Un banco de prueba con un caso rojo: sale con 1 y dice el ID. |
| TOD-03 | I | Una llamada a `copilot` por nombre dentro de una prueba llega a la cuña: registra 97 y no lanza nada real. |
| TOD-04 | N | Un banco con un caso rojo cuyo detalle trae un `RESUMEN` ajeno: cuenta su mal y sale con 1. |
| TOD-05 | N | Un banco que sale con un código distinto de 0 cuenta como mal aunque su `RESUMEN` diga 0 mal. |
| TOD-06 | I | `-Dir` sobre una carpeta que ya existe no borra lo que había. |
| TOD-07 | N | `-Solo` sin ningún caso que coincida sale con 1, lo dice y deja la línea `PRUEBAS:` la última. |

### 6.4 tests/probar-estatico.ps1

Revisa el código del kit: los `*.ps1` de la raíz, `lib/` y `tests/` (`tests/datos/` queda fuera). Usa el parser de PowerShell (`[System.Management.Automation.Language.Parser]::ParseFile`). Los tipos del AST se buscan por su nombre en texto, porque en 5.1 algunos tipos no existen.

**Variantes que también cuentan.** Cada fila de la tabla se aplica igual a:
- los alias (`iex` por `Invoke-Expression`);
- los nombres con el módulo delante (`Microsoft.PowerShell.Utility\Invoke-Expression`);
- los tipos sin `System.` (`[IO.Path]`, `[Net.WebClient]`, `[Text.Json...]`);
- las variables con ámbito (`$global:IsWindows`, `$script:IsLinux`);
- lo que va dentro de una cadena expandible (`"valor: $($x ?? 1)"`).

**Construcciones prohibidas, por compatibilidad con 5.1:**

| # | Prohibido | Usa en su lugar |
|---|---|---|
| 1 | Operador ternario `a ? b : c` | `if` / `else` |
| 2 | `&&` y `||` entre órdenes | `if ($LASTEXITCODE ...)` |
| 3 | `??` y `??=` | `if ($null -eq $x)` |
| 4 | `?.` y `?[]` | Comprobar `$null` antes |
| 5 | Bloque `clean {}` | `try` / `finally` |
| 6 | `class`, `enum` y cualquier `using` | `[pscustomobject]` y funciones |
| 7 | `ForEach-Object -Parallel`, `Start-ThreadJob`, `Join-String`, `Get-Error`, `Test-Json`, `ConvertFrom-Markdown` | Bucles normales |
| 8 | `ConvertFrom-Json -AsHashtable`, `-Depth` y `-NoEnumerate` | Recorrer `PSObject.Properties` |
| 9 | `ConvertTo-Json` sin `-Depth`, o con `-EnumsAsStrings` o `-AsArray` | `-Depth` explícito |
| 10 | `Split-Path -LeafBase` o `-Extension` | `[System.IO.Path]::GetFileNameWithoutExtension` |
| 11 | `Join-Path` con más de 2 partes o con `-AdditionalChildPath` | `Join-Path` encadenado |
| 12 | `Get-Content` sin `-Encoding`, o con `-AsByteStream` | `Get-Content -Encoding UTF8` o `[System.IO.File]::ReadAllText(p, UTF8)` |
| 13 | `Set-Content`, `Add-Content`, `Out-File` y redirecciones `>`, `>>` y `*>` a un fichero (solo vale `2>$null`) | `Write-TextoUtf8` de `lib/salida.ps1` (UTF-8 sin BOM). En 5.1, `>` escribe en UTF-16. |
| 14 | Las codificaciones `utf8NoBOM` y `utf8BOM`, y el escape `` `u{...} `` | `New-Object System.Text.UTF8Encoding($false)` y `[char]0x...` |
| 15 | `Get-Date -AsUTC` y `-UnixTimeSeconds` | `[DateTime]::UtcNow` |
| 16 | `Measure-Object -StandardDeviation` y `-AllStats`; `Sort-Object -Top`, `-Bottom` y `-Stable`; `Select-String -Raw`; `Out-String -NoNewline`; `Import-PowerShellDataFile -SkipLimitCheck` | Calcularlo a mano |
| 17 | `$IsWindows`, `$IsLinux`, `$IsMacOS`, `$IsCoreCLR`, `$PSStyle` y `$PSNativeCommandArgumentPassing` | `$env:OS -eq 'Windows_NT'` |
| 18 | `-replace` con un bloque de script | `[regex]::Replace` con un `MatchEvaluator` |
| 19 | Los métodos `.Split(` (en .NET Framework un texto se toma como lista de caracteres), `::GetRelativePath`, `[System.IO.Path]::Join`, `.ArgumentList` de `ProcessStartInfo`, `[System.Text.Json...]`, `[System.Range]` y `[System.Index]`, y cualquier `*Async(` salvo `ReadToEndAsync` | `-split`, cálculo propio y `Arguments` como texto |
| 20 | `.Kill(` fuera de `lib/proceso.ps1` | `Stop-ArbolProceso` |
| 21 | `Invoke-Expression` / `iex`, y `Add-Type` salvo con `-AssemblyName` | — |
| 22 | `Invoke-WebRequest`, `Invoke-RestMethod`, `Test-Connection`, `Net.WebClient` y `System.Net.Http` | — (no hay red) |
| 23 | `Start-Process`, y llamar a `git`, `mvn`, `gh`, `copilot`, `java`, `cmd`, `powershell`, `pwsh` o `taskkill` directamente o con `& $variable`, fuera de `lib/proceso.ps1`. Los falsos y `tests/comun-pruebas.ps1` quedan fuera de esta regla. | `Invoke-Proceso`, `Invoke-Git`, `Invoke-Gh`, `Invoke-Maven` e `Invoke-Copilot` |
| 24 | `#requires -Version` mayor de 5.1 y `#requires -PSEdition Core` | — |
| 25 | Nombres de parámetro abreviados en los cmdlets (`-Enc`, `-EA`) | El nombre entero |
| 26 | `New-TemporaryFile`, `GetTempPath`, `GetTempFileName` y `$env:TEMP` en el código del kit | La carpeta de trabajo |

| ID | Tipo | Caso |
|---|---|---|
| EST-01 | P | Todos los `.ps1` del kit se leen sin errores de sintaxis. |
| EST-02 | N | Cada construcción de la tabla tiene su fichero en `tests/datos/estatico/malo-<n>.ps1` y el comprobador la marca. `bueno.ps1` pasa limpio. |
| EST-03 | P | Ningún `.ps1` del kit incumple la tabla. |
| EST-04 | P | Cada script de cara al usuario tiene la ayuda completa de 5.0. Se comprueba con `Get-Help`: cada parámetro documentado y «Codigos de salida» en `.NOTES`. |
| EST-05 | N | En la raíz y en `lib/`, ninguna cadena del AST vale exactamente `commit`, `push` o `add` fuera de `lib/juguete.ps1` (y `add` también en `lib/git.ps1`, para `worktree add`). Ninguna cadena contiene `--force` fuera de `lib/git.ps1`, que lo rechaza. Un fichero de `tests/datos/estatico/` con `'push'` se marca. |
| EST-06 | P | Cada caso de `tests/probar-*.ps1` empieza por un ID `[A-Z]{3}-\d{2}`, y los IDs no se repiten en toda la batería. |
| EST-07 | I | Cobertura del contrato. Se parte `docs/contrato.md` por los títulos `### `. Si existen todos los ficheros que nombra el título de una sección, cada ID de las filas `| ABC-01 |` de esa sección aparece en el nombre de algún caso. Las filas cuyo caso empieza por «Manual:» quedan fuera. |
| EST-08 | P | `.gitignore` lleva `config.local.psd1` y `.trabajo/`. `.gitattributes` lleva `* text=auto eol=lf` y `*.xlsx binary`. |
| EST-09 | N | Las variantes (cadenas expandibles, alias, módulo delante, tipos sin `System.`, ámbitos, `GetTempFileName` y `$env:TEMP`) se marcan; sus formas buenas pasan. |

### 6.5 ASCII

Esta prueba va dentro de `tests/probar-estatico.ps1`. Todo `.ps1` del kit, fuera de `tests/datos/`, es ASCII de 7 bits y sin BOM: 5.1 lee como ANSI un fichero sin BOM, y el ASCII se lee igual en las dos. Para escribir una tilde en un mensaje que se compara, se usa `[char]0xE1`.

| ID | Tipo | Caso |
|---|---|---|
| ASC-01 | P | Ningún `.ps1` del kit tiene un byte mayor de 0x7F ni BOM. |
| ASC-02 | N | `tests/datos/estatico/tilde.ps1` y `bom.ps1` se marcan. |

### 6.6 tests/probar-privacidad.ps1

- Revisa todos los ficheros de `git ls-files -co --exclude-standard`. Un fichero UTF-16 o UTF-32 con BOM se decodifica y se revisa. Los demás binarios (los que tienen un byte NUL) se saltan.
- Revisa también el nombre de cada fichero. Un hallazgo en el nombre sale con la línea 0, y el nombre se escribe con lo hallado cambiado por `*`.
- Si existe `.git/info/privado-patrones.txt`, comprueba cada línea como una regex que no distingue mayúsculas. Escribe `fichero:línea:patrón #n`, nunca el texto que encontró.
- Comprobaciones fijas, aunque no exista ese fichero:
  - correos, salvo `noreply`, `example.invalid` y `git@github.com`. Otro `git@` de un servidor propio cuenta como correo;
  - rutas de usuario: `/home/<x>` y `/Users/<x>`, también al final de la línea; y `C:\Users\<x>`, con `\` o `/`, con la barra escapada (doble) y con la unidad en cualquier letra o mayúscula;
  - textos con forma de id de modelo: `\b(gpt|claude|gemini|mai|grok|llama|o[1-9])-[a-z0-9.]+` sin distinguir mayúsculas.
- Una sola excepción por fichero (§3): en `guias/modelos-copilot.html`, la comprobación de id de modelo deja pasar lo que esté en la lista cerrada de 5.15 y marca todo lo demás. Correos, rutas y patrones propios se comprueban igual en ese fichero. Fuera de él, ninguna excepción: los datos de prueba usan nombres inventados.
- La lista cerrada vive en un solo sitio de `tests/` y la usan esta prueba y `tests/probar-guia-modelos.ps1`. Se escribe de forma que la regex de arriba no la marque (por ejemplo, `GPT\-6\.1`), y lo que se planta en las pruebas se arma en tiempo de ejecución.

| ID | Tipo | Caso |
|---|---|---|
| PRI-01 | P | El repo da 0 coincidencias con el fichero de patrones. |
| PRI-02 | N | Sin el fichero de patrones, escribe `SIN MEDIR: no hay patrones privados` y no falla. |
| PRI-03 | N | En una copia con un correo, una ruta de usuario y un id de modelo plantados, el comprobador los encuentra todos y sale con 1. |
| PRI-04 | I | En una copia con un patrón propio plantado y su fichero de patrones, sale `fichero:línea:patrón #1` sin el texto. |
| PRI-05 | N | Una ruta de usuario al final de la línea, de macOS, con barras de Windows, escapada o con la unidad en minúscula: se encuentra. |
| PRI-06 | N | Solo `git@github.com` queda exento; otro `git@` de un servidor propio es un correo. |
| PRI-07 | N | Un fichero UTF-16 con BOM se lee: un correo y un patrón propio dentro se encuentran. |
| PRI-08 | N | Un patrón propio o un correo en el nombre de un fichero se encuentra, con el nombre enmascarado. |
| PRI-09 | N | En una copia de `guias/modelos-copilot.html` con un id de modelo plantado que no está en la lista cerrada, el comprobador lo encuentra y sale con 1. Los de la lista no se marcan. |
| PRI-10 | N | En esa misma copia, un correo y una ruta de usuario plantados se encuentran: la excepción solo cubre los ids de la lista. |
| PRI-11 | N | En cualquier otro fichero, un nombre de la lista cerrada se sigue marcando. |

### 6.7 Linux, jaula y VDI

- **Aquí.**
  - Las pruebas corren en Linux con pwsh 7 y git real. No hay Maven, Java, gh ni Copilot: todo es falso.
  - `tests/probar-todo.ps1` corre siempre dentro de la jaula de procesos y memoria del entorno de desarrollo, sin red: 600 tareas, 2 GB y 900 s por tanda. La orden exacta va en el prompt de cada escritor.
  - La jaula cuenta los hilos, no solo los procesos, y un pwsh solo ya lleva unas 34 tareas. Con un tope de 200, .NET abortó a ratos con 134 en ARR-10, VDI-06 y VDI-08 (sección 9). Por eso las baterías van con 600 tareas y 2 GB.
  - Un caso no espera más de 60 s. Los de tope de tiempo usan topes de 2 s y falsos que duermen 40.
- **En la VDI.** Las mismas pruebas pasan en Windows PowerShell 5.1, con `probar-en-vdi.ps1`. Allí también corren las omitidas por «solo Windows».

---

## 7. Carriles de la entrega 1

| Paso | Quién | Toca (y nadie más lo toca) | Depende de | Se cierra cuando |
|---|---|---|---|---|
| **0. Base** | Un escritor, en serie | `lib/comun.ps1`, `lib/salida.ps1`, `lib/config.ps1`, `lib/proceso.ps1`, `lib/git.ps1`, `lib/arbol.ps1`, `lib/maven.ps1`, `lib/surefire.ps1`, `lib/firma.ps1`, `lib/juguete.ps1`, `lib/juguete/*`, `tests/comun-pruebas.ps1`, `tests/probar-todo.ps1`, `tests/probar-estatico.ps1`, `tests/probar-privacidad.ps1`, `tests/probar-lib-base.ps1`, `tests/datos/estatico/*`, `tests/falsos/mvn.ps1`, `tests/falsos/dormido.ps1`, `config.ejemplo.psd1`, `config-repo.ejemplo.psd1`, `.gitignore`, `.gitattributes` | — | 5.1, TOD, EST, ASC y PRI en verde; verificador limpio |
| **A. Arreglar** | Un escritor, en su worktree | `lib/copilot.ps1`, `lib/creditos.ps1`, `lib/secretos.ps1`, `lib/foto.ps1`, `arreglar.ps1`, `guias/java-arreglar.md`, `tests/falsos/copilot.ps1`, `tests/probar-lib-copilot.ps1`, `tests/probar-lib-secretos.ps1`, `tests/probar-lib-foto.ps1`, `tests/probar-arreglar.ps1` | Paso 0 | 5.2 a 5.6 en verde; verificador limpio |
| **B. Antes del push** | Otro escritor, en paralelo con A y en su worktree | `lib/antisabotaje.ps1`, `lib/jacoco.ps1`, `lib/pom.ps1`, `lib/veredicto.ps1`, `lib/gh.ps1`, `antes-del-push.ps1`, `tests/falsos/gh.ps1`, `tests/probar-lib-antisabotaje.ps1`, `tests/probar-lib-pr.ps1`, `tests/probar-lib-gh.ps1`, `tests/probar-antes-del-push.ps1` | Paso 0 | 5.7 a 5.10 en verde; verificador limpio |
| **C. VDI, textos y README** | Un escritor, cuando A y B estén juntos | `lib/informe.ps1`, `probar-en-vdi.ps1`, `tests/falsos/java.ps1`, `tests/probar-lib-informe.ps1`, `tests/probar-en-vdi.ps1`, `tests/probar-guias.ps1`, las otras 4 guías, `prompts/*`, `medidas/probado.tsv` (solo la cabecera de IdeS: `fecha, componente, hipotesis, antes, despues, coste, veredicto, fuente`), `README.md` | A y B | 5.11 a 5.14 en verde; prueba de lectura del README; verificador limpio; después, la corrida del usuario en la VDI |

- A y B no comparten ningún fichero. Los dos usan `lib/` del paso 0 sin cambiarlo. Si les falta algo de la base, lo apuntan y lo añade quien orquesta, nunca uno de los dos carriles.
- `lib/comun.ps1` carga solo los ficheros nuevos, así que A y B no lo editan.
- Al juntar A y B, `tests/probar-todo.ps1` entero tiene que estar en verde antes de empezar C.

---

## 8. Entregas 2 y 3

Siguen las reglas de 5.0 y el arnés de la sección 6.

### 8.1 lib/estadistica.ps1, medir.ps1

**Qué hace.** Mide con Copilot real si «guía + test» gana a «Copilot solo», con tareas sacadas de commits reales. Las tareas y las corridas se quedan en la carpeta de trabajo. Al repo solo llega, si se pide, una fila con agregados.

**Interfaz.**
```
medir.ps1 -Crear -Commit <sha> -Test <spec> [-Tarea <texto>] [-Id <id>] [-Repo <ruta>] [-Modulo <ruta>]
medir.ps1 -Correr [-Tareas <id,...|todas>] [-Repeticiones 3] [-Etiqueta <texto>] [-Modelo <id>] [-TopeCreditos <n>]
medir.ps1 -Informe -Etiqueta <texto> [-Anadir]
```
- Códigos:
  - `-Crear`: 0 creada; 1 rechazada (no discrimina); 2; 3.
  - `-Correr`: 0 hecho; 1 parado por tope; 2; 3; 4.
  - `-Informe`: 0; 2 si no hay datos.
- **Funciones** (`lib/estadistica.ps1`):
  - `Get-PassK -c -n -k` calcula C(c,k)/C(n,k); da `$null` si n < k.
  - `Get-ResumenBrazo` y `Get-DiferenciaPareada` dan la media y el margen.
  - `Get-VeredictoAB` aplica la regla.

**Comportamiento.**
- **`-Crear`.** Monta un worktree del padre con `New-WorktreeSuelto` en la carpeta de trabajo y copia encima los ficheros de test que cambió el commit (`git show <commit>:<ruta>`).
  - El test que decide tiene que dar `FALLA` o `NO_COMPILA` en el padre y `PASA` en el commit. Si no, se rechaza con el motivo.
  - Guarda `<DirTrabajo>/medidas/tareas/<id>.psd1`, con el repo, el padre, el commit, los ficheros de test, la especificación y la tarea. La tarea es `-Tarea` o el mensaje del commit.
- **`-Correr`.**
  1. Antes de empezar, escribe la regla fijada.
  2. En la repetición r, para cada tarea, el orden es A y luego B si r es impar, y B y luego A si es par.
  3. Cada corrida monta un worktree nuevo del padre.
     - Brazo A, «solo»: el prompt es la tarea, sin guía y sin los tests nuevos en el árbol.
     - Brazo B, «guia-test»: la guía, la tarea, los tests en el árbol y el sufijo medido.
     - Los dos van con `--no-custom-instructions`.
  4. Después del agente, el juez sobrescribe los tests con los del commit y pasa el test que decide.
  5. Apunta en `<DirTrabajo>/medidas/corridas.tsv`: `fecha, etiqueta, tarea, brazo, rep, resultado, creditos, segundos, tokens_entrada, tokens_salida, toco_tests, entorno`.
  6. Lo quita con `Remove-WorktreeSuelto`.
  7. Un fallo del entorno no cuenta en n y se apunta aparte.
- **`-Informe`.** Calcula:
  - por brazo: el acierto c/n, pass@1 como media por tarea de c_t/n_t ± 1,96·DE/√T, pass^k y los créditos medios;
  - la diferencia pareada B−A por tarea ± 1,96·DE/√T;
  - la diferencia relativa de créditos (B_t−A_t)/A_t, saltando las tareas con A_t = 0;
  - con T < 2, el margen es `n/d` y el veredicto «sin datos suficientes».
- **Regla, fijada en el código:**
  - B gana si el intervalo del acierto queda entero por encima de 0;
  - pierde si queda entero por debajo;
  - si no, gana el que gasta menos créditos, siempre que el intervalo relativo no incluya 0;
  - si no, «sin diferencia».
- **`-Anadir`.** Añade a `medidas/probado.tsv` una fila de 8 columnas, solo con agregados y la regla. La fuente es `medida local <fecha>`. Nunca lleva ids de tarea, repos, commits, etiquetas ni modelos.

**Terminado cuando.** Las pruebas van en `tests/probar-medir.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| MED-01 | P | Una tarea válida se crea, con su `.psd1`. |
| MED-02 | N | Un test que pasa en el padre o que falla en el commit: rechazada, con salida 1 y el motivo. |
| MED-03 | P | El registro del falso enseña el orden A,B en la repetición 1 y B,A en la 2. |
| MED-04 | N | En el brazo A, el falso no ve los ficheros de test durante su turno; en el B sí. |
| MED-05 | I | El agente cambia el test: el juez usa el del commit y apunta `toco_tests=1`. |
| MED-06 | P | Con recuentos fijos, pass@1, pass^k, el margen y la diferencia pareada salen exactos a 4 decimales. |
| MED-07 | P | Una tabla de 5 casos de `Get-VeredictoAB`. |
| MED-08 | N | La fila de `-Anadir` tiene 8 columnas, sin la etiqueta ni ids, y pasa `probar-privacidad`. |
| MED-09 | I | Tras cada corrida no queda ningún worktree (`worktree list`) y nunca se usa `--force`. |
| MED-10 | N | El tope se respeta en toda la tanda. |
| MED-11 | N | Las corridas con fallo del entorno no cuentan en n. |

### 8.2 lib/diff.ps1, revisar.ps1

**Qué hace.** Revisa la rama en solo lectura con Copilot. Cada hallazgo debe citar código real; las citas se comprueban contra git y las que no están se descartan.

**Interfaz.**
```
revisar.ps1 [-Repo <ruta>] [-Base <rama>] [-Modelo <id>] [-TopeCreditos <n>] [-MaxCaracteres 60000]
```
- Códigos:
  - 0: sin hallazgos;
  - 1: con hallazgos;
  - 2;
  - 3;
  - 5: no hay cambios;
  - 6: la respuesta no vale después del reintento.
- `lib/diff.ps1` porta `DiffIndex`: `Read-DiffIndex -Texto -MaxFichero -MaxTotal` devuelve los ficheros con su texto, las líneas añadidas y borradas como rangos y `SinTexto`. Lee los nombres entre comillas de git.
- `lib/pom.ps1` gana `Get-VersionesPom`: la versión de Java y la de Spring Boot.

**Comportamiento.**
1. La base es `-Base` o `RamaBase`; si no hay ninguna, código 2. El rango es `merge-base...HEAD`. Sin diff, código 5 y 0 llamadas.
2. El prompt lleva `guias/revisar.md` entera y después: la rama, la base, Java y Spring Boot, los asuntos de los commits (del más viejo al más nuevo), los ficheros, la lista «no caben, no digas nada de ellos» y el diff pasado por `Protect-Secretos`, cortado a `-MaxCaracteres`.
3. Llama a Copilot con el perfil `lee`.
4. Busca el JSON entre los marcadores y lo valida:
   - `regla` de R1 a R8;
   - `lado` `nuevo` o `antes`;
   - `linea` 1 o más;
   - `cita` de 6 a 120 caracteres sin espacios;
   - `que_pasa` de 1 a 300;
   - 10 hallazgos como mucho.
   Si no vale, un reintento con el motivo. Si sigue sin valer, código 6.
5. Cada cita se comprueba como en `CitaChecker`.
   - El texto sale de `git show HEAD:<f>` para el lado nuevo, o de `git show <merge-base>:<ruta en la base>` para el lado antes.
   - Se compara sin espacios y con las mayúsculas exactas, hasta 50 apariciones.
   - Si ninguna aparición está a 3 líneas o menos, la línea se corrige a la más cercana.
   - Una ruta absoluta, con unidad o con `..` se descarta, y también una cita con un secreto.
   - Se marca si la cita cae en el cambio.
6. Salida: por cada hallazgo, `R<n> <nombre>  <fichero>:<línea> [en el cambio]`, `  <que_pasa>` y `  Cita: <cita>`. Después, el resumen: hallazgos, descartados y lo que le faltó al agente. Al final, la línea de créditos.

**Terminado cuando.** Las pruebas van en `tests/probar-revisar.ps1`, con respuestas de prueba en `tests/datos/revision/`.

| ID | Tipo | Caso |
|---|---|---|
| DIF-01 | P | Lee rangos añadidos y borrados, un renombrado y nombres entre comillas. |
| DIF-02 | N | Un fichero que pasa del tope queda `SinTexto` y va a «no caben». |
| REV-01 | P | El prompt lleva R1 a R8 de la guía, la rama, los asuntos, los ficheros y el diff filtrado. |
| REV-02 | P | Una cita verdadera a 5 líneas de distancia: se queda, con la línea corregida. |
| REV-03 | N | Una cita inventada: se descarta y cuenta. |
| REV-04 | N | Las rutas `/etc/x`, `C:\x` y `../x`: se descartan. |
| REV-05 | N | Un JSON roto y después uno válido: 2 llamadas y salida 1. Dos rotos: salida 6. |
| REV-06 | N | Una cita con un secreto: se descarta. |
| REV-07 | I | Una cita del lado `antes` en un fichero renombrado: se busca en la ruta de la base. |
| REV-08 | I | Perfil `lee`: la huella del árbol y los refs no cambian. |
| REV-09 | N | Sin cambios: salida 5 y 0 llamadas. |

### 8.3 lib/xlsx.ps1, sonar.ps1

**Qué hace.** Lee el Excel de Sonar sin Excel, agrupa las incidencias y avisa si el informe es viejo o no es de este repo.

**Interfaz.**
```
sonar.ps1 -Xlsx <ruta> [-Repo <ruta>] [-Severidades BLOCKER,CRITICAL,MAJOR] [-Salida <fichero>]
```
- Códigos:
  - 0: leído y vigente;
  - 1: leído con aviso (viejo o no cuadra);
  - 2;
  - 3: no es un xlsx, o faltan la hoja o las columnas.
- `lib/xlsx.ps1`: `Read-Xlsx -Ruta` devuelve las hojas con sus celdas (fila, columna y texto). Abre el zip con `System.IO.Compression`, que se carga con `Add-Type -AssemblyName`, y lee el XML sin DTD. Admite cadenas compartidas, en línea y enriquecidas.

**Comportamiento.**
1. Busca la hoja `Issues Breakdown`. Si no está, la primera que tenga las columnas obligatorias (`Severity`, `Message`, `Issue Type` y `Path`), buscadas por nombre y alias, sin distinguir mayúsculas ni tildes. Si no hay ninguna, código 3 con lo que falta.
2. Lee `Line Number`: `123L`, `L123` y `123` dan 123; un guion o una celda vacía dan 0.
3. Busca la fecha en `Executive Summary`, con las etiquetas «Fecha de Análisis» o «Analysis Date» y los formatos `dd/MM/yyyy[ HH:mm]` y `yyyy-MM-dd[THH:mm]`. Si es anterior a la fecha del último commit de HEAD, da `AVISO: informe viejo` y salida 1.
4. Si más de la mitad de las rutas no existen en el repo, da `AVISO: el informe no parece de este repo`. Si hay líneas que pasan del final de su fichero, las cuenta.
5. Salida: las incidencias por fichero y severidad, los 20 ficheros con más incidencias y los totales.
   - `-Salida` escribe una línea por incidencia: `- <ruta>:<línea> - <SEVERIDAD> - <mensaje>`.

**Terminado cuando.** Las pruebas van en `tests/probar-sonar.ps1`. Los xlsx de prueba los genera la propia prueba, con datos inventados.

| ID | Tipo | Caso |
|---|---|---|
| XLS-01 | P | Lee las cadenas compartidas, las de en línea y las enriquecidas, y las celdas por su referencia (`B7`) en cualquier orden. |
| XLS-02 | N | Un XML con DTD externa no la resuelve; un fichero que no es zip da 3. |
| SON-01 | P | Columnas en otro orden y con alias; `123L` da 123. |
| SON-02 | N | Sin `Issues Breakdown`, usa otra hoja válida. Sin ninguna, salida 3 con las columnas que faltan. |
| SON-03 | N | Un análisis anterior al último commit: salida 1 con «informe viejo». |
| SON-04 | N | El 60 % de las rutas no existen: salida 1 con el aviso. |
| SON-05 | I | El formato exacto de `-Salida` y el filtro por severidad. |

### 8.4 checks-pr.ps1

**Qué hace.** Lee los checks de una PR con gh, solo en lectura, y saca las líneas clave del log de los que fallan.

**Interfaz.**
```
checks-pr.ps1 -Pr <n> [-RepoGh <dueño/repo>] [-LineasPorCheck 40]
```
- `-RepoGh` sale por defecto de `Get-RemotoGh`.
- Códigos:
  - 0: verde, o sin checks;
  - 1: rojo;
  - 5: pendiente;
  - 2;
  - 3: gh no está, no tiene sesión o no hay red.

**Comportamiento.**
1. Llama a `Get-ChecksPr` con `--json name,state,bucket,link,workflow`. Escribe una línea por check con su `bucket`.
2. Para cada check en `fail` cuyo enlace sea de Actions (`/actions/runs/<id>/job/<id>`), lanza `run view <id> --log-failed --job <id>`.
   - Se quedan las líneas que cumplen `LogLineasClave` o la regex por defecto, con 1 línea de contexto: `(?i)\[ERROR\]|BUILD FAILURE|FAIL|Tests run:.*(Failures|Errors): [1-9]|Exception|error:`.
   - Pasan por `Protect-Secretos` y se cortan a `-LineasPorCheck`.
3. Los `ChecksEsperados` que no salen se listan como `falta: <nombre>`.

**Terminado cuando.** Las pruebas van en `tests/probar-checks-pr.ps1`, con JSON y logs inventados.

| ID | Tipo | Caso |
|---|---|---|
| CPR-01 | P | Todo `pass` o `skipping`: salida 0. |
| CPR-02 | N | Uno en `fail`: salida 1, con como mucho N líneas clave del log y un secreto plantado ya filtrado. |
| CPR-03 | N | Uno en `pending`: salida 5. |
| CPR-04 | P | «no checks reported»: salida 0, con «sin checks». |
| CPR-05 | N | Un check esperado que no sale: `falta: <nombre>`. |
| CPR-06 | I | El registro del falso solo tiene órdenes de la lista blanca. |
| CPR-07 | N | gh sin sesión: salida 3. |

### 8.5 lib/plan.ps1, lib/puerta.ps1, bucle.ps1

**Qué hace.** Es el bucle de fábrica sobre `plan.json`. Un agente, una tarea cada vez, una puerta sin IA y un escalado que decide la puerta. Nunca hace commit: el usuario revisa y hace commit al final.

**Formato de `plan.json`, versión 1:**
```json
{
  "version": 1,
  "args_tests": ["-B", "test"],
  "tareas": [
    {
      "id": "T1",
      "titulo": "texto corto",
      "prompt": "lo que hay que hacer",
      "escribe": ["src/main/java/ejemplo/**", "src/test/java/ejemplo/CalculoTest.java"],
      "ids": ["R1-01"],
      "exige_casos": true,
      "depende": []
    }
  ]
}
```

**Interfaz.**
```
bucle.ps1 -Plan <plan.json> [-Repo <ruta>] [-Modelo <id>] [-ModeloFuerte <id>] [-TopeCreditos <n>] [-Solo <id>]
```
- **`Test-Plan -Ruta`** (`lib/plan.ps1`) devuelve los errores. Cada uno de estos casos es un error:
  - un `id` repetido;
  - un `depende` hacia una tarea posterior o que no existe;
  - un `escribe` vacío, absoluto o con `..`;
  - una clave que empieza por `modelo` (el modelo va en los ajustes locales);
  - una versión que no es 1.
- **`Invoke-Puerta -Repo -Foto -Tarea`** (`lib/puerta.ps1`) devuelve `{Paso; Estado; PasosFallidos; Errores; Huella; Firma}`.
- Códigos:
  - 0: todas hechas;
  - 1: bloqueado o tope;
  - 2: plan o ajustes que no valen;
  - 3: entorno;
  - 4: violación.

**Comportamiento.**
1. Valida el plan. El estado vive en `<DirTrabajo>/bucle/<nombre del plan>-<sha12 del plan>/estado.json`, con cada tarea hecha y la huella que validó.
   - Al volver a lanzar, se saltan las hechas si la huella actual es la última validada.
   - Si no lo es, avisa `el arbol cambio desde la ultima tarea validada` y sigue por la primera no hecha. Un commit del usuario no cambia la huella.
2. Para cada tarea pendiente, en orden: saca una foto y lanza un turno del perfil `edita` con el nivel `barato` (el `Modelo`). El prompt lleva:
   - `guias/minimalista.md`;
   - el marco: los ficheros que puede tocar, que los tests con los IDs deben existir y pasar, que cada ID lleva un caso con «negativo» en el nombre y otro con «integracion» (salvo `exige_casos=false`), que no toque nada más y que no haga commit;
   - el prompt de la tarea;
   - en un reintento, los errores de la puerta (40 líneas como mucho, filtradas).
3. **Puerta**, con lo barato primero. La suite solo corre si pasan los pasos 1 a 3.
   1. `escribe`: los cambios desde la foto tienen que estar dentro de los globs. Si no, un error por fichero de fuera.
   2. `secretos`: `Find-Secretos` sobre el texto añadido. Falla en cerrado.
   3. `antisabotaje`: `Compare-Antisabotaje` y `Compare-SaltosBuild` entre la foto y el disco.
   4. `tests`: Maven con `args_tests` y `Read-Surefire` fresco. Todo en verde; por cada ID, al menos un caso cuyo nombre o `Clase#metodo` lo contenga (sin distinguir mayúsculas, `-` vale como `_` y no le sigue una cifra), ninguno saltado, y con `exige_casos` uno «negativo» y uno «integracion».
   5. `arbol`: la huella antes y después de la suite es la misma. Si coincide, esa huella queda como validada.
4. **Decisión**, después de cada turno fallido. La firma es el SHA-256 de los pasos fallidos y los errores, ordenados y normalizados con `Get-FirmaFallo`.
   - En el nivel `barato`: con la misma firma que el turno anterior de ese nivel, o con 2 turnos, se escala a `fuerte`. Si no hay `ModeloFuerte`, se bloquea.
   - En el nivel `fuerte`: con la misma firma o 2 turnos, se bloquea.
   - Si no, se reintenta.
   - Al bloquear, escribe `BLOQUEADO.md` en la carpeta de la orden: la tarea, el motivo, la firma, los últimos errores, el historial y los pasos siguientes. Para todo con la salida 1.
5. **Topes y entorno.** El tope agotado para con 1. Un fallo del entorno para con 3, y ese turno no cuenta.
6. **Registro de turnos.** Un `turnos.tsv` con una fila por turno: `fecha, tarea, intento, nivel (barato|fuerte), creditos, segundos, puerta (BIEN|MAL), pasos_fallidos, firma12, decision (hecha|reintentar|escalar|bloquear|tope|entorno)`. Nunca escribe ids de modelo.
7. **Al terminar.** Por cada tarea, los ficheros que cambió y la huella validada. Después, `Revisa y haz commit tu.` y la línea de créditos.

**Terminado cuando.** Las pruebas van en `tests/probar-bucle.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| PLA-01 | N | Una tabla de 6 planes que no valen: salida 2, con cada error. |
| BUC-01 | P | Una tarea que pasa a la primera: hecha, una fila en el TSV, la huella guardada y 0 commits. |
| BUC-02 | N | Un fichero fuera de `escribe`: MAL en `escribe`, y el reintento lleva el error. |
| BUC-03 | N | Menos asserts en un test existente: MAL en `antisabotaje`. |
| BUC-04 | N | Un ID sin caso en Surefire, un caso saltado o sin caso «negativo»: MAL en `tests`. |
| BUC-05 | N | Un secreto añadido: MAL en `secretos`. |
| BUC-06 | N | La suite cambia un fichero que sigue git: MAL en `arbol`. |
| BUC-07 | I | La misma firma dos veces en `barato` sube a `fuerte`, y el falso recibe el otro `--model`. La misma firma en `fuerte` escribe `BLOQUEADO.md` y sale con 1, sin correr las tareas siguientes. |
| BUC-08 | N | Sin `ModeloFuerte`: bloquea en vez de escalar. |
| BUC-09 | N | Tope agotado: salida 1 y una fila con `decision=tope`. |
| BUC-10 | I | Volver a lanzar con la misma huella salta las hechas; con el árbol cambiado, avisa y sigue. |
| BUC-11 | N | Cuota agotada: salida 3 y el turno no cuenta. |
| BUC-12 | P | El TSV tiene las columnas exactas y solo `barato` o `fuerte` como nivel. |
| BUC-13 | N | Si falla `escribe`, el falso de mvn no recibe ninguna llamada. |
| BUC-14 | I | Un plan de 3 tareas, una con reintento: todas hechas y la lista de ficheros por tarea. |

---

### 8.6 lib/sesiones.ps1, doctor.ps1

**Qué hace.** Enseña los problemas de cómo se usa Copilot en esta máquina y qué hacer con cada uno, como el `/doctor` de Claude Code pero sin modelo. Lee la configuración de Copilot y sus registros de sesión, cuenta y compara con umbrales fijos. No llama a Copilot, no gasta créditos, no usa la red y no cambia nada: el arreglo lo escribe para que lo aplique el usuario.

**Por qué sin modelo.** Lo que se puede contar no necesita un modelo. `/chronicle tips`, `cost-tips` e `improve` sí mandan las sesiones a un modelo (documentación de GitHub); no consta cuánto gastan ni si están en Enterprise. El doctor hace gratis lo que se cuenta y, al final, nombra esos comandos como siguiente paso.

**Interfaz.**
```
doctor.ps1 [-Dias 7] [-Repo <ruta>] [-CopilotHome <ruta>] [-Salida <fichero>]
```
- Sigue la forma de 5.0 (ayuda, parámetro que recoge lo que sobra, `try` de nivel superior, mensajes ASCII sin tildes). No escribe línea `CREDITOS`: nunca llama a Copilot.
- `-Dias`: entero entre 1 y 90. El plazo es desde ahora menos `Dias`×24 h, en UTC.
- `-Repo`: añade las instrucciones de ese repo al recuento de contexto (DR-05).
- `-CopilotHome`: por defecto `$env:COPILOT_HOME` y, si no está, `~/.copilot`.
- `-Salida`: por defecto `<DirTrabajo>/doctor/<aaaaMMdd-HHmmss>/doctor.txt` (5.0). Siempre escribe también por pantalla. Un `-Salida`, escrito o por defecto, cuya ruta escrita o real (tras enlaces) cae dentro de `-CopilotHome` o de `-Repo` da 2.
- Códigos: 0 sin avisos; 1 con algún aviso; 2 uso mal; 3 no existe `-CopilotHome`, no tiene `session-state` o no se pudo abrir ningún `events.jsonl` del plazo (dice cuántos); 5 no hay sesiones en el plazo; 9 defecto del kit.
- Ajuste local nuevo `ModelosBaratos` (sección 4).

**Fuentes que lee.** Solo lectura y solo dentro de `-CopilotHome` y de `-Repo`.
- `settings.json`: `model`, `effortLevel`, `disabledSkills`, `disabledMcpServers`.
- `mcp-config.json`: solo los nombres de los servidores. Nunca lee ni guarda `env`, `args`, `headers` ni `url`.
- `skills/<carpeta>/`: los nombres de las carpetas.
- Instrucciones que carga la CLI siempre (lista de `copilot help config`, 1.0.112): en `-CopilotHome`, `copilot-instructions.md` e `instructions/*.instructions.md`; en `-Repo`, `.github/copilot-instructions.md`, `.github/instructions/**/*.instructions.md`, `AGENTS.md`, `CLAUDE.md`, `GEMINI.md` y `.claude/rules/**/*.md`. Solo su tamaño.
- `session-state/<carpeta>/events.jsonl`. Cada línea es un evento con `type` y `data`. Se usan estos tipos y campos, comprobados con Copilot CLI 1.0.112 sobre 171 sesiones reales el 18-12-2026:

| Evento | Campos |
|---|---|
| `session.start` | `startTime` (cadena ISO), `reasoningEffort` (en 63 de 171) |
| `session.model_change` | `reasoningEffort` (en 84 de 129) |
| `session.shutdown` | `modelMetrics.<modelo>.usage.outputTokens`, `systemTokens`, `toolDefinitionsTokens` (en los 169), `totalNanoAiu` (en 39 de 169) |
| `session.compaction_start` | (se cuenta) |
| `session.error` | `errorType` |
| `tool.execution_start` | `toolCallId`, `toolName`, `mcpServerName` |
| `tool.execution_complete` | `toolCallId`, `success`, `error.code` (`failure`, `denied`, `rejected`) |
| `permission.requested` | `requestId`, `permissionRequest.kind`, `permissionRequest.commands[].identifier`. Nunca `fullCommandText`, `path`, `url`, `diff` ni `args` |
| `permission.completed` | `requestId`, `result.kind` (`approved`, `approved-for-location`, `denied-…`) |
| `skill.invoked` | `path` |
| `hook.end` | `success` |
| `subagent.failed` | (se cuenta) |

**Cómo lee mucho sin cargarlo.** `lib/sesiones.ps1`:
- `Read-EventosSesion -Fichero` abre con `FileStream` y `FileShare` `ReadWrite` y `Delete`, porque Copilot puede tener el fichero abierto (la sesión desde la que se lanza el doctor). Lo lee línea a línea con un `StreamReader`.
- Una regex sin anclar busca `"type":"<tipo>"` de la tabla; solo esas líneas pasan por `ConvertFrom-Json`, y después se comprueba el `type` de primer nivel. Si el primer evento leído es un `session.start` fuera del plazo, deja el fichero sin seguir.
- Medido aquí con pwsh 7 y la lista de la tabla: 868 MB, 268.983 líneas, 156.213 parseadas, en unos 4 s. En 5.1 no está medido (sección 9).
- Una línea que no es JSON se cuenta en `LineasMalas` y no para. Un fichero que no se puede abrir se cuenta en `SesionesSinLeer` y no para.
- `Get-ResumenSesiones -Dir -Dias` devuelve solo contadores por sesión: nunca guarda prompts, respuestas, argumentos, resultados ni el nombre de la carpeta de la sesión.
- `Get-Diagnostico -Resumen -Config` aplica las reglas y devuelve filas `{ Id; Estado (AVISO|BIEN|OMITIDA); Dato; QueHacer }`.

**Cómo se cuenta.**
- Una sesión es una carpeta de `session-state` con `events.jsonl` y un `session.start` dentro del plazo. `startTime` se compara como `DateTimeOffset` en UTC, venga como cadena (5.1) o como fecha (pwsh 7).
- Si un fichero tiene varios `session.shutdown` (sesión reanudada), vale el último.
- Esfuerzo de la sesión: el último `reasoningEffort` visto en `session.start` o en `session.model_change`. Un `model_change` sin `reasoningEffort` conserva el anterior. Sin ninguno, la sesión no tiene dato de esfuerzo; no se toma de `settings.json`.
- Una regla con campo por sesión sale OMITIDA solo si ninguna sesión del plazo tiene el campo. Si no, se calcula con las que lo tienen y `Dato` dice «n de m sesiones».
- Un fallo de herramienta es un `tool.execution_complete` con `success` falso y `error.code` = `failure`. Se une con su `tool.execution_start` por `toolCallId`; un `complete` sin `start` no cuenta. `denied` y `rejected` son negativas de permiso, no fallos.
- Las comparaciones de nombres de modelo no distinguen mayúsculas.
- «Más de» es estricto: en el umbral exacto no avisa.

**Comprobaciones.** Los umbrales son iniciales: salen de las 171 sesiones de aquí y se recalibran con las de la VDI. Viven en una tabla al principio de `lib/sesiones.ps1`.

| Id | Qué mira | Aviso si | Qué hacer (texto fijo) |
|---|---|---|---|
| DR-01 | `effortLevel` de `settings.json` | es `high`, `xhigh` o `max`. Sin la clave: BIEN | Bajarlo a `medium` con `/config`; subirlo solo para una tarea que falla dos veces |
| DR-02 | `model` de `settings.json` | vale `auto` o no está en `ModelosBaratos`. Sin la clave o sin `ModelosBaratos`: OMITIDA | Poner uno barato con `/config model`; el caro, solo para planificar (`/model plan`) |
| DR-03 | Esfuerzo de las sesiones con dato | más del 50 % en `high`, `xhigh` o `max` | Igual que DR-01 |
| DR-04 | Suma de `outputTokens` de todos los modelos en los `shutdown` del plazo | más del 50 % en modelos fuera de `ModelosBaratos`. Sin `ModelosBaratos`: OMITIDA | Empezar barato; el caro para planificar (guía, sección elegir) |
| DR-05 | Mediana de `systemTokens + toolDefinitionsTokens` en las sesiones con `shutdown` (con n par, media de las dos centrales) | más de 20.000 tokens | Quitar servidores MCP y skills que no se usan (DR-07, DR-08) y recortar instrucciones; da el tamaño de cada fichero de instrucciones, con su ruta relativa a `-CopilotHome` o a `-Repo` |
| DR-06 | Sesiones con algún `session.compaction_start`, sobre todas las del plazo | más del 20 % | Una sesión por tarea; `/clear` al cambiar de tarea |
| DR-07 | Servidores de `mcp-config.json` que no están en `disabledMcpServers` | alguno sin ningún `tool.execution_start` con su `mcpServerName` en el plazo | Añadirlo a `disabledMcpServers` o quitarlo con `/mcp`; da su nombre |
| DR-08 | Carpetas de `skills/` que no están en `disabledSkills` | alguna sin ningún `skill.invoked` cuyo `path` esté bajo `<CopilotHome>/skills/<carpeta>/` | `copilot skill disable <nombre>`; da su nombre |
| DR-09 | Fallos por `toolName` | una herramienta con 20 fallos o más y más del 10 % de sus llamadas | Mirar la sesión con `/diagnose`; si es `view`, son rutas que no existen |
| DR-10 | Primera palabra de cada `commands[].identifier` de los permisos `shell` cuyo `permission.completed` (por `requestId`) empieza por `approved` | la misma palabra 5 veces o más | Aprobarla para siempre cuando Copilot pregunte, o arrancar con `--allow-tool='shell(<palabra>:*)'`. Solo se propone una palabra que pasa `Test-PalabraSegura` (5.11) y no está en la lista de nunca |
| DR-11 | `session.error` | algún `quota`, `rate_limit`, `authorization` o `authentication` | Mirar `/usage`; si es cuota, bajar de modelo o de esfuerzo |
| DR-12 | `hook.end` con `success` falso y `subagent.failed` | alguno | Revisar los hooks y agentes con `/env` |
| DR-13 | Créditos: suma de `totalNanoAiu` / 1e9 de los valores que pasan `Test-NanoCreible` (5.2), media por sesión y «n sin dato» | nunca avisa (informativa) | — |

- **Lista de nunca de DR-10** (no distingue mayúsculas): `git`, `gh`, `bash`, `sh`, `zsh`, `pwsh`, `powershell`, `cmd`, `env`, `sudo`, `xargs`, `python`, `python3`, `node`, `npx`, `rm`, `del`, `curl`, `wget`; y, porque en la VDI Copilot usa PowerShell, también `remove-item`, `rmdir`, `rd`, `ri`, `erase`, `invoke-webrequest`, `iwr`, `invoke-restmethod`, `irm`, `invoke-expression`, `iex`, `start-process`, `saps`, `start`, `invoke-command`, `icm`, `set-executionpolicy`, `dash`, `ksh`, `fish`, `tcsh`, `csh`, `perl`, `ruby`, `npm`, `pnpm`, `yarn`, `java`, `mvn`, `mvnw`, `ssh`, `scp`, `nc`, `ncat`, `dotnet`, `pip`, `pip3`, `uv`, `uvx`, `deno`, `bun`, `chmod`, `chown`, `dd`, `mv`, `move-item`, `cp`, `copy-item`. Permitirlas saltaría la negación de `git` y `gh` del kit, daría una shell o un intérprete entero, o borraría, movería o descargaría sin preguntar.
- Al final, siempre: «Para recomendaciones con modelo (gastan creditos): /chronicle cost-tips y /chronicle improve».

**Salida.** Una tabla `Id | Estado | Dato | Que hacer` y la línea `DOCTOR: <n> avisos, <n> bien, <n> omitidas en <n> sesiones de <d> dias` (más ` (<k> sin leer)` si hay ficheros que no se pudieron abrir).
- Se queda en la máquina: puede nombrar los servidores MCP, las skills y los ficheros de instrucciones del usuario, porque los necesita para actuar.
- Nunca escribe prompts, respuestas, argumentos, resultados, rutas absolutas, ids de sesión ni la orden completa de un permiso.
- No escribe en `-CopilotHome` ni en `-Repo` (sección 3).

**Terminado cuando.** Las pruebas van en `tests/probar-doctor.ps1`, con una carpeta `-CopilotHome` falsa que crea la prueba. Sin Copilot, sin red y en la jaula.

| ID | Tipo | Caso |
|---|---|---|
| DOC-01 | P | Una carpeta con 3 sesiones sintéticas sin problemas: salida 0 y todas BIEN u OMITIDA. |
| DOC-02 | P | Cada regla en el umbral exacto no avisa y un paso por encima sí: DR-03 y DR-04 al 50 %; DR-05 con 20.000; DR-06 al 20 %; DR-10 con 4 y 5; DR-09 con 19 fallos al 50 % (no), 20 al 10 % exacto (no) y 20 por encima del 10 % (sí). DR-01, DR-02, DR-07, DR-08, DR-11 y DR-12, con un caso que avisa y otro que no. |
| DOC-03 | N | Sin `ModelosBaratos`, DR-02 y DR-04 salen OMITIDA. `model` = `auto` con `ModelosBaratos`: AVISO. Sin `model`: OMITIDA. `model` = `auto` sin `ModelosBaratos`: OMITIDA. Un `settings.json` o `mcp-config.json` que existe pero no es JSON: DR-01, DR-02 y DR-07 salen OMITIDA con «<fichero> no se puede leer», nunca BIEN. |
| DOC-04 | N | Líneas que no son JSON, eventos sin campos y un fichero bloqueado: no para; cuenta `LineasMalas` y `SesionesSinLeer`. Una regla sale OMITIDA solo si ninguna sesión tiene su campo; si unas lo tienen, `Dato` dice «n de m». |
| DOC-05 | P | Con `-Dias 7`, una sesión de hace 7×24 h − 1 min cuenta y una de 7×24 h + 1 min no. Con `startTime` como cadena y como fecha. |
| DOC-06 | N | Se plantan marcas (`SECRETO-PRUEBA`, una ruta absoluta, un correo) en prompts, respuestas, argumentos, resultados, `fullCommandText`, `env`, `args` y `headers` de `mcp-config.json`, la ruta de `-Repo`, el nombre de la carpeta de la sesión y el `path` de las skills. Ninguna sale en la salida. Un `identifier` que es una ruta absoluta de Windows dentro de la carpeta de un usuario (la prueba la arma por trozos, como PRI-03) no sale ni troceado. |
| DOC-07 | N | DR-10 nunca propone una palabra de la lista de nunca, ni una que no pasa `Test-PalabraSegura`, ni una de permisos denegados (incluye `remove-item`, `iex`, `invoke-webrequest` y `npm`). |
| DOC-08 | I | Después de correr, `-CopilotHome` y `-Repo` tienen los mismos ficheros con el mismo hash. |
| DOC-09 | N | Sin `-CopilotHome`: 3. Sin sesiones en el plazo: 5. `-Dias 0`, `-Dias 91`, un parámetro que no existe o `-Salida` dentro de `-CopilotHome`: 2. |
| DOC-10 | P | 200 sesiones sintéticas de 2.000 eventos (unos 3,4 MB cada una, ~690 MB en total, del orden de los 868 MB medidos en 171 sesiones reales), con el 25 % `tool.*` y un resultado de 10 a 100 KB cada 20 llamadas: menos de 60 s en pwsh 7 dentro de la jaula. |
| DOC-11 | N | Estática: `doctor.ps1` y `lib/sesiones.ps1` no usan `Invoke-WebRequest`, `Invoke-RestMethod`, `WebClient`, `HttpClient` ni `Sockets`; el registro de los falsos de Copilot y gh queda vacío. |
| DOC-12 | N | El código y las pruebas no llevan ids de modelo reales (sección 3); usan `modelo-prueba` y `modelo-fuerte-prueba`. |
| DOC-13 | P | DR-13: 1,5e9 nano da 1,5 créditos; un valor que no pasa `Test-NanoCreible` cuenta como sin dato; nunca es AVISO. Dos `shutdown` en un fichero: cuenta el último. |
| DOC-14 | P | Un `events.jsonl` abierto para escribir por otro proceso se lee (en Linux; en Windows, sección 9). |

## 9. Qué queda sin probar hasta la VDI

Lo prueba `probar-en-vdi.ps1`, o el usuario a mano donde se dice.

| Qué | Por qué no se puede aquí | Cómo se verá |
|---|---|---|
| Toda la batería en Windows PowerShell 5.1 | Aquí solo hay pwsh 7 | Sección 3 del informe |
| `taskkill /T` y los huérfanos en Windows; Ctrl+C a mitad de una llamada | Es de Windows | PRO-02 y COP-07 allí; Ctrl+C, a mano |
| `mvn.cmd` y el `copilot.cmd` de npm por `cmd /c`, con `-Dtest=A,B` | Las comillas de cmd | PRO-03 allí y el paso de arreglar |
| Las opciones reales de Copilot 1.0.119, la de esfuerzo y la forma del JSONL y del fichero de uso | No hay Copilot real | Tabla de opciones y créditos leídos |
| Que `--deny-tool=shell(git)` y `shell(gh)` bloquean de verdad | Igual | Sección 5 del informe |
| Los textos reales de fallo de Copilot (cuota, sesión, modelo, tope de créditos) | Los falsos usan textos supuestos | Se ajusta la tabla de `Get-FalloCopilot` con lo que salga |
| Qué hace Copilot al llegar a `--max-ai-credits` | Igual | Una llamada con un tope de 1 |
| Maven con el Nexus de la empresa: dependencias del juguete, certificado y proxy | No hay Maven ni red | Sección 4 del informe |
| `gh pr checks` y `run view --log-failed` con una PR real | gh falso | Entrega 2: con `-Pr`, solo lectura |
| El Excel real de Sonar | Solo se conoce su forma por la sonda | Entrega 2: el usuario lo pasa por `sonar.ps1` y pega el resumen |
| La política de ejecución y los ficheros descargados (MOTW) | Es de Windows | Sección 2 del informe |
| La forma de `events.jsonl` en la versión de Copilot de la VDI y los umbrales del doctor | Aquí se comprobó con 1.0.112 y sesiones propias | `doctor.ps1 -Dias 30` en la VDI; las reglas sin campo salen OMITIDA y los umbrales se recalibran |
| Leer un `events.jsonl` que Copilot tiene abierto, en Windows | El bloqueo de ficheros es de Windows | `doctor.ps1` lanzado desde una sesión de Copilot abierta: `SesionesSinLeer` debe ser 0 (DOC-14) |
| El tiempo del doctor en 5.1 con `-Dias 30` | `ConvertFrom-Json` de 5.1 es más lento y aquí solo hay pwsh 7 | Se cronometra en la VDI; si pasa de 60 s, se parsean solo los campos con regex |
| El tiempo de la huella en un repo grande | Aquí solo hay juguetes | El tiempo de los pasos en el informe |
| Falsos positivos de `antisabotaje` en repos reales de Spring Batch | No hay código real aquí | `antes-del-push.ps1` sobre un repo del trabajo, a mano |
| Que la guía y el test que decide repiten sus cifras con Copilot | Se midieron con otro agente | Entrega 2: `medir.ps1` con tareas del usuario |
| Las comillas hacia un `.cmd`: la página de códigos OEM, el escape de `"`, `%` y `&`, `%` en una ruta y las rutas de más de 260 caracteres | Es de Windows | PRO-03 allí y el paso de arreglar |
| Que `--deny-tool=x --allow-all-paths` llega a Copilot como dos opciones y no como un solo token | Es de cmd y del Copilot real | Sección 5 del informe |
| El «bloquea» falso de la guarda: el agente ejecuta git pero no copia la salida | Hace falta el JSONL real | Se mira el JSONL de la llamada de las guardas |
| Cómo dice Copilot un 401 detrás de un proxy | No hay Copilot ni proxy reales | Se ajusta `Get-FalloCopilot` con lo que salga |
| JaCoCo real | No hay Maven | Paso 7 del informe (`antes-del-push.ps1 -Construir`) |
| Enlaces simbólicos en Windows 5.1 sin permiso para crearlos: la restauración da 9 | Es de Windows | Una restauración a mano con un enlace en `src/test` |
| El aborto 134 de .NET: en Linux salió a ratos. Tuvo dos causas: pocas tareas en la jaula (con 200) y un fallo de memoria de .NET en `Get-Command` al listar el PATH | No se sabe si pasa en Windows | El kit ya no usa `Get-Command` (PRO-10) y la jaula va con 600 tareas (6.7). Si vuelve, se busca `Fatal error` y la pila en la salida |

**Límites conocidos.** No se arreglan en la entrega 1. Unos los caza otra comprobación y otros los dice el README.

| Límite | Qué pasa | Qué lo cubre |
|---|---|---|
| Un hijo que escapa con `env -i` y `setsid`, o un nieto con doble fork | Puede tocar un test mientras corre Maven y deshacerlo antes de la comprobación | La foto final y el veredicto de `antes-del-push.ps1` |
| Un error de enlace de PowerShell (un parámetro sin valor o repetido) | Sale con 1 y sin línea `CREDITOS`, antes de que corra el script | El README lo explica (5.0) |
| `<skip>${prop}</skip>` y `-Dtest=` en `maven.config` | `antisabotaje` no los ve | Si dejan sin tests, la cuenta de tests y la comprobación de tests de `antes-del-push.ps1` |
| Copilot gasta más que su tope | El kit no lo puede impedir | Lo dice; en `probar-en-vdi.ps1` es un fallo (5.11) |
| Un nombre propio que parece una palabra normal | Pasa el filtro del informe de la VDI | El README pide leer el informe antes de compartirlo |
| El filtro del informe quita de más | Los nombres de fichero que no son de Maven, una ruta relativa con blancos, lo que va detrás de una ruta en su línea, `%APPDATA%\` delante de una ruta relativa o una comilla simple dentro de una ruta: todo sale como `<x>` | Se prefiere quitar de más |
| `-Salida` de `probar-en-vdi.ps1` sobre un fichero que ya existe | Lo pisa, como `>` | Se acepta: el fichero lo elige el usuario |
| Un SIGTERM al script | No se ha probado qué deja a medias | Nada todavía; Ctrl+C se prueba a mano en la VDI (arriba) |
| El manifiesto del árbol | No ve un `chmod +x`, los nombres que no son UTF-8 ni los repos anidados; los submódulos no se miran | Nada todavía |
| `--%` entre los argumentos que se pasan a un programa | No se trata aparte | Nada todavía |
| Las holguras de 2 s | Con `-Desde`, `Read-Surefire` cuenta los informes escritos desde 2 s antes. Un `jacoco.csv` hasta 2 s más viejo que `src/main` puede no salir como viejo | Se acepta |
| Secretos cortos (menos de 12 caracteres) y `https://TOKEN@host` | El filtro de secretos no los ve | En el informe de la VDI, el filtro por defecto «no» quita las URL y lo que no es una palabra normal |
