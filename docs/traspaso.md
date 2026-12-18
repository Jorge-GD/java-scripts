# Traspaso

Para quien siga con el kit, sea una persona o un agente. Lee esto primero y después `docs/contrato.md`.

## Estado (18-12-2026)

**La entrega 1 está hecha.** Tiene estas piezas:

| Pieza | Qué hace |
|---|---|
| Base común (`lib/`) | Lo que usan todos los scripts |
| `arreglar.ps1` | El test decide si el arreglo vale |
| `antes-del-push.ps1` | 9 comprobaciones sin IA |
| `probar-en-vdi.ps1` | Informe del entorno que se puede compartir |
| Guías, prompts y README | Cómo usar el kit y cómo seguir construyéndolo |

**Cómo se probó.** Cada pieza pasó por dos verificadores independientes, cada uno con un modelo distinto. Después hubo rondas de arreglos, cada una con su verificación:
- dos para la base, `arreglar` y `antes-del-push`;
- tres para `probar-en-vdi` y el filtro del informe.

El README pasó cinco pruebas de lectura con un lector que no conocía el kit. La batería tiene 321 casos y dio 0 fallos en tres pasadas seguidas.

**Todavía no se ha probado:**
- Windows PowerShell 5.1;
- Copilot y Maven reales.

Lo dice la sección 9 del contrato. Lo mide `probar-en-vdi.ps1` la primera vez que se corra en la VDI.

**Siguiente paso:**
1. Clonar de nuevo en la VDI.
2. Correr `probar-en-vdi.ps1` (antes, `-SinCopilot`).
3. Traer el informe.

## Qué falta

Las entregas 2 y 3 están en la sección 8 del contrato:

| Pieza | Qué hace |
|---|---|
| `medir.ps1` | Mide si una guía ayuda, con tareas propias |
| `revisar.ps1` | Revisa una rama con Copilot |
| `sonar.ps1` | Lee el Excel de Sonar |
| `checks-pr.ps1` | Lee los checks de una PR |
| `bucle.ps1` | Sigue un plan de tareas, con una puerta entre cada una |

**Las fuentes** están en el repo `IdeS`, rama `archivo`:
- `archivo/fuentes-entregas-2-3/`: el lector de Sonar, los checks de PR y las lecciones de Copilot;
- `archivo/notas/`: la síntesis, los prompts de verificación y las notas de medida.

## Cómo se trabaja aquí

1. **El contrato va primero.** Solo lo edita quien decide (`prompts/quien-decide.md`). Un cambio de comportamiento entra antes en el contrato que en el código.
2. **Los escritores trabajan con TDD contra el contrato.** El test va en rojo en un commit y el código, en otro. Hay un carril por worktree, con ficheros que no se pisan.
3. **Las puertas son tres:**
   - `tests/probar-todo.ps1` en verde;
   - los `.ps1` solo en ASCII;
   - la privacidad a 0.

   La privacidad usa una lista de patrones que no se versiona, `.git/info/privado-patrones.txt`: la lista misma es privada.
4. **Los verificadores son limpios.** Para una pieza nueva van dos, de modelos distintos. Para unos arreglos, uno.
   - Cada verificador deja un `repite.sh`, que vuelve a correr sus casos sin modelo.
   - Un defecto se reproduce con ese script antes de pedir el arreglo.
5. **En Linux, las baterías corren dentro de una jaula de procesos y memoria, con `-p 600 -m 2G`.** El aborto 134 de .NET tuvo dos causas:
   - **Pocas tareas en la jaula.** Cada `pwsh` usa unas 34; con `-p 200` abortaba.
   - **Un fallo de memoria dentro de `Get-Command`** al listar las carpetas del PATH. El kit ya no lo usa: busca los programas carpeta a carpeta con `File.Exists` (PRO-10).

   Si vuelve a salir un 134, busca en la salida `Fatal error` y la pila.
6. **Publicar:**
   - solo `main`, con el autor noreply;
   - un gancho `pre-push` local que pasa la lista de privacidad y comprueba el autor;
   - sin datos del trabajo: ni nombres de lotes, ni claves, ni checks internos, ni ids de modelo.

## Límites conocidos (fuera de ronda)

| Límite | Qué pasa |
|---|---|
| Un proceso hijo que se escapa con `setsid` y `env -i` | Puede tocar un test durante Maven y deshacerlo antes de la comprobación |
| Errores de enlace de PowerShell (un parámetro sin valor) | Salen con 1 y sin línea CREDITOS |
| `<skip>${prop}</skip>` y `-Dtest=` en `maven.config` | Solo los caza la cuenta de tests |
| Enlaces simbólicos en Windows sin permisos de administrador | Dan 9 al restaurar |
| El «bloquea» falso de la guarda de git cuando el agente no copia la salida | Se mira con el JSONL real en la VDI |
| Copilot puede gastar más que el tope que se le pasa | El kit lo dice y sale con 1; no puede impedirlo |
| Un nombre que parece una palabra normal pasa el filtro del informe | El README pide leer el informe antes de compartirlo |
| El filtro del informe quita de más (por ejemplo, nombres de informes de tests) | Se prefirió quitar de más a dejar pasar un dato |
| `-Salida` de `probar-en-vdi.ps1` escribe donde le digas | Es la única escritura fuera de la carpeta de trabajo, y la pide quien lanza el script |
| Una tubería (FIFO) que el agente deje en el juguete, fuera de los tests | Puede colgar el paso 5 de `probar-en-vdi.ps1` en Linux, porque el manifiesto lee cada fichero; en Windows no pasa |
