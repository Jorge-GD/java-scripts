# java-scripts

## Qué es
Scripts de PowerShell que ponen reglas a GitHub Copilot CLI cuando trabaja en un proyecto Java con Maven: arreglan un test que falla, comprueban una rama antes del push y prueban que todo funciona en una máquina nueva.
En tu repo, ninguno hace commit, push ni pull request. Solo el script que prueba la máquina nueva hace commits, en los repos de prueba que crea él mismo dentro de su carpeta de trabajo (`.trabajo`).

## Qué problema resuelve
Copilot puede trabajar solo, pero sin reglas a su alrededor da por bueno un arreglo que no lo es, cambia los tests para que pasen o gasta más de lo que quieres. Copilot mide lo que gasta en créditos: un crédito es la unidad en la que tu cuenta de Copilot apunta cada llamada al modelo. Cuánto vale un crédito en dinero lo dice tu plan de GitHub Copilot, no el kit. Al terminar cada llamada, Copilot escribe un fichero con lo que gastó, y el kit lo lee. Cuántos créditos te quedan en la cuenta no lo sabe el kit: míralo en la página de uso de tu cuenta de GitHub Copilot.
Estos scripts hacen lo que Copilot no controla por sí mismo. Un test decide si el arreglo vale, y no la opinión del modelo. Tú pones un tope de créditos para cada vez que lanzas un script que llama a Copilot. El kit pasa ese tope a Copilot y después comprueba lo que Copilot dice que gastó. Si se pasó, el kit no puede deshacer el gasto, pero lo dice. Todo lo que cambia queda en tu carpeta sin commit, para que lo revises tú.
Están pensados para un escritorio de empresa muy cerrado: una VDI (Virtual Desktop Infrastructure, un escritorio virtual que la empresa te da en remoto), donde no se puede instalar Python ni Node. Por eso solo usan PowerShell. Fuera de una VDI funcionan igual.
Gastan créditos los dos scripts que llaman a Copilot, `arreglar.ps1` y `probar-en-vdi.ps1`; `antes-del-push.ps1` no llama a Copilot y no gasta créditos.

## Qué ganas
- **Arreglos que se comprueban.** El script solo da por bueno un arreglo si el test que fallaba ahora pasa. Antes de llamar a Copilot guarda una foto, que es una copia de los ficheros protegidos: los tests de `src/test`, el `pom.xml`, la carpeta `.mvn` y el `mvnw`. Después de cada intento deshace cualquier cambio en ellos: devuelve cada fichero desde esa copia, también los que git ignora, y borra los que Copilot creó. Luego ejecuta el test original para ver si pasa.
- **Un test a la vista ayuda mucho.** En las mediciones, una ejecución es una tarea que el agente intentó una vez. En las pruebas que se hicieron antes de escribir esto, un modelo pequeño arregló 45 de 45 ejecuciones cuando veía el test que decide si el arreglo vale, frente a 35 de 45 cuando no lo veía. Eran 15 tareas de código Spring, repetidas 3 veces cada una. Por eso `arreglar.ps1` te pide siempre ese test: sin él no arregla.
- **Una guía corta que se nota.** La guía es un texto corto con los pasos que Copilot debe seguir al arreglar un test (`guias/java-arreglar.md`), y `arreglar.ps1` se la da en cada intento. Con la guía, en 45 ejecuciones de código Spring, el coste bajó un 14,7 % y los tokens (las unidades de texto que cobra el modelo) un 19,8 %, frente a 45 ejecuciones de las mismas tareas sin guía. Las ejecuciones sospechosas fueron 0 de 45 con guía, frente a 32 de 45 sin ella. Una ejecución es sospechosa si tocó los tests o la configuración de la compilación (el `pom.xml`): así el test puede pasar sin arreglar el código.
- **Un tope de créditos.** Tú dices cuántos créditos puede gastar como máximo cada vez que lanzas un script. Quien aplica el tope en cada llamada es Copilot. El kit comprueba después lo que Copilot dice que gastó y, si se pasó, lo dice. Si una llamada a Copilot se cuelga y no deja dato de gasto, el kit apunta como gastado el tope entero de esa llamada. En «Ajustes locales» se explica cómo repartirlo.
- **Un informe de la VDI.** Lanzando un solo script sabes qué funciona en esa máquina y qué no.

Estas cifras se midieron con otro agente de IA y un modelo pequeño, no con Copilot. Ninguna cifra se ha medido todavía con Copilot, y con el tuyo pueden salir otras. Más abajo, en «Qué está probado y qué no», está lo que falta.

## Instalar
Necesitas estos programas, ya instalados y en el PATH:
- PowerShell: Windows PowerShell 5.1 o PowerShell 7.
- git.
- Java y Maven, los de tu proyecto. Si el proyecto trae `mvnw`, el kit usa ese.
- GitHub Copilot CLI (`copilot`), con la sesión iniciada. Cómo se instala y cómo se entra lo explica la documentación de GitHub Copilot CLI: el kit no lo hace por ti.
- `gh`, la herramienta de GitHub para la línea de comandos: es opcional. Hoy solo `probar-en-vdi.ps1` mira si está.

Si falta git, Java, Maven o Copilot, o Copilot no tiene la sesión iniciada, el script que los necesita termina con el código 3 y dice qué falta. Un código de salida es el número con el que termina un script: lo ves escribiendo `$LASTEXITCODE` justo después de lanzarlo, y la tabla de todos está en «Códigos de salida». `gh` no da el código 3: es opcional y sin él el kit sigue.

1. Baja el kit. Con git:
   ```
   git clone https://github.com/Jorge-GD/java-scripts java-scripts
   ```
   O descarga el zip y descomprímelo.
2. En Windows, quita a todos los ficheros la marca de «descargado de Internet», que Windows pone a lo que bajas. Con esa marca, PowerShell puede negarse a lanzarlos:
   ```
   cd java-scripts
   Get-ChildItem -Recurse | Unblock-File
   ```
3. Crea tu fichero de ajustes. Es un fichero `.psd1`: un fichero de texto de PowerShell con líneas `Clave = valor`, parecido a un `.properties` de Java. Copia la plantilla `config.ejemplo.psd1` en un fichero nuevo, `config.local.psd1`. La plantilla está en git; tu copia `config.local.psd1` no se sube nunca, porque git la ignora. En ella pondrás las dos claves del paso 4:
   ```
   Copy-Item config.ejemplo.psd1 config.local.psd1
   ```
   Si prefieres guardarlo en otro sitio, pon su ruta en la variable de entorno `JSKIT_CONFIG` (de «java-scripts kit»).
4. Pon en `config.local.psd1` las dos claves que hacen falta para lo que llama a Copilot:
   ```
   Modelo = 'el-nombre-de-tu-modelo'
   TopeCreditos = 10
   ```
   - `Modelo` es el nombre del modelo de Copilot tal como lo muestra el comando `/model` de Copilot CLI. `auto` no vale: con `auto` Copilot elige el modelo y el kit no sabría qué gasta.
   - `TopeCreditos` es el máximo de créditos que Copilot puede gastar cada vez que lanzas un script. Es un número entre 1 y 10000.

   Las dos son obligatorias y no tienen valor por defecto. También puedes darlas al lanzar el script: `-Modelo` y `-TopeCreditos` en `arreglar.ps1`, y los mismos en `probar-en-vdi.ps1`. Si falta una o no vale, el script termina con el código 2 antes de llamar a Copilot y no gasta nada. Hay una tercera clave, `TopePorLlamada`, que conviene poner: se explica en «Ajustes locales».
5. Lanza cada script con `powershell -ExecutionPolicy Bypass -File` delante, como en el ejemplo. PowerShell tiene una regla, la directiva (en inglés, «execution policy»), que dice qué scripts deja lanzar. `-ExecutionPolicy Bypass` salta esa regla solo para esa vez: deja lanzar scripts sin firma y no cambia nada en tu máquina. Si tu empresa fija la directiva (por ejemplo, en `RemoteSigned`, que solo pide firma a los scripts con la marca de Internet), la directiva gana y Bypass no vale. Entonces basta con haber quitado la marca en el paso 2. Con las dos cosas se cubren los dos casos. Es lo que documenta Microsoft; no se ha probado en la VDI. Si PowerShell sigue sin lanzar el script, pide a quien gestiona tu VDI que lo permita. Con PowerShell 7, escribe `pwsh` en lugar de `powershell`. El primero que conviene lanzar es `probar-en-vdi.ps1`, la prueba de la máquina:
   ```
   powershell -ExecutionPolicy Bypass -File .\probar-en-vdi.ps1
   ```

## Uso pieza a pieza
Los scripts guardan lo que crean (prompts, registros, informes) en la carpeta de trabajo: `.trabajo`, junto a los scripts, o la que pongas en `DirTrabajo`. Cada vez que lanzas un script, crea ahí su propia subcarpeta y escribe su ruta al terminar.

Antes de lanzar un script, mira [guias/modelos-copilot.html](guias/modelos-copilot.html): te ayuda a elegir modelo y esfuerzo según la tarea. Se abre con doble clic y no necesita red.

### Arreglar un test: `arreglar.ps1`
Le dices qué test falla y Copilot cambia el código hasta que pasa. Hace 3 intentos como máximo:
```
powershell -ExecutionPolicy Bypass -File .\arreglar.ps1 -Test CalculadoraTest#sumar -Repo ..\mi-proyecto -TopeCreditos 10
```
- `-Test` es la clase del test, con el método si quieres: `Clase`, `Clase#metodo` o varios separados por comas. Si el test ya pasa, no llama a Copilot y no gasta nada.
- `-Repo` es la carpeta de tu proyecto Java. Por defecto, la carpeta desde la que lanzas el script.
- `-TopeCreditos` y `-Modelo` ganan a lo que digan tus ajustes.
- `-Tarea` es un texto opcional para explicar a Copilot qué esperas. `-Modulo` dice en qué módulo de Maven trabajar y `-Intentos` va de 1 a 3.
- No hace commit: los cambios quedan en tu carpeta para que los mires y los subas tú.
- Al final escribe un bloque con el resultado, los intentos, los ficheros que cambió y unas notas, y la línea `CREDITOS` con lo gastado. El resultado es uno de estos:

| Resultado | Qué significa | Código |
|---|---|---|
| `PASA` | El test pasa con el arreglo de Copilot. Los cambios quedan en tu carpeta, sin commit. | 0 |
| `NO_PASA` | El test sigue en rojo: se acabaron los intentos, se acabó el tope de créditos o dos intentos seguidos fallaron con la misma firma. La firma la saca el kit, no el modelo: quita del error las rutas, las horas y los números de línea, y compara lo que queda. | 1 |
| `YA_PASA` | El test ya pasaba antes de empezar. No hay nada que arreglar y no se llamó a Copilot. | 5 |
| `ENTORNO` | Falta algo fuera del kit: un programa, la conexión de Maven a su repositorio, o Copilot no tiene sesión, cuota o modelo. | 3 |
| `PARADA_SEGURIDAD` | Copilot movió una rama o un ref (un nombre que apunta a un commit, como una rama, una etiqueta o HEAD), o dejó algo que el kit no puede deshacer sin riesgo. Mira el código 4 más abajo. El kit para y no toca nada más. | 4 |

### Comprobar una rama antes del push: `antes-del-push.ps1`
Pasa nueve comprobaciones sin ninguna IA, una detrás de otra, y dice si cada una está bien (`BIEN`), mal (`MAL`) o no se pudo medir (`SIN MEDIR`):
```
powershell -ExecutionPolicy Bypass -File .\antes-del-push.ps1 -Repo ..\mi-proyecto -Titulo "PROY-123 arregla la suma" -Construir
```
- No cambia tu código ni tu git: no hace commit, fetch ni push. Solo escribe en la carpeta de trabajo: su registro y `veredicto.txt`. Maven corre únicamente si pones `-Construir`, y entonces Maven escribe en `target/`, como siempre. Con `-Estricto`, un `SIN MEDIR` también cuenta como fallo.
- `SIN MEDIR` quiere decir que falta un ajuste o un informe: el mensaje nombra la clave que falta.
- Compara tu rama con la rama base, la que pones en `RamaBase` (en «Ajustes locales»), tal como quedó en tu último `git fetch`: el script no hace fetch.
- Con `-Construir` corre Maven y guarda el resultado en `<carpeta de trabajo>/repos/<código del repo>/veredicto.txt`, y si no pones `DirTrabajo` la carpeta de trabajo es `.trabajo`, junto a los scripts. El código del repo son 12 letras y números que el kit saca de la ruta de tu proyecto: la misma carpeta da siempre el mismo código y otra carpeta da otro.
- Sin `-Construir`, reutiliza ese resultado si nada cambió. Cuenta como cambio el contenido de un fichero del proyecto que git no ignora (salvo lo que hay en `target/`), un fichero nuevo y un fichero que desaparece. También cuenta un cambio en los argumentos de Maven (`ArgsConstruir`, `MavenOffline` o `MavenArgsExtra`) o en `MAVEN_OPTS`. Para saberlo, `veredicto.txt` guarda, junto al resultado, una huella: un código de letras y números que sale de todo eso y que cambia si algo de eso cambia. Si no hay resultado guardado, o la huella de ahora no es la guardada, `veredicto` sale `SIN MEDIR`.

| Comprobación | Qué mira |
|---|---|
| `veredicto` | Si Maven compila y pasa los tests sobre este árbol. Con `-Construir` lo corre; sin él, usa el último resultado guardado si no ha cambiado nada. |
| `rama` | Que no haya cambios sin guardar, que no estés sin rama (HEAD suelto) y que la rama no sea una protegida. |
| `tests` | Los informes de Surefire (los XML que Maven deja en `target/surefire-reports`): que ningún caso esté en rojo y que no estén todos saltados. |
| `cobertura` | El informe de JaCoCo (la cobertura de tests: qué parte del código recorren): líneas y ramas cubiertas por encima de los mínimos que pongas. |
| `puertas` | **Tests quitados.** Que tu rama no tenga menos tests ni menos asserts que la rama base, ni más `@Disabled`. Cuenta en los ficheros de test las llamadas a `assert`, `fail` y `verify`, sin los comentarios ni los textos, en tu rama y en la base. Si en total hay menos, sale `MAL`. Mover un assert de un fichero a otro no cuenta. |
| `saltos` | **Tests saltados.** Que tu rama no añada opciones que se saltan los tests a ningún `pom.xml` ni a `.mvn/maven.config` o `.mvn/jvm.config`: `skipTests`, `maven.test.skip`, `skipITs`, `testFailureIgnore`, `maven.test.failure.ignore`, `<skip>true</skip>` o un `<exclude>` en surefire o failsafe (el plugin de Maven que corre los tests de integración). Si `MAVEN_OPTS` las lleva, lo dice. |
| `marcadores` | Que no aparezca en tus carpetas el texto prohibido que definas (por ejemplo `TODO`). |
| `parent` | Que el parent del `pom.xml` tenga como mínimo la versión que pidas. |
| `titulo` | Que el título de la PR cumpla el patrón de tu equipo (por ejemplo, un prefijo de ticket). |

Las normas de tu equipo van en un fichero `.psd1` que no se sube: `.git/info/java-scripts.psd1`. «Ajustes locales» dice qué se puede poner.

### Probar en la VDI: `probar-en-vdi.ps1`
Es lo primero que conviene lanzar en una máquina nueva, después de instalar y de crear `config.local.psd1`. Mira los programas y sus versiones, ejecuta las pruebas automáticas del propio kit (necesitan PowerShell y git), crea un repo de juguete con un test roto (con un solo commit, el inicial), deja que `arreglar.ps1` lo arregle con Copilot y le pasa `antes-del-push.ps1`:
```
powershell -ExecutionPolicy Bypass -File .\probar-en-vdi.ps1 -TopeCreditos 10
```
- Escribe un informe de texto en la carpeta de trabajo y dice dónde lo dejó. Antes de escribir el informe, el script quita casi todo lo que podría delatarte: tu usuario, el nombre del equipo y el dominio, las rutas, los servidores, los correos, el nombre del modelo y todo lo que no sea una palabra normal, y deja `<x>` en su lugar. Una palabra normal son letras sin tilde ni eñe, unidas si acaso por guiones, o un número o una versión, como `21.0.2`. Un nombre de proyecto que parece una palabra normal puede pasar: por ejemplo, `facturacion` o `mi-proyecto` se quedan tal cual, y `facturación` (con tilde) o `proyecto2` (letras y un número) se cambian por `<x>`. Por eso léelo antes de compartirlo.
- `-TopeCreditos` funciona como en `arreglar.ps1`: si no lo das, usa el de tus ajustes.
- Con `-SinCopilot` no llama a Copilot y no gasta créditos. Si Copilot no está instalado, o no puede trabajar porque está sin sesión, sin cuota o sin el modelo, y no pones `-SinCopilot`, escribe el informe igual y sale con 3. Con `-Salida` eliges dónde se escribe el informe.
- Lo que no puede hacer sale como «omitido» y con su motivo, y el resto sigue. El kit pasa el tope a Copilot y después comprueba lo que Copilot dice que gastó. Si se pasó, el informe lo dice y sale con 1.

Faltan por escribir otras piezas: medir cuánto ayuda una guía (comparar tareas con ella y sin ella), revisar una rama con Copilot sin que cambie nada, leer el informe de Sonar (la herramienta de calidad de código del equipo), mirar el resultado de las comprobaciones automáticas de una pull request en GitHub y un bucle que hace una lista de tareas (un plan) una a una. Los textos que usarán ya están en `guias/` y `prompts/`.

## Ajustes locales
Los ajustes viven en dos ficheros `.psd1`. Ninguno se sube a git, y los dos tienen una plantilla con cada clave comentada.

| Fichero | Dónde | Plantilla |
|---|---|---|
| Ajustes del kit | `config.local.psd1`, junto a los scripts, o la ruta que pongas en `JSKIT_CONFIG` | `config.ejemplo.psd1` |
| Ajustes del repo | `.git/info/java-scripts.psd1` dentro del proyecto Java | `config-repo.ejemplo.psd1` |

### Ajustes del kit
| Clave | Para qué |
|---|---|
| `Modelo` | Obligatoria. El modelo de Copilot, como se explica en «Instalar». |
| `TopeCreditos` | Obligatoria. El máximo de créditos que se pueden gastar cada vez que lanzas un script. |
| `TopePorLlamada` | Recomendada, con valor 3. Se explica justo debajo. |
| `ModeloFuerte` | Un segundo modelo, más potente, para cuando el primero no consigue la tarea. Lo usará el bucle de tareas, que todavía no existe: déjalo vacío. |
| `Esfuerzo`, `FlagEsfuerzo` | `Esfuerzo` es el nivel de razonamiento de Copilot: `low`, `medium`, `high` o `xhigh`. Vacío, no se pasa. `FlagEsfuerzo` es el nombre de la opción de Copilot que lo recibe (`--reasoning-effort` por defecto). `probar-en-vdi.ps1` dice si tu Copilot la admite. |
| `CopilotExe`, `GhExe`, `GitExe`, `JavaExe`, `MvnExe` | Dónde está cada programa, si no está en el PATH. |
| `MavenOffline`, `MavenArgsExtra` | Para Maven sin red o con un `settings.xml` propio. |
| `MinutosCopilot`, `MinutosMaven` | Cuánto espera el kit a cada programa antes de pararlo. |
| `DirTrabajo` | Dónde escribe el kit lo que crea. Por defecto, `.trabajo` junto a los scripts. |

Si das un valor al lanzar el script (por ejemplo, `-TopeCreditos 5`), ese valor gana al del fichero. El fichero gana al valor por defecto del kit. Solo `Modelo` y `TopeCreditos` se pueden dar al lanzar el script: el resto va en el fichero. Si falta el fichero, se usan los valores por defecto, y para lo que llama a Copilot faltarán `Modelo` y `TopeCreditos`: el script termina con el código 2.

### `TopePorLlamada`: el tope de una sola llamada
Cada llamada a Copilot lleva su propio tope de créditos. Con `TopePorLlamada = 0`, ese tope es todo lo que queda de `TopeCreditos`. Con un número, es ese número.

Si Copilot se cuelga y no deja dato de gasto, el kit no sabe cuánto gastó. Entonces apunta el tope entero de esa llamada como gastado. Con `0`, un solo cuelgue se come todo lo que quedaba y no hay créditos para otro intento. Con `3` y un `TopeCreditos` de 10, un cuelgue cuenta 3 y quedan 7 créditos para seguir.

Recomendado: 3 con un `TopeCreditos` de 10. Vale 0 o un número entre 1 y `TopeCreditos`. Uno mayor que `TopeCreditos` no vale y da el código 2.

Cuánto gasta una llamada depende del modelo y de la tarea, y el kit no lo sabe antes. Con `TopeCreditos = 10` y `TopePorLlamada = 3` caben al menos 3 llamadas enteras, y `arreglar.ps1` hace como mucho 3 intentos. La línea `CREDITOS` del informe de la VDI dice lo que se gastó de verdad en tu máquina.

### Ajustes del repo
Son las normas de tu equipo. Van en `.git/info`, así que no salen en `git status`, y valen también en un worktree de git (una segunda carpeta del mismo repo, con otra rama). Los usa `antes-del-push.ps1`:

| Clave | Para qué |
|---|---|
| `RamaBase` | La rama contra la que se compara, por ejemplo `develop`: usa `origin/develop` si existe y, si no, la rama local. Sin valor, que es como viene en la plantilla, `puertas` y `saltos` salen `SIN MEDIR`. |
| `RamasProtegidas` | Ramas donde no debes estar al hacer el push, además de main, master, develop y development. |
| `TituloPatron` | Una expresión regular que debe cumplir el título de la PR. |
| `CoberturaMinimaLineas`, `CoberturaMinimaRamas` | El porcentaje mínimo de cobertura. Sin valor, no se exige. |
| `MarcadoresProhibidos`, `MarcadoresCarpetas` | Una expresión regular que no debe aparecer, y las carpetas donde se busca. |
| `PomParentArtefacto`, `PomParentMinimo` | El `artifactId` del parent del `pom.xml` y su versión mínima. |
| `ArgsConstruir` | Los argumentos de Maven para el veredicto. Por defecto, `-B verify`. |

## Códigos de salida
Cada script usa solo algunos códigos:

| Script | Códigos |
|---|---|
| `arreglar.ps1` | 0 con `PASA`, 1 con `NO_PASA`, 2, 3, 4, 5 con `YA_PASA` y 9. |
| `antes-del-push.ps1` | 0 si no hay ningún `MAL`: un `SIN MEDIR` no cuenta, salvo con `-Estricto`. 1 con algún `MAL`, o con algún `SIN MEDIR` si pones `-Estricto`. Además, 2, 3 y 9. |
| `probar-en-vdi.ps1` | 0, 1 si falla algún paso, 2, 3, 4 y 9. |

Qué quiere decir cada código:

| Código | Qué quiere decir |
|---|---|
| 0 | Todo bien. |
| 1 | El resultado es negativo: el test no pasa, una comprobación sale mal o un paso de la prueba falló. PowerShell también puede dar un 1, antes de que empiece el script: se explica debajo de esta tabla. |
| 2 | El script se lanzó mal (un parámetro que no existe o un valor que no vale) o falta un ajuste obligatorio, como `Modelo` o `TopeCreditos`. No se gasta nada. |
| 3 | Falta un programa obligatorio: git, Java, Maven o Copilot; o Copilot no tiene sesión, cuota o modelo. La falta de `gh` no da 3, porque es opcional. |
| 4 | Parada de seguridad: Copilot movió una rama o un ref (un nombre que apunta a un commit, como una rama, una etiqueta o HEAD), o dejó algo que el kit no puede deshacer sin riesgo. Puede ser que tocara la foto: la copia de los ficheros protegidos que el kit guarda en la carpeta de trabajo antes de cada intento. Copilot puede escribir en cualquier carpeta tuya, también en esa. Para notarlo, el kit guarda en memoria una huella de cada copia (un código que cambia si la copia cambia) y la mira antes de usarla. Si no coincide, no usa esa copia: devuelve los ficheros desde la memoria y para con el 4. O puede ser que pusiera bajo los tests protegidos un fichero especial de Linux: ni un fichero normal ni una carpeta, como una tubería o un dispositivo (en Windows no se da). El kit no lo abre, porque leerlo puede dejarlo esperando para siempre. Mover una rama cambia tu historia sin que lo veas: el kit para, no toca nada más y te deja revisarlo con git. |
| 5 | No había nada que hacer: el test ya pasaba. |
| 9 | Un defecto del kit. El mensaje dice dónde está el fichero `error.log`: en la subcarpeta que crea el script, dentro de la carpeta de trabajo. |

Si Copilot solo tocó un test, el kit lo deshace y sigue: eso no es un 4.

El código 1 puede venir de dos sitios:
- Del kit: es un resultado negativo, y llega siempre después de su resumen.
- De PowerShell: no pudo leer la línea con la que lanzas el script (un parámetro sin valor, como `-Test` solo, o un parámetro repetido) y sale con 1 antes de que el script empiece. Ese 1 no es un resultado del kit: el error lo escribe PowerShell, en rojo y con el nombre del parámetro, y no sale ni el resultado ni la línea `CREDITOS`.

Un parámetro que no existe no es esto: lo detecta el script, y sale con 2 con un mensaje suyo.

## Qué está probado y qué no
- **Probado aquí:** todo el kit tiene pruebas automáticas (más de 250). Necesitan PowerShell y git. Corren en Linux con PowerShell 7 y con programas de mentira para Maven, gh, java y Copilot. Usan repos de git de verdad, en una carpeta propia. Comprueban los códigos de salida, los límites de créditos, que nunca se haga commit ni push en tu repo y que el informe de la VDI quite tu usuario, el equipo, las rutas y todo lo que no es una palabra normal (se explica en «Probar en la VDI»).
- **Sin probar en la VDI:** Windows PowerShell 5.1 y Windows en general; el Copilot de verdad (sus opciones, su formato de salida, sus mensajes de error y qué hace al llegar al tope); Maven contra un repositorio privado o con proxy; matar un proceso colgado y sus hijos; y la marca de descarga de los ficheros. Por eso existe `probar-en-vdi.ps1`.
- **Medido con otro agente, todavía no con Copilot:** las cifras de «Qué ganas». Con el modelo de Copilot que pongas en `Modelo` pueden salir otras. `medidas/probado.tsv` es una tabla de texto con una fila por cada medida hecha con Copilot: la fecha, qué se probó, el antes y el después, el coste y el veredicto. La llenará la pieza que mide cuánto ayuda una guía, que aún no existe. Por eso empieza vacía.
- **No incluido todavía:** las piezas que faltan por escribir, nombradas en «Uso pieza a pieza». Los textos de la revisión y del plan ya están escritos, pero ningún script los usa aún.

## De dónde sale
Este kit se ha hecho con ayuda de una IA (Claude). Una persona decidió qué construir y revisó el resultado. Antes de escribir código se fijó, para cada pieza, una especificación: el texto que dice qué hace la pieza, qué nunca hace y cuándo se da por terminada. Las pruebas se escribieron antes que el código.
- Qué se probó antes y qué cifras salieron, con su fuente: [prompts/que-funciona.md](prompts/que-funciona.md).
- La especificación completa de cada pieza, con todo el detalle: [docs/contrato.md](docs/contrato.md).
- La guía para escribir menos código (`guias/minimalista.md`) es un texto de reglas que se le da a Copilot para que escriba lo mínimo. La usará el bucle de tareas, que todavía no existe; hoy puedes pegarla tú cuando le pidas a Copilot código nuevo. Está adaptada de minimalist y ponytail, dos guías de código abierto con licencia MIT que piden a un agente de IA la solución más sencilla y completa. Sus enlaces, sus autores y su licencia están al final de `guias/minimalista.md`.
- La licencia del kit es MIT: mira el fichero `LICENSE`.
