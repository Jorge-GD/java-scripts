# java-scripts

## Qué es
Scripts de PowerShell que ponen reglas a GitHub Copilot CLI cuando trabaja en un proyecto Java con Maven: arreglan un test que falla, comprueban una rama antes del push y prueban que todo funciona en una máquina nueva.
No hace falta instalar nada más que PowerShell, git y Maven. Ninguno hace commit, push ni pull request.

## Qué problema resuelve
Copilot puede trabajar solo, pero sin reglas a su alrededor da por bueno un arreglo que no lo es, cambia los tests para que pasen o gasta más créditos de la cuenta.
Estos scripts hacen lo que Copilot no controla por sí mismo: lo decide un test y no la opinión del modelo, hay un tope de créditos y todo lo que cambia queda en tu carpeta sin commit, para que lo revises tú.
Están pensados para un escritorio de empresa muy cerrado (una VDI, un escritorio virtual) donde no se puede instalar Python ni Node.

## Qué ganas
- **Arreglos que se comprueban.** El script solo da por bueno un arreglo si el test que fallaba ahora pasa. Si Copilot toca un test, se deshace el cambio.
- **Un test a la vista ayuda mucho.** En las pruebas que se hicieron antes de escribir esto, un modelo pequeño arregló 45 de 45 tareas con el test a la vista y 35 de 45 sin verlo.
- **Una guía corta que se nota.** La guía que usa `arreglar.ps1` bajó el coste un 14,7 % en código Spring y dejó en cero las ejecuciones sospechosas (las que tocaban tests o el build): 0, frente a 32 sin guía.
- **Un tope de créditos.** Tú dices cuántos créditos puede gastar una orden y no gasta más. Una llamada que se cuelga cuenta entera.
- **Un informe de la VDI.** Con una sola orden sabes qué funciona en esa máquina y qué no, sin rutas ni nombres tuyos en el informe.

Estas cifras se midieron con otros agentes de IA (Claude), todavía no con Copilot. Más abajo, en «Qué está probado y qué no», está lo que falta.

## Instalar
1. Baja el kit. Con git:
   ```
   git clone <url-del-repositorio> java-scripts
   ```
   O descarga el zip y descomprímelo.
2. En Windows, quita la marca de «descargado de internet» a todos los ficheros. Si no, PowerShell se niega a lanzarlos:
   ```
   cd java-scripts
   Get-ChildItem -Recurse | Unblock-File
   ```
3. Lanza siempre los scripts así, con Windows PowerShell 5.1 o con PowerShell 7 (`pwsh` en lugar de `powershell`):
   ```
   powershell -ExecutionPolicy Bypass -File .\arreglar.ps1 -Test CalculadoraTest
   ```
4. Copia los ajustes de ejemplo a tu fichero local, que no se sube a git, y rellénalo:
   ```
   Copy-Item config.ejemplo.psd1 config.local.psd1
   ```
   Para lo que llama a Copilot necesitas tres claves en `config.local.psd1`:
   ```
   Modelo = '<modelo>'
   TopeCreditos = 10
   TopePorLlamada = 3
   ```
   - `Modelo` es el nombre del modelo de Copilot que quieres usar. `auto` no vale.
   - `TopeCreditos` es el máximo de créditos que gasta una orden.
   - `TopePorLlamada` es el máximo de una sola llamada a Copilot. Vale 0 (lo que quede del tope total) o un número entre 1 y `TopeCreditos`. Recomendado: 3 con un tope de 10.

   Si una llamada a Copilot se cuelga y no deja ningún dato de gasto, el kit no sabe cuánto gastó y la cuenta entera con su tope. Con `TopePorLlamada` en 0 un solo cuelgue se come todo lo que quedaba. Con 3, un cuelgue cuenta 3 y quedan créditos para seguir.

## Uso pieza a pieza
### Arreglar un test: `arreglar.ps1`
Le dices qué test falla y Copilot cambia el código hasta que pasa, con un máximo de intentos (3 por defecto):
```
powershell -ExecutionPolicy Bypass -File .\arreglar.ps1 -Test CalculadoraTest#sumar -Repo ..\mi-proyecto -TopeCreditos 10
```
- `-Test` es la clase del test, con el método si quieres: `Clase`, `Clase#metodo` o varios separados por comas. Sin un test que falle no gasta nada.
- `-Tarea` es un texto opcional para explicar a Copilot qué esperas. `-Modulo` dice en qué módulo trabajar y `-Intentos` va de 1 a 3.
- Al final escribe el resultado (`PASA`, `NO_PASA`, `YA_PASA`...), los ficheros que cambió y los créditos gastados.
- No hace commit: los cambios quedan en tu carpeta para que los mires y los subas tú.

### Comprobar una rama antes del push: `antes-del-push.ps1`
Pasa nueve comprobaciones sin ninguna IA y dice si cada una está bien (`BIEN`), mal (`MAL`) o no se pudo medir (`SIN MEDIR`):
```
powershell -ExecutionPolicy Bypass -File .\antes-del-push.ps1 -Repo ..\mi-proyecto -Titulo "PROY-123 arregla la suma" -Construir
```
- Mira, entre otras cosas, el título de la PR, los tests quitados o desactivados, la cobertura y el `pom.xml`.
- Solo lee. Maven corre únicamente si pones `-Construir`. Con `-Estricto`, un `SIN MEDIR` también cuenta como fallo.
- Las normas de tu equipo van en un fichero que no se sube, `.git/info/java-scripts.psd1`, con `config-repo.ejemplo.psd1` como plantilla.

### Probar en la VDI: `probar-en-vdi.ps1`
Es lo primero que conviene lanzar en una máquina nueva. Mira el entorno, pasa las pruebas del kit, crea un repo de juguete con un test roto y comprueba que todo lo demás funciona de punta a punta:
```
powershell -ExecutionPolicy Bypass -File .\probar-en-vdi.ps1 -TopeCreditos 10
```
- Escribe un informe de texto en la carpeta de trabajo y dice dónde lo dejó. En el informe se quitan el usuario, el equipo, las rutas, los correos y el nombre del modelo, así que se puede compartir.
- Con `-SinCopilot` no llama a Copilot y no gasta créditos. Con `-Salida` eliges dónde se escribe el informe.
- Lo que no puede hacer (por ejemplo, Copilot sin sesión) sale como «omitido» y con su motivo, y el resto sigue.

Otras piezas, todavía sin escribir: medir cuánto ayuda una guía, revisar una rama con Copilot, leer el informe de calidad del equipo, mirar los checks de la PR y un bucle que sigue un plan. Los textos que usarán ya están en `guias/` y `prompts/`.

## Ajustes locales
Hay dos ficheros de ajustes. Ninguno se sube a git, y los dos tienen una plantilla comentada.

| Fichero | Dónde | Plantilla |
|---|---|---|
| Ajustes del kit | `config.local.psd1`, junto a los scripts, o la ruta que digas en la variable de entorno `JSKIT_CONFIG` | `config.ejemplo.psd1` |
| Ajustes del repo | `.git/info/java-scripts.psd1` del proyecto | `config-repo.ejemplo.psd1` |

Lo más útil del fichero del kit:

| Clave | Para qué |
|---|---|
| `Modelo`, `ModeloFuerte` | El modelo de Copilot, y el que se usaría si el primero no basta. |
| `TopeCreditos`, `TopePorLlamada` | Los créditos que puede gastar una orden y una llamada. |
| `Esfuerzo`, `FlagEsfuerzo` | El nivel de esfuerzo de Copilot y el nombre de su opción. `probar-en-vdi.ps1` dice cuál admite tu versión. |
| `CopilotExe`, `GhExe`, `GitExe`, `JavaExe`, `MvnExe` | Dónde está cada programa, si no está en el PATH. |
| `MavenOffline`, `MavenArgsExtra` | Para Maven sin red o con un `settings.xml` propio. |
| `MinutosCopilot`, `MinutosMaven` | Cuánto espera el kit a cada programa antes de pararlo. |
| `DirTrabajo` | Dónde escribe el kit lo que crea. Por defecto, `.trabajo` junto a los scripts. |

Manda lo que pongas en la orden; después, el fichero; por último, el valor por defecto. Si falta un fichero, se usan los valores por defecto.

## Códigos de salida
Todos los scripts usan los mismos códigos:

| Código | Qué quiere decir |
|---|---|
| 0 | Todo bien. |
| 1 | El resultado es negativo: el test no pasa, una comprobación está mal o un paso de la prueba falló. |
| 2 | La orden está mal escrita o falta un ajuste. |
| 3 | Falta un programa o algo del entorno: git, Maven, java o Copilot, o no hay sesión. |
| 4 | Parada de seguridad: Copilot intentó algo que el kit no permite, como cambiar ramas. |
| 5 | No había nada que hacer: por ejemplo, el test ya pasaba. |
| 9 | Un defecto del kit. Deja un `error.log` en la carpeta de la orden. |

## Qué está probado y qué no
- **Probado aquí:** todo el kit tiene pruebas automáticas (casi 250), que corren en Linux con PowerShell 7 y programas de mentira para Maven, git, gh, java y Copilot. Comprueban los códigos de salida, los límites de créditos, que nunca se haga commit ni push y que el informe de la VDI no lleve datos privados.
- **Sin probar en la VDI:** Windows PowerShell 5.1 y Windows en general; el Copilot de verdad (sus opciones, su formato de salida, sus mensajes de error y qué hace al llegar al tope); Maven contra un repositorio privado o con proxy; matar un proceso colgado y sus hijos; y la marca de descarga de los ficheros. Por eso existe `probar-en-vdi.ps1`.
- **Medido con otros agentes, todavía no con Copilot:** las cifras de «Qué ganas». Con el modelo barato de Copilot pueden salir distintas.
- **No incluido todavía:** las piezas de la lista de arriba. Los textos de la revisión y del plan ya están escritos, pero ningún script los usa aún.

## De dónde sale
Este kit se ha hecho con ayuda de una IA (Claude). Una persona decidió qué construir y revisó el resultado. Se escribió a partir de un contrato fijado antes, y las pruebas se escribieron antes que el código.
- Qué se probó antes y qué cifras salieron, con su fuente: [prompts/que-funciona.md](prompts/que-funciona.md).
- El contrato con todo el detalle: [docs/contrato.md](docs/contrato.md).
- La guía para escribir menos código está adaptada de dos proyectos con licencia MIT, minimalist y ponytail.
- La licencia del kit es MIT: mira el fichero `LICENSE`.
