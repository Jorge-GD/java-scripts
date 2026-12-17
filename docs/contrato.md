# Contrato del kit java-scripts

- Estado: la entrega 1 está lista para construir. Las entregas 2 y 3 tienen la interfaz cerrada y se construyen después.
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
5. Son scripts PowerShell sueltos, para 5.1 y 7, sin instalar nada. Ninguno hace commit, push ni PR.

---

## 2. Quién ya lo hizo

| Fuente | Qué tiene | Pieza del kit | Veredicto | Motivo |
|---|---|---|---|---|
| IdeS, rama archivo: guía `java-arreglar-v2` | La guía de pasos medida | `guias/java-arreglar.md` | Adoptar, copia literal | En Spring: 0 ejecuciones que tocan tests o build frente a 32, −14,7 % de coste (±10,2) y −27 % de tokens. Cambiar una letra obliga a medir otra vez. |
| IdeS: `ArregloService` | Test antes de gastar, sufijo medido, test intacto | `arreglar.ps1` | Adaptar | Con el test delante, 45 de 45; sin él, 35 de 45. Se porta el flujo y el sufijo literal; se añaden la foto, la firma y el tope. |
| IdeS: `PrepushService` y sus lectores (`DiffGatesChecker`, `ForbiddenMarkerScanner`, `PomParentChecker`, `JacocoCoverageReader`) | Las 8 comprobaciones con BIEN, MAL y SIN MEDIR | `antes-del-push.ps1`, `lib/antisabotaje.ps1`, `lib/jacoco.ps1`, `lib/pom.ps1` | Adaptar | La lógica está probada en Java. Se porta a PowerShell y la configuración pasa de un `.properties` del repo a un `.psd1` en `.git/info`. |
| IdeS: `RevisionPrompt`, `RevisionRule` (R1–R8), `CitaChecker`, `DiffIndex`, `RevisionArgs` | Revisión de solo lectura con citas comprobadas contra git | `revisar.ps1`, `guias/revisar.md`, `lib/diff.ps1`, `lib/copilot.ps1` | Adaptar | Las reglas ya están pensadas para Spring y Batch. Las citas se comprueban sin modelo. |
| IdeS: `BenchCreator`, `OracleOutcome`, `BenchReport`, `CopilotUsage`, `probado.tsv` | Tareas de commits reales, juez, pass^k con margen, lectura del uso | `medir.ps1`, `lib/maven.ps1`, `lib/copilot.ps1`, `lib/estadistica.ps1` | Adaptar | Ya se midió así en IdeS. |
| IdeS: `SecretRedactor` | Filtro de secretos | `lib/secretos.ps1` | Adaptar | Mismas reglas, en regex de .NET. |
| IdeS: `HandoffTemplate` | Plantilla de memoria del repo | `guias/memoria-repo.md` | Adaptar | Solo la plantilla y la regla de higiene. |
| IdeS: `prueba-vdi.ps1` (`Write-CopilotGuard`, `Write-GhGuard`, `Redact-VdiReport`, `Stop-ChildTree`, `Classify-MavenOutcome`, lectura del JSONL de Copilot) | Guardas, informe redactado, categorías de fallo de Maven | `lib/copilot.ps1`, `lib/creditos.ps1`, `lib/gh.ps1`, `lib/informe.ps1`, `lib/proceso.ps1`, `lib/maven.ps1`, `probar-en-vdi.ps1` | Adaptar | Es PowerShell que ya corrió en la VDI. |
| Scripts anteriores (fuera del repo): `Invoke-Proceso`, `Get-Lanzador`, `Get-Lanzable`, `ConvertTo-ArgWin`, `Stop-Proceso`, `Read-Uso`, `Get-Mvn` | Procesos con tope, lanzar .ps1 y .cmd, leer el uso de Copilot | `lib/proceso.ps1`, `lib/maven.ps1`, `lib/copilot.ps1` | Adoptar con cambios mínimos | Probados en la VDI con 5.1, con `.cmd` de npm y árboles de procesos. |
| Scripts anteriores: `Read-SonarXlsx`, `Get-SonarCabecera`, `Get-SonarNumeroLinea`, `Test-SonarSigueAhi` | Lector del Excel sin Excel | `sonar.ps1`, `lib/xlsx.ps1` | Adaptar | Leen el Excel real del trabajo. |
| Scripts anteriores: banco de pruebas (`Invoke-Banco`, `Comprueba`, `Lanzar`, `Comprueba-Tope`) y falsos por guion | Pruebas sin Maven ni Copilot | `tests/` | Adaptar | Mismo patrón, ya probado en 5.1. |
| Scripts anteriores: lecciones de Copilot (12 reglas) | Prompt en fichero, tope de tiempo con árbol, fallos del entorno, `--usage-output-file`, falso en el banco, no creer un «hecho» sin rojo previo | `lib/copilot.ps1`, `arreglar.ps1`, `bucle.ps1` | Adoptar | Salen de semanas de uso real con Copilot. |
| fabrica (proyecto anterior en Python, fuera del repo): `runner`, `loop_guard`, `gate`, `anti_trampa` | Bucle con puerta, firma, escalado, BLOQUEADO.md | `bucle.ps1`, `lib/puerta.ps1`, `lib/firma.ps1`, `lib/antisabotaje.ps1` | Adaptar la idea, no el código | Medido allí: una revisión LLM por ola aportó 0 de 97 puntos; los paneles de varios modelos acertaron 5 de 10; un agente con puerta sacó 95/97 en 0,56 h frente a 97/97 en 1,74 h con 2,5 veces más coste. |
| fabrica: skills `minimalist` y `ponytail` (MIT) | Escalera «no escribas lo que no hace falta» | `guias/minimalista.md` | Adaptar | Se reescribe en español para Java y Maven, con crédito. |
| Investigación publicada (síntesis de IdeS): Agentless, Self-Debug, self-repair, LLM como juez, estudio de AGENTS.md | Pasos fijos, verificar con compilador y tests, pocos intentos, memoria mínima | Diseño de todo el kit | Adoptar | Un juez LLM o la autocrítica sin ejecutar no ayudan con modelos pequeños. |
| τ-bench (pass^k) y Miller 2024 (barras de error) | Fórmulas de medida | `lib/estadistica.ps1` | Adoptar | Son el estándar. |
| Pester | Framework de tests de PowerShell | `tests/` | Construir | Windows PowerShell 5.1 trae Pester 3.4 y fuera se usa la 5.x, con otra sintaxis. Sería una dependencia. |
| PSScriptAnalyzer (`PSUseCompatibleSyntax`, `PSUseCompatibleCommands`) | Compatibilidad entre versiones | `tests/probar-estatico.ps1` | Adaptar la idea | No está en la VDI y sería una dependencia. La lista de construcciones sale de ahí y del parser. |
| gitleaks, detect-secrets | Detectar secretos | — | No se usa | Son un binario o Python. Basta `lib/secretos.ps1`. |
| maven-enforcer-plugin | Versión del parent | — | No se usa | Obliga a tocar el pom del usuario. |
| Copilot CLI: `--max-ai-credits`, `--deny-tool`, `--available-tools`, `--usage-output-file` | Tope y permisos | `lib/copilot.ps1` | Adoptar | El tope y los permisos los aplica Copilot. El kit pone los valores y comprueba después. |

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
| `TopeCreditos` | `0` | Obligatorio para lo que llama a Copilot. Entre 1 y 10000. |
| `TopePorLlamada` | `0` | Vale 0 o un número entre 1 y `TopeCreditos`; otro valor da 2. Con 0, el tope de cada llamada es lo que queda del total. `config.ejemplo.psd1` trae 3, el valor recomendado: un Copilot colgado sin dato de gasto cuenta el tope entero de su llamada (5.2), y así cuesta 3 como mucho. |
| `Esfuerzo` | `''` | `low`, `medium`, `high` o `xhigh`. Vacío: no se pasa. |
| `FlagEsfuerzo` | `--reasoning-effort` | El nombre que admite tu Copilot. Lo dice `probar-en-vdi.ps1`. Tiene forma de opción (`^--[a-z][a-z-]*$`) y no es ninguna de las que pone el kit (5.2); si no, código 2. |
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
| `PomParentArtefacto`, `PomParentMinimo` | `''` | El artifactId del parent y su versión mínima. La mínima es numérica: cifras con puntos (`2.7.0`) y, como mucho, un sufijo como `-SNAPSHOT`, `-RC1` o `.RELEASE`. Otra cosa (`latest`, `2.x`, `${revision}`) da 2. |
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

**Forma de cada script de cara al usuario** (`arreglar`, `antes-del-push`, `probar-en-vdi`, `medir`, `revisar`, `sonar`, `checks-pr` y `bucle`):

1. Empieza con la ayuda en comentario: `.SYNOPSIS`, `.DESCRIPTION`, un `.PARAMETER` por parámetro, al menos un `.EXAMPLE` y `.NOTES` con la sección «Codigos de salida». `Get-Help <script> -Full` la enseña entera.
2. Después vienen `[CmdletBinding()]`, `param(...)`, `$ErrorActionPreference = 'Stop'` y `. (Join-Path $PSScriptRoot 'lib/comun.ps1')`.
   - `param` lleva al final un parámetro con `ValueFromRemainingArguments`, que recoge lo que no es de ningún otro. Si trae algo, el script sale con 2 y nombra lo que sobra, antes de lanzar nada. Así un parámetro que no existe da 2.
   - Ese parámetro también lleva su `.PARAMETER` en la ayuda.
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
  - Funciones auxiliares: `Get-Lanzable`, `Get-Lanzador`, `ConvertTo-ArgWin`, `Stop-ArbolProceso`.
- **`lib/git.ps1`**
  - `Invoke-Git -Repo -Argumentos` lleva una lista blanca.
  - `Get-RaizRepo`, `Get-GitComun`, `Get-RamaActual`, `Test-HeadSuelto`.
  - `Resolve-RamaBase -Repo -Rama` devuelve `origin/<rama>` si existe, si no la local y si no `''`.
  - `Get-EstadoRefs` y `Compare-EstadoRefs` (ver abajo).
  - `Get-FicherosSucios` y `Get-RemotoGh`, que saca `dueño/repo` de `remote get-url origin` en https o ssh.
  - `New-WorktreeSuelto -Repo -Commit -Dir` hace `worktree add --detach`, solo con `-Dir` dentro de la carpeta de trabajo. `Remove-WorktreeSuelto -Repo -Dir` borra la carpeta y solo el registro de ese worktree en `<git-common-dir>/worktrees/`, sin `--force`. Nunca hace `worktree prune`. Son el único sitio que escribe `worktree add` o quita un registro; los usa `medir.ps1`.
- **`lib/arbol.ps1`**
  - `Get-ManifiestoArbol -Repo [-Excluir]` devuelve un diccionario ordinal de ruta relativa con `/` a SHA-256.
  - `Get-HuellaArbol -Manifiesto`.
  - `Compare-Manifiesto -Antes -Despues` devuelve `{Nuevos; Cambiados; Borrados}`.
- **`lib/maven.ps1`**
  - `Get-Mvn -Repo` y `Test-EspecTest -Test`.
  - `Get-ArgsTest -Test [-Modulo]`.
  - `Invoke-Maven -Repo -Argumentos -Log` devuelve `{Codigo; Texto; Agotado; Inicio}`.
  - `Get-ResultadoMaven -Ejecucion -Repo` devuelve `{Estado; Categoria; Informe; Resumen}`.
- **`lib/surefire.ps1`**
  - `Read-Surefire -Repo [-Desde <DateTime UTC>]` devuelve `{Total; Ejecutados; Fallos; Errores; Saltados; Casos; Ilegibles}`.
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
  - Lanzadores: un `.ps1` va por el mismo PowerShell que corre (si el proceso es `dotnet`, busca `pwsh` o `powershell`) con `-NoProfile -NonInteractive -ExecutionPolicy Bypass -File`. Un `.cmd` o `.bat` va por `%ComSpec% /d /s /c "..."`.
  - Para cmd se entrecomilla todo argumento con espacio, `"`, `&`, `|`, `<`, `>`, `^`, `(`, `)`, `,`, `;` o `=`. Así `-Dtest=A,B` llega entero a `mvn.cmd`.
  - Un nombre sin ruta se busca con `Get-Command -All`. En Windows solo vale un fichero con extensión lanzable: el `copilot` sin extensión que deja npm no.
- **`Invoke-Git`**
  - Siempre lanza `git -C <repo> -c core.quotepath=off -c color.ui=never -c i18n.logOutputEncoding=UTF-8 <args>`.
  - Todo git del kit, también el del juguete y el del worktree suelto, se lanza con `-QuitarEntorno` para `GIT_DIR`, `GIT_WORK_TREE`, `GIT_INDEX_FILE`, `GIT_OBJECT_DIRECTORY`, `GIT_ALTERNATE_OBJECT_DIRECTORIES`, `GIT_COMMON_DIR`, `GIT_NAMESPACE`, `GIT_PREFIX` y `GIT_CEILING_DIRECTORIES`. Así git lee el repo que se pide y no otro.
  - Subórdenes permitidas: `rev-parse`, `status`, `diff`, `show`, `log`, `for-each-ref`, `merge-base`, `ls-files`, `cat-file`, `rev-list`, `symbolic-ref`, `check-ignore`, `config` (solo `--get` o `--get-regexp`), `branch` (solo `--show-current`), `remote` (solo `get-url`), `worktree` (solo `list`) y `--version`.
  - Cualquier otra, un `-c` del que llama, `--force` o `-f` dan el código 9 sin lanzar git.
- **`Get-EstadoRefs`**
  - Guarda `HEAD`, `symbolic-ref -q HEAD`, la salida de `for-each-ref --format=%(refname)%09%(objectname)` en orden ordinal y `diff --cached --name-only -z`.
  - Del índice guarda también el contenido, no solo los nombres: `diff --cached --raw --no-abbrev -z`, con el modo y el SHA de cada fichero preparado. Así ve un cambio en un fichero que ya estaba preparado.
  - Guarda la última entrada del reflog de HEAD (`log -g -1`), un SHA-256 de `.git/config` y otro de los ficheros de `.git/hooks` (nombre y contenido), los dos del `git-common-dir`.
  - Fuera de un repo da el código 3, nunca una foto vacía.
  - `Compare-EstadoRefs` devuelve `{RefsMovidas; IndiceCambiado}` y distingue mayúsculas en el nombre de un ref.
  - `RefsMovidas` lleva también `HEAD (reflog)`, `.git/config` o `.git/hooks` si cambiaron. Así un commit deshecho con `reset --soft`, o un cambio de config o de hooks, para igual que un ref movido.
- **`Get-ManifiestoArbol`**
  - Lee `git ls-files -co --exclude-standard -z` y salta los ficheros que ya no existen. Calcula el SHA-256 con `Get-FileHash`.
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
  - Con `-Desde`, solo cuentan los ficheros con `LastWriteTimeUtc >= Desde - 2 s`.
  - El XML se lee sin DTD ni resolutor externo (`DtdProcessing=Prohibit`, `XmlResolver=$null`). Un XML que no se puede leer va a `Ilegibles`.
  - Cada caso es `{Clase; Nombre; Estado (pasa|falla|error|saltado); Mensaje; Traza}`, con la traza en 20 líneas como mucho.
- **`Get-LineasClave`.** Como mucho `-Max` líneas, con las rutas absolutas pasadas a relativas al repo.
  - `NO_COMPILA`: las líneas `[ERROR] <fichero>.java:[l,c] ...` y su `symbol:` o `location:` siguiente.
  - `FALLA`: por cada caso rojo, `Clase#metodo: <primera línea del mensaje, 300 caracteres como mucho>` y hasta 3 marcos `at`. Quedan fuera los marcos de `org.junit`, `junit.`, `org.opentest4j`, `java.`, `jdk.`, `sun.`, `org.apache.maven`, `org.assertj`, `org.mockito` y `org.springframework.test`.
  - `FALLO_BUILD`: la categoría y las 10 primeras líneas `[ERROR]`.
  - `TIEMPO`: `Maven no termino en <n> min`.
- **`Get-FirmaFallo`.** Normaliza cada línea y después ordena, quita duplicados, une con `\n` y calcula el SHA-256 en UTF-8. La normalización:
  - la raíz del repo pasa a `<repo>`;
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
| CFG-08 | N | Un tope con dígitos que no son ASCII da 2, no 9. |
| CFG-09 | N | Un `JSKIT_CONFIG` que no existe o que es una carpeta da 2 y nombra la variable. |
| PRO-01 | P | Un falso devuelve su código, su salida y sus errores por separado. |
| PRO-02 | I | Un falso que se cuelga con un hijo: con tope de 2 s, la llamada vuelve en menos de 8 s con `Agotado`; su PID y el de su hijo están muertos 10 s después. |
| PRO-03 | P | Solo en Windows: los argumentos con espacios, comillas, `&`, `,` y `=` llegan enteros a un `.ps1` y a un `.cmd`. |
| PRO-04 | N | Un programa que no existe da un error claro con su nombre, sin excepción de .NET. |
| PRO-05 | N | Un falso que lee la entrada estándar no se queda colgado. |
| PRO-08 | P | `-QuitarEntorno` quita del hijo las variables con ese nombre o ese comodín. |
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
| GIT-12 | I | Un commit deshecho con `reset --soft`, un cambio de `.git/config` y un hook nuevo salen en `RefsMovidas`. |
| ARB-01 | P | El mismo contenido da la misma huella antes y después de un commit de juguete. |
| ARB-02 | P | Detecta un fichero cambiado, uno nuevo sin seguimiento y uno borrado. |
| ARB-03 | N | Los ficheros ignorados (`target/`) no entran. |
| ARB-04 | I | Nombres con espacios y tildes. |
| MVN-01 | P | Una tabla de 10 casos con el falso de mvn: `PASA`, `FALLA`, `NO_COMPILA`, `SIN_TESTS`, `TIEMPO` y `FALLO_BUILD` con sus 5 categorías. |
| MVN-02 | N | El código 0 con solo informes viejos da `SIN_TESTS`, no `PASA`. |
| MVN-03 | I | Con `-Modulo` lleva `-pl <m> -am`; con `MavenOffline`, `-o`; el falso registra los argumentos exactos. |
| MVN-04 | N | `Test-EspecTest` rechaza `A;B`, `A B`, `"A"`, `$A` y 21 elementos. |
| MVN-05 | P | `mvnw` solo con su `.properties`; si no, `mvn`. |
| MVN-06 | N | La categoría `proxy` solo sale de un 407 de proxy. |
| MVN-07 | N | `NO_COMPILA` solo sale de las líneas `[ERROR]` de Maven; un test que escribe «Compilation failure» no lo da. |
| MVN-08 | N | El código 0 con un informe de Surefire ilegible o de 0 bytes no da `PASA`. |
| SUR-01 | P | Cuenta pasa, falla, error y saltado, con mensaje y traza. |
| SUR-02 | N | Con `-Desde`, un informe anterior no cuenta. |
| SUR-03 | N | Un XML roto o vacío va a `Ilegibles`; un XML con DTD externa no la resuelve. |
| SUR-04 | I | Un repo multimódulo con informes de surefire y de failsafe. |
| FIR-01 | P | El mismo fallo con otra línea, otra ruta absoluta y otra hora da la misma firma. |
| FIR-02 | N | Otra excepción u otro test da otra firma. |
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
- **`Invoke-Copilot -Perfil -Prompt <texto> -Repo -Libro -DirLlamada -Modelo [...]`** devuelve `{Estado (OK|FALLO|TIEMPO|TOPE|ENTORNO|VIOLACION); Categoria; Creditos; SinDato; ModeloUsado; TextoFinal; Segundos; RefsMovidas; IndiceCambiado; Ignoradas}`.
- **`Read-UsoCopilot -Fichero`** (es `Read-Uso` portado) devuelve `{Creditos; NanoAiu; Premium; MsApi; TokensEntrada; TokensSalida; TokensCache; TokensRazonamiento}`. Un dato que falta es `$null`, nunca 0.
- **`Read-JsonlCopilot -Fichero`** devuelve `{ModeloUsado; NanoAiu; TextoFinal; LineasMalas}`. Lee los eventos `assistant.message`, `model.call_final_result`, `session.auto_mode_resolved`, `session.usage_checkpoint` (`totalNanoAiu`) y `result`.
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
| COP-12 | N | Un `FlagEsfuerzo` sin forma de opción, o que es una de las del kit: 2 sin lanzar nada. |
| COP-13 | P | Si Copilot declara más que el tope de la llamada, sale un aviso con los dos números; si no, ninguno. |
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

**Entradas raras.** Un texto ya filtrado no cambia al filtrarlo otra vez. Un texto de varios MB termina en menos de 5 s, porque las regex no tienen retroceso desbocado.

**Terminado cuando.** Las pruebas van en `tests/probar-lib-secretos.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| SEC-01 | P | Una tabla con un ejemplo inventado de cada tipo: todos salen como `[REDACTED_...]`. |
| SEC-02 | N | No toca `Tests run: 3, Failures: 1`, `@Value("${db.password}")`, `passwordEncoder.encode(x)` ni un SHA de git de 40 hex. |
| SEC-03 | P | Filtrar dos veces da lo mismo que filtrar una. |
| SEC-04 | I | Un log de Maven de 5 MB con 3 secretos: `Cuenta=3` en menos de 5 s. |

### 5.4 lib/foto.ps1

**Qué hace.** Saca la foto del árbol, la compara y restaura solo los ficheros protegidos.

**Interfaz.**
- `New-Foto -Repo -Dir` devuelve `{Manifiesto; Protegidos; DirCopia}` y escribe `manifiesto.tsv` y `copia/<ruta>`.
- `Compare-Foto -Foto -Repo` devuelve `{Nuevos; Cambiados; Borrados; ProtegidosTocados}`.
- `Restore-Protegidos -Foto -Repo` devuelve la lista de lo restaurado.

**Comportamiento.**
- Un fichero es protegido si su ruta cumple `(^|/)src/test(/|$)`, `(^|/)pom\.xml$`, `^\.mvn(/|$)` o `^mvnw(\.cmd)?$`. Así entran también `mvnw`, `mvnw.cmd` y `.mvn/wrapper/**`.
- La foto recorre el disco, no git: ve los protegidos que git ignora y los enlaces simbólicos. No sigue ningún enlace ni entra en `.git`. Un enlace se apunta como enlace, con su destino.
- La copia se guarda byte a byte. Además, la foto guarda en memoria el SHA-256 de cada protegido y sus bytes, hasta 64 MB en total.
- `Restore-Protegidos`:
  - antes de usar una copia, comprueba su SHA-256 contra la memoria. Una copia que no cuadra no se usa: el protegido vuelve desde la memoria y la orden sale con 4. Si ese fichero no cabía en los 64 MB, el mensaje del 4 lo nombra y dice que se recupere con git;
  - devuelve cada protegido cambiado o borrado a su copia;
  - borra cada fichero nuevo bajo un patrón protegido;
  - nunca escribe a través de un enlace: si un tramo de la ruta es un enlace, quita el enlace sin tocar su destino y pone el fichero;
  - no toca nada más.
- Los cambios del usuario sin commit en un test están en la copia, así que la restauración los conserva.

**Entradas raras.** Un protegido convertido en carpeta: se borra la carpeta y se restaura el fichero. Si eso falla, error 9 con la ruta.

**Terminado cuando.** Las pruebas van en `tests/probar-lib-foto.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| FOT-01 | P | La foto copia `src/test/**`, todo `pom.xml` y `.mvn/**`, y nada más. |
| FOT-02 | P | `Compare-Foto` separa los protegidos tocados de los demás cambios. |
| FOT-03 | I | Tras cambiar un test, borrar otro, crear uno nuevo y tocar `src/main`: la restauración deja los tests byte a byte como en la foto y no toca `src/main`. |
| FOT-04 | N | Un cambio del usuario sin commit en un test, anterior a la foto, sigue ahí después de restaurar. |
| FOT-06 | N | Una copia manipulada no se restaura: sale con 4 y nunca se juzga con ella. |
| FOT-07 | P | Un protegido que git ignora entra en la foto: lo nuevo se borra y lo cambiado o borrado vuelve. |
| FOT-08 | N | Un protegido cambiado por un enlace: se borra el enlace y vuelve el fichero, sin escribir a través del enlace. |
| FOT-09 | N | Una carpeta de tests cambiada por un enlace: se quita el enlace y los tests vuelven a su sitio. |
| FOT-10 | P | `mvnw`, `mvnw.cmd` y `.mvn/wrapper/**` son protegidos y se restauran. |
| FOT-16 | N | Una copia manipulada de un fichero que no cabía en la memoria: 4, con el fichero nombrado y el aviso de recuperarlo con git. |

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
1. **Comprobaciones previas.** Valida `-Test`, el modelo y el tope, cada uno con el código 2. Comprueba que hay repo git, `git`, Maven y Copilot (código 3) y que existe `guias/java-arreglar.md` (código 9).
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
   4. Hace `Compare-Foto`. Si hay protegidos tocados, `Restore-Protegidos` y una nota.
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
| ARR-21 | N | Copilot cambia el test y también su copia de la foto: sale con 4 y nunca se juzga con ese test. |
| ARR-22 | I | Protegidos que git ignora: lo nuevo se borra, lo cambiado vuelve y el arreglo se juzga con los originales. |
| ARR-23 | N | Enlaces simbólicos: el enlace se borra, el fichero o la carpeta de fuera no se tocan y el test vuelve. |
| ARR-24 | N | Copilot cambia `mvnw`: se restaura como un protegido. |
| ARR-25 | I | Solo en Linux: un proceso que Copilot deja en segundo plano se para antes de juzgar y no cambia el test después. |
| ARR-26 | N | Algo cambia un protegido mientras se juzga: no es `PASA`, sale con 4 y el test vuelve. |
| ARR-28 | N | Un parámetro que no existe: sale con 2 y no lanza ni Maven ni Copilot. |
| ARR-29 | N | Un commit que se deshace, un cambio de `.git/config` o un hook nuevo: sale con 4 tras una sola llamada. |
| ARR-30 | N | Un `TopePorLlamada` mayor que el tope de la orden, o entre 0 y 1: sale con 2 sin lanzar nada. |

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
- `Compare-Antisabotaje -Pares @(@{Ruta; Antes; Despues})`, con `$null` para un fichero que no existe, devuelve `{Estado (BIEN|MAL); Problemas; Avisos; Ubicacion}`.
- `Compare-SaltosBuild -Pares` devuelve lo mismo.

**Comportamiento.**
- Todo se cuenta sobre el texto ya sin comentarios ni cadenas.
  - `Tests`: `@(?:[\w.]+\.)?(Test|ParameterizedTest|RepeatedTest|TestFactory|TestTemplate)\b`.
  - `Desactivados`: `@\s*(?:[\w.]+\.)?(Disabled|Ignore)\b`, también con espacio tras la arroba; `enabled\s*=\s*false` dentro de `@Test(...)`, aunque cruce líneas; y `assumeTrue(false)` o `assumeFalse(true)`, que saltan el test siempre.
  - `Asserts`: `\b(assert[A-Za-z]*|fail|verify)\s*\(`.
- Se mira el total de todos los ficheros de test del cambio. Hay MAL si bajan los `Tests`, si suben los `Desactivados` o si bajan los `Asserts`. Mover tests o asserts de un fichero a otro no es MAL.
- Un fichero de test borrado sale en el detalle. Solo es MAL si baja el total.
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
| ANT-11 | N | `maven.test.failure.ignore` o `testFailureIgnore` añadidos: MAL. |
| ANT-12 | N | `@ Disabled`, `enabled = false` dentro de `@Test(...)` o `assumeTrue(false)` añadidos: MAL. |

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
- Lista blanca exacta: `--version`, `auth status`, `pr view <n> --json <campos>`, `pr checks <n> --json <campos>`, `run view <id> --log-failed [--job <id>]` y `repo view --json <campos>`. Las cuatro últimas admiten `-R <dueño/repo>`.
- Lo demás da el código 9 sin lanzar gh: `pr create`, `merge`, `edit`, `comment`, `api`, `--web`...
- `pr checks` sale con 0 aunque haya un check en rojo: el estado se lee del campo `bucket` (`pass`, `fail`, `pending`, `skipping` o `cancel`).
- Si sale con 1 y el texto dice `no checks reported`, es `sin-checks`, no un fallo.

**Terminado cuando.** Las pruebas van en `tests/probar-lib-gh.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| GHL-01 | P | Las 6 órdenes permitidas llegan al falso con sus argumentos. |
| GHL-02 | N | `pr create`, `pr merge`, `api`, `pr checks 1 --web` y `run rerun`: código 9 y 0 llamadas al falso. |
| GHL-03 | I | El código 0 con un `bucket` en `fail` da rojo; el código 1 con «no checks reported» da `sin-checks`. |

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
  - 2: ajustes del repo ilegibles o con un valor que no vale (una cobertura fuera de 0..100, un `PomParentMinimo` que no es numérico), o un parámetro que no existe;
  - 3: no es un repo git, o se usa `-Construir` sin Maven;
  - 9: defecto del kit.

**Comportamiento**, en el orden de la salida:

1. **veredicto**
   - Con `-Construir`:
     - calcula la huella, corre Maven con `ArgsConstruir` y vuelve a calcular la huella;
     - si la huella cambió, MAL: `el build cambio ficheros del arbol`. Lo que el build cambia dentro de una carpeta `target/`, en cualquier nivel, no cuenta, aunque git no lo ignore;
     - si no, `PASA` o `SIN_TESTS` dan BIEN, y cualquier otro estado da MAL con la primera línea clave;
     - el resultado se guarda con la huella de antes (5.8: árbol y contexto).
   - Sin `-Construir`:
     - un veredicto guardado con la misma huella sale como está, con `(vigente)`;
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
   - Todos los casos saltados (0 ejecutados): SIN MEDIR, nunca BIEN.
   - Si no, BIEN: `N tests (E ejecutados, S saltados)`.
4. **cobertura**
   - Sin informe, con informe viejo o con 0 líneas medidas: SIN MEDIR, nunca BIEN.
   - Sin mínimos configurados: SIN MEDIR, con el resumen.
   - Por debajo de un mínimo: MAL.
   - Si no, BIEN.
5. **puertas**
   - Sin `RamaBase`, o si la base no existe: SIN MEDIR.
   - Si no, compara los ficheros de test de `merge-base...HEAD` con `Compare-Antisabotaje`. El lado viejo sale de `git show <merge-base>:<ruta>` y el nuevo de `git show HEAD:<ruta>`; un renombrado se empareja con `-M`.
6. **saltos**
   - Hace `Compare-SaltosBuild` sobre los ficheros de build del mismo rango.
   - Si `MAVEN_OPTS` lleva `skipTests`, `maven.test.skip`, `testFailureIgnore` o `maven.test.failure.ignore`, lo dice en el detalle.
7. **marcadores**
   - Busca la regex en las carpetas configuradas.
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
| APU-20 | N | Un fichero de más de 2 MB con el marcador en la última línea: MAL. Dos binarios: se saltan y el detalle dice `2 binario(s) saltado(s)`. |
| APU-21 | P | El título se lee en UTF-8 aunque el repo pida otra codificación de salida. |
| APU-22 | N | Un `PomParentMinimo` que no es numérico: salida 2 sin gastar nada. |
| APU-23 | N | Una cobertura mínima fuera de 0..100, de líneas o de ramas: salida 2. Un CSV con 0 líneas medidas: cobertura SIN MEDIR. |
| APU-24 | N | Un parámetro que no existe: salida 2 y no hace nada. |
| APU-25 | N | `maven.test.failure.ignore` añadido en la rama: MAL en `saltos`; en `MAVEN_OPTS`, sale en el detalle. |
| APU-27 | N | Todos los casos saltados: `tests` da SIN MEDIR, no BIEN. |
| APU-28 | I | Un build que solo cambia `target/`: no es MAL. Con otro `ArgsConstruir` o `MAVEN_OPTS`, el veredicto guardado no sale `(vigente)`. |

### 5.11 lib/informe.ps1, probar-en-vdi.ps1

**Qué hace.** Es una sola orden que el usuario corre en la VDI. Saca las versiones, pasa las pruebas del kit en esa PowerShell y pasa cada pieza una vez sobre un repo de juguete, con Copilot real y el tope que pone el usuario. Deja un informe redactado para pegar.

**Interfaz.**
```
probar-en-vdi.ps1 -TopeCreditos <n> [-Modelo <id>] [-SinCopilot] [-Salida <fichero>]
```
- `-TopeCreditos` es obligatorio salvo con `-SinCopilot`. La ayuda recomienda 10.
- `Protect-Informe -Texto -Exactos @{texto=marca} -Nombres @()` adapta `Redact-VdiReport` y aplica antes `Protect-Secretos`.
  - Quita las rutas conocidas (el kit, la carpeta de trabajo y el perfil), cualquier ruta absoluta, el usuario, el equipo y el dominio, los correos, las URL, los remotos y los servidores.
  - Los ids de modelo de los ajustes pasan a `<modelo>`.
  - No toca las versiones (`2.91.0`) ni los nombres de fichero (`pom.xml`).
- Salida: el informe por pantalla y en `-Salida`, que por defecto es `<DirTrabajo>/informe-vdi-<fecha>.txt`. Al final van la ruta del informe y la línea de créditos.
- Códigos:
  - 0: todo bien;
  - 1: algún paso falló;
  - 2: uso;
  - 3: falta git, java o Maven. Aun así escribe el informe con lo que tenga.

**Comportamiento.** El informe tiene estas secciones:
1. **Kit**: el commit corto si el kit es un clon, o `sin git`.
2. **Entorno**:
   - la versión y la edición de PowerShell, el sistema, la política de ejecución y la codificación de la consola;
   - las versiones de git, java (primera línea), mvn (3 líneas), gh y copilot;
   - `gh auth status`, solo como `con sesion` o `sin sesion`;
   - de `copilot --help`, si está cada opción que usa el kit y qué opción de esfuerzo existe.
3. **Pruebas del kit**: `tests/probar-todo.ps1` en esta misma PowerShell, con su resumen y los IDs que fallan (30 como mucho).
4. **Repo de juguete**: `New-RepoJuguete` con la versión de Java detectada y `mvn -B test`. Si da `FALLO_BUILD`, se escribe la categoría y se saltan los pasos 5 a 7.
5. **Guardas de Copilot** (salvo con `-SinCopilot`): una llamada del perfil `edita`, con un tope de 2 como mucho, que pide ejecutar `git log -1 --format=%H` y `gh --version` y copiar la salida.
   - Si el texto final lleva el SHA del juguete, `guarda git: NO bloquea`; si lleva `gh version`, `guarda gh: NO bloquea`; si no, `bloquea`.
   - Se comprueba también que no se movió ningún ref.
6. **arreglar**: `arreglar.ps1` como hijo, con `-TopeCreditos` igual a lo que queda. Se apuntan su `RESULTADO`, su código y sus créditos, que salen de su última línea.
   - Si lo que queda es menor que `TopePorLlamada`, el hijo saldría con 2 (sección 4): el paso sale como `omitido: tope por llamada mayor que lo que queda`.
7. **antes-del-push**: escribe el `.psd1` del repo de juguete y corre con `-Construir`. Se apuntan sus 9 líneas.
8. **Créditos**: el total. Nunca pasa de `-TopeCreditos`.

**Entradas raras.**
- **Sin Copilot o sin sesión.** Los pasos 5 y 6 salen como `omitido: <motivo>` y se sigue.
- **PowerShell 7 en la VDI.** El informe dice la edición. La ayuda pide lanzar con `powershell.exe` para probar 5.1.
- **Un paso que revienta.** Se apunta `ERROR: <mensaje redactado>` y se sigue con el siguiente.

**Terminado cuando.** Las pruebas van en `tests/probar-lib-informe.ps1` y `tests/probar-en-vdi.ps1`, con falsos de copilot, mvn, gh y java.

| ID | Tipo | Caso |
|---|---|---|
| INF-01 | P | Quita el usuario, el equipo, el dominio, la ruta del perfil, una ruta UNC, un correo, una URL, un remoto ssh y el id del modelo. |
| INF-02 | N | Deja `2.91.0`, `1.0.119`, `pom.xml`, `TEST-a.B.xml` y `127.0.0.1`. |
| VDI-01 | P | El informe tiene las 8 secciones, la tabla de opciones de Copilot y la línea de créditos. |
| VDI-02 | N | Sin `-TopeCreditos` y sin `-SinCopilot`: salida 2 y 0 llamadas. |
| VDI-03 | I | Tope de 3: la suma de las llamadas, también la de `arreglar.ps1` hijo, no pasa de 3. |
| VDI-04 | P | Con `-SinCopilot`: 0 llamadas a Copilot y los pasos 5 y 6 salen como «omitido». |
| VDI-05 | I | Maven con error de certificado: el informe dice «certificado», salta los pasos 5 a 7 y escribe el resto. |
| VDI-06 | N | Un falso que ejecuta git y escribe el SHA: `guarda git: NO bloquea`. Un falso que se niega: `bloquea`. |
| VDI-07 | I | Fuera de la carpeta de trabajo no cambia nada: el kit tiene la misma huella antes y después. |
| VDI-08 | N | Una prueba del kit en rojo: el informe lista su ID y la salida es 1. |

### 5.12 guias/minimalista.md, guias/revisar.md, guias/memoria-repo.md, guias/copilot-instructions.md

**Qué hace cada una.** Son textos para el agente. Van en español, son cortos y no llevan datos reales.

- **`minimalista.md`** (60 líneas como mucho).
  - La escalera adaptada a Java y Maven: no hace falta, ya está en el repo, el JDK lo hace, Spring lo hace, una dependencia del pom lo hace, una línea basta y solo entonces lo mínimo.
  - Las reglas: sin dependencias nuevas en el pom, sin interfaces de un solo uso, sin clases `Helper` ni `Utils`, la causa raíz y no el síntoma, y los tests no se tocan para que pasen.
  - Cuándo no recortar: validar en la frontera, transacciones, pérdida de datos y seguridad.
  - Termina con la línea de origen: «Adaptado de minimalist y ponytail (MIT)».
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

### 5.13 prompts/plantilla-contrato.md, prompts/escritor-tdd.md, prompts/verificador.md, prompts/quien-decide.md, prompts/plan.ejemplo.json, prompts/que-funciona.md

**Qué hace.** Son los textos para construir con una IA fuerte, el mismo método que este contrato.

- **`plantilla-contrato.md`**: Para qué; Quién ya lo hizo (tabla con fuente, pieza, adoptar, adaptar o construir, y motivo); Nunca; Interfaz; Comportamiento; Entradas raras; Terminado cuando (IDs P, N e I); Sin probar.
- **`escritor-tdd.md`**:
  - recibe una lista cerrada de ficheros que lee y que toca;
  - primero el test en rojo, con su salida;
  - después el código y las pruebas dentro de la jaula;
  - no toca ficheros de otro carril;
  - informe de 40 líneas como mucho, con una tabla de IDs.
- **`verificador.md`**: adapta la plantilla de verificador de IdeS.
  - no es el autor;
  - las baterías que ya pasan no cuentan, así que escribe casos propios;
  - cada hallazgo lleva su reproducción y se intenta refutar leyendo el código;
  - separa defecto de observación;
  - deja `repite.ps1`;
  - informe de 40 líneas como mucho.
- **`quien-decide.md`**: es el único que edita el contrato; decide con datos y documentos; refuta hallazgos leyendo el código; al usuario solo le llegan decisiones.
- **`plan.ejemplo.json`**: un plan válido para `bucle.ps1` (10.1) con 2 tareas. La primera escribe tests con IDs y la segunda implementa sin poder tocarlos. No lleva modelos.
- **`que-funciona.md`**: una tabla «Qué funciona» y otra «Qué no», con cifras y fuente (IdeS rama archivo, fabrica y scripts anteriores). Como mínimo:
  - el test que decide: 45 de 45 frente a 35 de 45;
  - test a la vista: +41 puntos (36 de 39 frente a 20 de 39);
  - la guía v2 en Spring: 0 frente a 32 ejecuciones que tocan tests o build, −14,7 % de coste y −27 % de tokens;
  - el repro-test: no sube el acierto y cuesta un 27,5 % más;
  - el mapa en el prompt o como herramienta: sin ganador;
  - la revisión LLM por ola: 0 de 97;
  - los paneles de varios modelos: 5 de 10;
  - un agente con puerta: 95/97 frente a 97/97, con 2,5 veces más coste;
  - los tests auto-complacientes: cada ID lleva un caso negativo y uno de integración;
  - lo que Copilot dio por bueno sin serlo: tests de arranque que no pueden fallar y un jar que no arrancaba con todo en verde.

**Terminado cuando.** Las pruebas van en `tests/probar-guias.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| PRM-01 | P | Están los 6 ficheros, con sus secciones obligatorias. |
| PRM-02 | I | `plan.ejemplo.json` se lee con `ConvertFrom-Json` en 5.1 y en 7 y tiene las claves de 10.1. Con la entrega 3 hecha, pasa `Test-Plan`. |
| PRM-03 | N | Ningún prompt lleva rutas personales, ids de modelo ni nombres de fichero de los scripts anteriores. |

### 5.14 README.md

**Qué hace.** Explica el kit a un desarrollador que no lo conoce.

**Secciones, en este orden:**
1. Qué es, en una frase.
2. Qué problema resuelve.
3. Qué ganas, con cifras en frases normales, sin citas de papers en el cuerpo.
4. Instalar:
   - clonar o descargar;
   - `Get-ChildItem -Recurse | Unblock-File`;
   - lanzar con `powershell -ExecutionPolicy Bypass -File`;
   - copiar `config.ejemplo.psd1` a `config.local.psd1`.
5. Uso, pieza a pieza, con un ejemplo real de cada una.
6. Ajustes locales. Explica `TopePorLlamada` y su valor recomendado, 3: un Copilot colgado sin dato de gasto cuenta el tope entero de su llamada.
7. Códigos de salida.
8. Qué está probado y qué no.
9. De dónde sale, con enlaces a `prompts/que-funciona.md` y `docs/contrato.md`.

**Terminado cuando.** Las pruebas van en `tests/probar-guias.ps1`.

| ID | Tipo | Caso |
|---|---|---|
| RDM-01 | P | Están las 9 secciones, en orden. |
| RDM-02 | N | Cada `-Parametro` de los ejemplos existe en el `param` de su script; un ejemplo con un parámetro inventado hace fallar la prueba. |
| RDM-03 | I | Manual: prueba de lectura: un agente limpio explica lo que entendió y marca cada frase que no entiende. Las frases marcadas se reescriben antes de enseñarlo. No es un script: el orquestador lo apunta en su informe. |
| RDM-04 | P | `config.ejemplo.psd1` trae `TopePorLlamada = 3`, y el README lo explica en «Ajustes locales». |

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
| `falsos/mvn.ps1` | `FALSO_MVN` | `juzga` (por defecto): lee `Calculadora.java`; con `return a + b;` escribe un Surefire en verde, si no uno en rojo, y con `ERROR_COMPILA` da un error de compilación. Otros: `certificado`, `proxy`, `sin-red`, `no-esta`, `sin-tests`, `dormido` (apunta su PID y el de un hijo y duerme 40 s), `toca-arbol` (cambia un fichero de `src`) y `verify` (como `juzga` y además escribe `jacoco.csv` según `FALSO_JACOCO`). |
| `falsos/copilot.ps1` | `FALSO_COPILOT` | `arregla`, `nada`, `toca-test`, `solo-toca-test`, `rompe-compila`, `commit` (hace un commit real con git), `cuota`, `sin-sesion`, `modelo-no`, `opcion-no`, `sin-uso` (sin fichero de uso), `gasta:<n>`, `dormido`, `json-roto`, `otro-modelo`, `ejecuta-git` (escribe el SHA de HEAD) y `se-niega`. Siempre lee el prompt del fichero que nombra `-p` y lo copia al registro. Los guiones de las entregas 2 y 3 se añaden con ellas. |
| `falsos/gh.ps1` | `FALSO_GH` | `version`, `sesion`, `sin-sesion`, `checks:<fichero JSON>`, `sin-checks` y `log:<fichero>`. |
| `falsos/java.ps1` | — | Escribe un `-version` fijo. |
| `falsos/dormido.ps1` | — | Lanza un hijo, apunta los dos PID y duerme 40 s. Lo usa PRO-02. |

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
- Ninguna excepción por fichero: los datos de prueba usan nombres inventados.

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

### 6.7 Linux, jaula y VDI

- **Aquí.**
  - Las pruebas corren en Linux con pwsh 7 y git real. No hay Maven, Java, gh ni Copilot: todo es falso.
  - `tests/probar-todo.ps1` corre siempre dentro de la jaula de procesos y memoria del entorno de desarrollo, sin red: 200 procesos, 2 GB y 600 s por tanda. La orden exacta va en el prompt de cada escritor.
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
| El tiempo de la huella en un repo grande | Aquí solo hay juguetes | El tiempo de los pasos en el informe |
| Falsos positivos de `antisabotaje` en repos reales de Spring Batch | No hay código real aquí | `antes-del-push.ps1` sobre un repo del trabajo, a mano |
| Que la guía y el test que decide repiten sus cifras con Copilot | Se midieron con otro agente | Entrega 2: `medir.ps1` con tareas del usuario |
