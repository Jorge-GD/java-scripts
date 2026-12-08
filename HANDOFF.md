# HANDOFF: cómo seguir con la migración (06-12-2026)

Para la IA que sigue con el usuario. Léelo entero antes de contestar. El usuario es junior y quiere todo sencillo: un paso, la línea que tiene que lanzar y qué foto espera la IA.

## Reglas que no se discuten

1. **Meta fija de cada batch:** la CI de la PR en verde y la prueba del usuario en pre, con el jar en su PC (como B5). No hay nada más. No añadas comprobaciones nuevas a mitad de camino: el 04-12 eso creó bucles y el usuario se cansó.
2. **Pasos nuevos, solo para arreglar un rojo** de la CI o de la prueba en pre.
3. **El repo java-scripts es público:** nunca escribas en él, ni en un commit, datos reales (hosts, rutas, nombres de cliente o de empresa, contraseñas, nombres de batch). Los batch se llaman B1 a B5.
4. **Desde el PC del trabajo no se puede hacer push a java-scripts** (da 403). Los pasos nuevos se dan en el chat, no en PROMPTS.txt.
5. **Antes de cada paso de `paso.ps1`, `git pull`** en java-scripts. Sin él se lanza una versión vieja (pasó el 04-12 con un push).
6. **Las cadenas, con `if`:** `.\paso.ps1 1 R53; if ($LASTEXITCODE -eq 0) { .\paso.ps1 1 R38 }`. Con `;` solo, la cadena sigue aunque falle un paso.
7. **No se junta ninguna PR** sin la CI en verde y la prueba en pre. Al configmap no se sube nunca directo a main ni a development: va a su rama y su PR.
8. **Sonar:** todo se arregla en el código. Sin waivers ni falsos positivos.

## Dónde está cada batch

| Batch | Estado | Qué falta |
|---|---|---|
| B1 | R69 hecho (6 Bug de Sonar). Con la cadena R53 → R38 → R39 en marcha | Si R53 sale en verde: R40 (push) y R16 (CI). Luego, la prueba en pre (línea en el AHORA de B1) |
| B2 | Revisión final (R7) en LISTO | R8 (push), R34 (texto de la PR), R38 (CI). Luego, la prueba en pre (línea en el AHORA de B2) |
| B3 | CI 5 de 5 en verde. Carril cerrado | La prueba en pre (AHORA de B3). Después, los ID de la CI (como R15 y R16 de B2), el code owner y juntar las dos PR |
| B4 | Parado en R2 desde el 01-12, a propósito | Todo: ver el plan de abajo |
| B5 | Concluido: probado en pre con el jar en el PC | El cambio que pidieron al usuario, que es aparte |

Los pasos de cada batch están en `PROMPTS.txt`, en su bloque «BATCH n». La línea AHORA de cada bloque dice qué toca.

## Cómo se lanza un paso

```powershell
cd <carpeta de java-scripts>
git pull
.\paso.ps1 <n> <paso>     # por ejemplo: .\paso.ps1 1 R40
```

`paso.ps1` sustituye las carpetas, lanza el paso y acaba con su código de salida (0 bien, distinto de 0 mal). La prueba completa sale con 2 si hay algún caso distinto.

## Si la CI sale en rojo

- **Quality** suele ser la puerta de Sonar. Exige la nota de fiabilidad A, es decir, 0 Bug, también los Minor.
  1. Descarga el xlsx de Issues del análisis de **la rama de la PR** (no de development), posterior al push.
  2. `.\rescate.ps1 -Repo "<migrado>" -Sonar <xlsx>` arregla Bug, Vulnerability, Blocker, Critical y Major. **No coge los Bug Minor**: esos los arregla Copilot en rescate con un texto propio (ver R69 de B1).
  3. Después, como siempre: verify con el test de arranque, prueba completa, cierre, push y CI.
- **Security (trivy):** si sale snappy-java 1.1.10.7, se fija la 1.1.10.9 en dependencyManagement (ver R58 de B3).

## Fallos ya vistos (no repetirlos)

- **Windows PowerShell 5.1:** `ConvertFrom-Json | Where-Object` recibe la lista entera como un objeto; pon `| ForEach-Object { $_ } |` en medio.
- **Un paso que corre mvn** nunca acaba con `$global:LASTEXITCODE = 0`: daría verde con los tests en rojo.
- **git en español** escribe «adelante», no «ahead». Para las guardas, `git status --porcelain=v2 --branch`.
- **Copilot con `-p`** solo llega a las carpetas de `--add-dir`. Sus copias de trabajo van en `resultados\`.
- **El main toma cualquier argumento del programa como fecha o tipo.** La configuración va por variables o `-D`.
- **El jar real** (B5) fallaba en tres cosas que los tests no veían: el main sin `WebApplicationType.NONE`, listeners `@Component` duplicados con la plataforma y `EntityManagerFactoryBuilder` con varios DataSource. El test de arranque construye el contexto como el main.

## La prueba en pre (como B5)

1. En la carpeta del migrado, en el commit subido: `mvn -B package -DskipTests`.
2. En la misma ventana, los valores de pre con `$env:` (nunca en un fichero) y el perfil con `$env:SPRING_PROFILES_ACTIVE`.
3. `java -jar target\<el jar>.jar`, con los argumentos que pase la plataforma, si los hay.
4. Un job cada vez, nunca a la vez que el original. El correo, solo a buzones de prueba.
5. Foto del final del log, con el código de salida.

## Pendiente para todos

- **Una sola petición a plataforma** con una fila por batch: Secret de pre, tablas de Spring Batch, cómo se lanza, convivencia con el viejo, logs y envíos de prueba. Hay que decirles que solo pasen como argumentos los del job (fecha y tipo) y la configuración por variables.
- **Antes de juntar cada PR:** comprobar los ID de CI.
- **Al final:** una pasada completa con un batch, siguiendo solo la herramienta, para ver que un compañero puede hacerlo sin ayuda.

## B4: el plan para hacerlo del tirón

Plan de Fable (06-12), revisado por el organizador. La idea: meter desde el principio todo lo aprendido con B1, B2, B3 y B5 para que la CI salga en verde a la primera.

### Dónde está

- Hecho en rescate: el 55, el 61 y Jackson 3 (R1, mvn test en verde). El parent es ya el de la referencia (Boot 4).
- Última prueba completa (01-12): 88 casos, 53 iguales, 12 distintos de un solo job y 23 sin probar.
- Falta: R2 (2 diferencias de código), R13 (arranque y código de salida), R14 (trivy), la prueba, el cierre, el 56, el configmap, los dos push, la CI y la prueba en pre.

### Por qué es el más difícil

- 6 jobs y 88 casos (B3 tenía 2 y 38). Una prueba completa tarda unos 80 min.
- Habla con servicios REST con reintentos, una base NoSQL, correo con adjuntos y más de una base de datos. Con varios DataSource, el fallo de arranque de B5 es aquí el más probable.
- 23 casos no se pueden probar en local; entre ellos, casi todos los del job de la base NoSQL. Ese job solo se prueba de verdad en pre.
- Cambia datos en otros sistemas y manda correo. En pre no se repite a ciegas.
- El código de salida ya no es el del original: con un job FAILED sale 1, como la referencia. Va dicho en la PR.

### Pasos nuevos de B4

Publicados el 06-12 en el bloque BATCH 4 (commit fa0c522). Para comprobar que tu copia los tiene: `.\paso.ps1 4 R15 -Ver` tiene que enseñar el texto. Si dice «No hay un paso R15», aún no se han publicado: B4 espera.

| Paso | Qué hace |
|---|---|
| R15 | Puerta de rescate, sin IA: árbol limpio y `mvn test` en verde. Va detrás de cada paso de Copilot, porque Copilot acaba con 0 aunque los tests fallen |
| R16 | Copilot arregla ya los Bug de Sonar que salieron en otros batch (S3749, S3077, S1764) |
| R17 | Solo lee: la rama, la PR y los checks de los dos repos |
| R18 | Copilot, solo lee: qué cambia cada job y qué hay que reponer en pre |
| R19 | Solo si Quality sale en rojo: `rescate.ps1 -Sonar` con el xlsx |

R13 pregunta además qué argumentos lee el main. R8 y C3 llevan las guardas de los push; el configmap va contra main.

### Los bloques

Cada bloque es una sola línea en PowerShell, en la carpeta java-scripts, después de un `git pull`. Al acabar, el usuario manda la foto del final y la IA mira la puerta antes de dar el bloque siguiente.

**Bloque 1. Foto de salida (solo lee, unos 10 min)**
```powershell
.\paso.ps1 4 R6; if ($LASTEXITCODE -eq 0) { .\paso.ps1 4 R10 }; if ($LASTEXITCODE -eq 0) { .\paso.ps1 4 R15 }; if ($LASTEXITCODE -eq 0) { .\paso.ps1 4 R17 }
```
- Puerta: R6 sin «FALTA» ni «MAS DE UNA»; R15 con «PUERTA BIEN» y el commit de Jackson 3 en el log; R17 dice si ya hay PR.
- Si sale rojo: si R15 encuentra cambios sin commit en rescate, se miran antes de seguir y se deshacen los que sobran.

**Bloque 2. El código, en rescate (Copilot, unas 2 h)**
```powershell
.\paso.ps1 4 R2; if ($LASTEXITCODE -eq 0) { .\paso.ps1 4 R15 }; if ($LASTEXITCODE -eq 0) { .\paso.ps1 4 R13 }; if ($LASTEXITCODE -eq 0) { .\paso.ps1 4 R15 }; if ($LASTEXITCODE -eq 0) { .\paso.ps1 4 R16 }; if ($LASTEXITCODE -eq 0) { .\paso.ps1 4 R15 }
```
- Puerta:
  - R2: los 2 arreglos, cada uno con su test.
  - R13: el main no es web, no hay listeners repetidos y, con varios DataSource, hay un @Primary. El código 0 solo con COMPLETED. Lista las claves nuevas para el configmap: se guardan para C5.
  - R16: la tabla de lo arreglado, o «ninguno».
  - Cada R15: «PUERTA BIEN».
- Si sale rojo: la cadena para sola. Un seguimiento en la misma ventana de Copilot, solo para ese punto, y se relanza la línea desde el paso que falló. Si el mismo punto falla dos veces, se para y se piensa.

**Bloque 3. Trivy, prueba y cierre (sin IA, unas 2 h)**
```powershell
.\paso.ps1 4 R14 -Seguido; if ($LASTEXITCODE -eq 0) { .\paso.ps1 4 R12 }
```
- R14 con `-Seguido` sigue sola con R3, R4 y R5. Mientras corre, ni Copilot ni git en rescate.
- Puerta: R14 con trivy arreglado o «no hace falta». R3 y R4 con 0 distintos y, como mucho, los 23 sin probar de siempre. R5 con el cierre hecho y una cobertura del 80 % o más. R12 ve los envíos y los ficheros de cada job en los dos lados.
- Si sale rojo:
  - Código 2 (casos distintos): foto; arreglo en rescate con un test (Copilot); R15; `.\paso.ps1 4 R3 -Seguido`.
  - Cobertura por debajo del 80 %: `.\rescate.ps1 -Repo "<migrado>" -Cobertura` y R5 otra vez.

**Bloque 4. Configmap y el 56 (Copilot, 1 h, dos ventanas a la vez)**
- Ventana A:
  ```powershell
  .\paso.ps1 4 C1; if ($LASTEXITCODE -eq 0) { .\paso.ps1 4 C2 }; if ($LASTEXITCODE -eq 0) { .\paso.ps1 4 C5 }; if ($LASTEXITCODE -eq 0) { .\paso.ps1 4 C6 }
  ```
- Ventana B:
  ```powershell
  .\paso.ps1 4 R7; if ($LASTEXITCODE -eq 0) { .\paso.ps1 4 R18 }
  ```
- Puerta: C2 y C5 sin PENDIENTE en pre ni en pro (lo de cert va a la PR). C5 lleva las claves nuevas de R13. C6: no falta ninguna variable en ningún entorno. El 56 (R7), uno solo, sin fallos de código. R18 con su tabla.
- Si sale rojo: un PENDIENTE se arregla con un seguimiento en la ventana de C5, y después C6 otra vez. Si el 56 encuentra un fallo real de código: arreglo en rescate con su test, R15, `.\paso.ps1 4 R4 -Seguido` y el 56 una vez más, solo por eso.
- Si ya se tienen los ID de CI, se lanza también R11, y así se ahorra un push.

**Bloque 5. Push y CI**
- R8 y C3 son los push: `paso.ps1` los enseña y el usuario los pega, cada uno en su carpeta. Después, los textos de las PR:
  ```powershell
  .\paso.ps1 4 R9; if ($LASTEXITCODE -eq 0) { .\paso.ps1 4 C4 }
  ```
- Cuando acabe la CI: `.\paso.ps1 4 R17`.
- Puerta: R17 con 5 de 5 en verde sobre el hash del cierre (Quality, trivy, Fortify, SSDLC y Container build). El título de la PR del migrado lleva `[fortify-scan]`, como B3.
- Si sale rojo, se arregla solo ese check:
  - Quality: el xlsx de la rama de la PR y `.\paso.ps1 4 R19`. Lo que quede, también los Bug Minor e Info, lo arregla Copilot en rescate. Después, R15, `.\paso.ps1 4 R4 -Seguido`, R8 y R17.
  - trivy: `dependency:tree` para ver quién trae la CVE, y se fija la versión con el parche en dependencyManagement.
  - Fortify, SSDLC o Container build: foto del log del check, arreglo en rescate con su test y la misma vuelta corta.

### Fin: prueba en pre

Como B5, con el jar del commit subido:
```powershell
& {
  $env:SPRING_PROFILES_ACTIVE = '<perfil de pre>'
  $env:<CLAVE> = Read-Host '<clave de pre>'        # una línea por cada clave de C6
  $env:<CLAVE DEL CORREO> = '<buzón de prueba>'
  java -jar '<carpeta del migrado>\target\<jar>' <solo los argumentos del job>
  "Codigo de salida: $LASTEXITCODE"
}
```
- Primero, un job y una ejecución: el que menos cambia, según R18. Después, el de la base NoSQL. Nunca a la vez que otra prueba ni que el original.
- Si R18 dice que los destinatarios del correo salen de una tabla, ese job no se lanza hasta saber que en pre son de prueba.
- Pasa si sale «Started», no hay traza, acaba solo, el código es 0 y deja lo mismo que el original.
- Si sale rojo: foto del primer «Caused by», sin valores. Un arreglo en rescate y la vuelta corta.
