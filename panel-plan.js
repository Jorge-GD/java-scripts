// Lo genera el mantenedor: los prompts y los pasos de cada batch (por numero). Las rutas y los nombres de tus batch
// los pones en el panel y se quedan en tu navegador.
window.PLAN = {
 "fecha": "2026-11-30",
 "prompts": [
  {
   "n": "12",
   "titulo": "Comprobacion final de un cambio",
   "donde": "ventana",
   "texto": "PROMPT 12 (comprobacion final: pegalo en la ventana de Copilot que acabe de cambiar un test guardado, un caso o rescate, cuando acabe; misma carpeta)\n\nAntes de dar esto por acabado, lanza los casos que has tocado o que salen en tu tabla.\n\nComprobacion final, con la herramienta y no con copias tuyas. Desde la carpeta java-scripts (al lado de los batches), con las rutas del original, del migrado y del JDK del original (preguntamelas si no las sabes), un lanzamiento por job:\n  .\\prueba-local.ps1 -Legacy <original> -Migrado <migrado> -JavaLegacy <JDK del original> -Job <job> -Caso <casos separados por comas>\n- Usa lo mismo que la prueba completa: el ultimo commit de rescate, los tests guardados y las entradas de los casos. Compara igual que ella. No llama a la IA. Tarda unos minutos.\n- No la lances mientras corre la prueba completa de este batch.\n- No hagas commits ni cambios en el repo del original, tampoco en src/test: con un commit nuevo en el original la prueba rehace todos los casos con la IA y pisa los arreglos de las entradas.\n- Si para con \"Con -Caso no llamo a la IA\", dimelo: falta un test guardado o las entradas de un caso, y hay que lanzar la prueba sin -Caso.\n- Si has cambiado un test guardado, lanza ademas el mismo comando con -Rapida en lugar de -Job y -Caso: un caso de cada job, para ver que los demas jobs siguen bien.\nDame la tabla que saca cada lanzamiento (Casos, Iguales, Distintos, Sin probar) con sus lineas de grupos y avisos; para cada caso que no salga igual, por que. Y git status de los dos repos (src/main del original sin tocar) y los commits nuevos de rescate."
  },
  {
   "n": "56",
   "titulo": "Antes del push (solo lee)",
   "donde": "migrado",
   "texto": "PROMPT 56 (antes del push; abre Copilot en la carpeta del migrado; solo lee)\n\nEl cierre ya ha juntado la carpeta de rescate en la rama del migrado. Antes del push, comprueba esto. Solo lees: no hagas commits, push, stash ni cambios en ningun repo. No escribas contrasenas ni valores de secretos: de un secreto, solo su nombre y fichero:linea. Los datos del batch estan en migracion-<batch>\\datos.\n1. La rama: git status -sb; que es la rama de la pasada (ramaOrigen en estado.json); los commits que subiria el push (git log --oneline @{u}..HEAD, o -15 si no tiene upstream); los commits posteriores al cierre (git log --oneline <cierre.sha de estado.json>..HEAD), que no deberian tocar codigo; y los ficheros que subiria fuera de src y pom.xml (git diff --stat @{u}..HEAD -- . ':!src' ':!pom.xml'). Y que la version de Java del despliegue y de la CI del migrado (values y properties.env) tiene el mismo valor exacto que en la referencia, no solo el mismo numero (fichero:linea de los dos); y que el parent del pom y la version de Spring Boot son los de la referencia: si no, dilo, porque la CI de la PR fallara por las CVE de las dependencias.\n2. Los commits que el cierre marco como de configuracion (cierre.revisar en estado.json): de cada uno, que claves cambia y de donde sale su valor (fichero:linea del original si viene de el).\n3. Los avisos del cierre (cierre.avisos en estado.json) que pueden cambiar lo que pasa en el servidor, con cita.\n4. La prueba en local (prueba-local.json): por job, cuantos casos iguales acabaron COMPLETED en los dos lados. Si un job no tiene ninguno, o todos sus iguales son el mismo fallo en los dos lados, dimelo: ese job no se ha probado de verdad.\n5. El repo de configmap (su carpeta es destino en configmap.json):\n   a) si es un repo git; git status; commits sin subir; que PENDIENTE.md no se vaya a subir; que no lleve carpetas ni ficheros de herramientas que no tenga el repo de configmap de referencia; que ningun fichero tenga una contrasena o un token escritos (solo fichero:linea); cuantos <PENDIENTE> quedan en los ficheros por entorno; y que ningun valor lleva el nombre del batch de referencia (nombres de Secret, de configmap, de imagen, de proyecto), y que ninguna ruta del SFTP es la de la referencia. Y de los hallazgos de la revision que lista PENDIENTE.md, cuales siguen en los ficheros (fichero:linea).\n   b) las claves del inventario del original (inventario en configmap.json) que en algun entorno no acaban en ninguna variable del configmap, y si el migrado tiene esa clave con un valor fijo en su application*.yml: entonces el valor de ese entorno se pierde.\n   c) las claves que lee el codigo del migrado (@Value, @ConfigurationProperties, System.getenv, o ${...} que solo definen los perfiles local, dev o test) y no tienen valor en el configmap de pre o de pro.\n   d) si algun entorno tomo los valores de otro (secciones \"Puesto de ...\" de PENDIENTE.md) y cual: pro nunca debe llevar valores de pre. Que cert lleve los valores de pre es lo acordado: no es una duda.\n   e) los secretos que hay que pedir (solo nombres).\n   f) los hallazgos de la revision de PENDIENTE.md: de cada uno, si es real (con cita del fichero del configmap) o no, y por que.\n   g) las variables que el configmap de referencia saca de un Secret: aqui tienen que salir del mismo Secret y con la misma clave, no del fichero de variables con un valor del original.\n6. Acaba con la lista de lo que falta antes del push y los comandos de push que lanzaria yo, sin lanzarlos: la rama del migrado y el configmap a una rama nueva (nunca directo a main ni a development), cada uno con su PR.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "55",
   "titulo": "Correos en los arneses",
   "donde": "migrado",
   "texto": "PROMPT 55 (abre Copilot en la carpeta del migrado; solo en el batch que te diga)\n\nLa prueba local compara lo que escriben el original y el migrado con dos arneses: migracion-<batch>\\prueba-local\\arnes\\original y arnes\\migrado (sus PruebaLocalTest.java). Con los correos no escriben lo mismo: el del original escribe el toString() del contenido MIME, que lleva un @hash distinto en cada ejecucion, y el del migrado escribe solo una parte del cuerpo, normalizada. Por eso los casos con correo salen distintos aunque el correo sea el mismo, y una diferencia real fuera de esa parte no se veria.\nNo escribas contrasenas. No hagas commits en el repo del original y no deshagas el que hay. No toques src del original. En el migrado, solo lo del punto 3 y en la carpeta de rescate.\n1. En los dos arneses, el codigo que escribe cada correo en su fichero de correo: dame fichero:linea de los dos.\n2. Deja en los dos el MISMO metodo para escribir un correo: asunto, remitente, destinatarios, el texto entero de cada parte de texto con los saltos de linea como \\n, y de cada adjunto su nombre y un SHA-256 de su contenido. Ningun toString() de objetos MIME, no quites texto y no normalices nada mas.\n3. El texto \"null null\" que sale en el migrado: de donde sale (fichero:linea). Si sale de src/main, que hace el original en el mismo caso (fichero:linea). Si el original escribe otra cosa, es una diferencia real: arreglala en la carpeta de rescate con su test unitario y un commit. Si sale del arnes, arregla el arnes para que escriba el valor de verdad.\n4. Comprobacion final, desde la carpeta java-scripts, con un caso con correo de cada job que manda correos (prueba-local-rapida.json dice cuales no eran deterministas):\n.\\prueba-local.ps1 -Legacy \"<original>\" -Migrado \"<migrado>\" -Job <job> -Caso <caso>\nAl arrancar debe decir \"Original con el JDK ... (el guardado de este batch ...)\". Dame si cada caso sale igual o distinto y, si sale distinto, la diferencia entre sus ficheros de correo.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "57",
   "titulo": "Arranque como en el servidor",
   "donde": "rescate",
   "texto": "PROMPT 57 (arranque como en el servidor; abre Copilot en la carpeta de rescate del batch: la del migrado acabada en -rescate)\n\nQuiero saber si el migrado arranca en el servidor igual que el batch de referencia, que alli ya funciona. Los datos del batch estan en la carpeta del migrado (esta, sin -rescate): migracion-<batch>\\datos\\estado.json; legacy es la carpeta del original y plantilla la del batch de referencia. No hagas commits en el repo del original ni en el de referencia, y no deshagas el que hay. No toques la carpeta del migrado: los cambios, solo aqui. Cita fichero:linea de todo.\n1. El original: con que argumentos se lanza en el servidor (sus scripts de arranque, como run\\*.sh, y su main) y como elige el job que corre.\n2. La referencia: como recibe y traduce esos argumentos (la clase con el main); que propiedades pone (spring.batch.job.enabled, spring.batch.job.name u otras); cuantos beans Job tiene; si usa @EnableBatchProcessing o DefaultBatchConfiguration; si lanza algun job a mano (JobLauncher, CommandLineRunner, ApplicationRunner); y con que DataSource guarda Spring Batch sus tablas BATCH_.\n3. El migrado (esta carpeta): lo mismo que en el 2. Dos reglas de Spring Boot 3 (guia oficial de migracion a 3.0): con varios beans Job, para lanzar uno al arrancar hay que darle spring.batch.job.name; y @EnableBatchProcessing, o un bean DefaultBatchConfiguration, apaga la configuracion automatica de Spring Batch.\n4. Una tabla, una fila por cada forma de lanzar el original: argumentos | que lanzaria al arrancar la referencia | que lanzaria el migrado (ningun job, cual, todos o error al arrancar) | base de datos de las tablas BATCH_ en cada uno.\n5. Si el migrado hace algo distinto que la referencia en esa tabla: cambialo aqui para que lo haga como la referencia, sin cambiar nada mas, con un test unitario que compruebe, con los argumentos del original, que job se lanza, y Javadoc en las clases y metodos publicos que crees. mvn test en verde y un commit. Si la referencia no sirve de modelo (por ejemplo, el original lanza varios jobs a la vez y la referencia uno), no cambies nada y explicamelo.\n6. Comprobacion final: git status limpio aqui, git log --oneline -3 y la tabla del 4 otra vez, ya con el cambio.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "58",
   "titulo": "Repo de configmap que no es git",
   "donde": "configmap",
   "texto": "PROMPT 58 (repo de configmap nuevo que no es git; abre Copilot en esa carpeta, al lado del migrado)\n\nLa herramienta escribio este repo de configmap sin git, y asi no se puede subir. No escribas contrasenas ni valores de secretos: de un secreto, solo su nombre. No hagas commits en el repo del original y no deshagas el que hay. Sin push.\n1. Busca su repo en el remoto: el mismo nombre que esta carpeta, en la misma organizacion que el repo de configmap de referencia (su carpeta es referencia en <migrado>\\migracion-<batch>\\datos\\configmap.json; mira su git remote -v). Si no existe o no tienes acceso, para y dimelo.\n2. Si existe: clonalo al lado, con el nombre de esta carpeta acabado en -antes; mueve su carpeta .git a esta y deja la -antes como copia, sin .git. Anade PENDIENTE.md a .git\\info\\exclude. Dame git status y git diff --stat.\n   a) Cada linea que antes tenia un valor y ahora tiene <PENDIENTE> u otro valor: fichero:linea | antes | ahora. Si ahora es <PENDIENTE> y el valor de antes es de este batch y no es secreto, pon el de antes.\n   b) Cada fichero que git status da como borrado: que era y si hace falta. Si es configuracion de este batch que el nuevo no tiene, recuperalo con git checkout -- <fichero> y dimelo.\n3. Cada <PENDIENTE> que quede, una fila: entorno | fichero:linea | variable | de donde sale. Ponlo solo si sale de una fuente que puedas citar: el inventario del original (inventario en el mismo configmap.json), el repo de antes o, si es de la plataforma (vale lo mismo en todos los entornos de la referencia y no lleva el nombre de ningun batch), el configmap de referencia. El nombre y la clave de cada Secret, con el mismo patron que la referencia (cita fichero:linea del patron). Lo que no tenga fuente se queda <PENDIENTE>.\n4. Un commit en este repo con lo que haya, sin PENDIENTE.md.\n5. Comprobacion final: git status limpio, git log --oneline -2, cuantos <PENDIENTE> quedan por entorno, que ningun fichero lleva una contrasena o un token (solo fichero:linea) y el mensaje para plataforma: los Secret con sus claves por entorno, sin valores, y lo que siga faltando.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "59",
   "titulo": "Filas desplazadas en un informe",
   "donde": "rescate",
   "texto": "PROMPT 59 (filas desplazadas en un informe; abre Copilot en la carpeta de rescate del batch: la del migrado acabada en -rescate)\n\nEl cierre ha parado: la prueba en local repetida con lo juntado da distintos en un job que en la prueba completa anterior salia igual. En sus diferencias, la misma linea sale en el migrado una fila mas arriba que en el original (por ejemplo, el original en la fila 14 y el migrado en la 13). Manda el original: el migrado tiene que escribir lo mismo y en la misma fila. No hagas commits en el repo del original y no deshagas el que hay. No toques la carpeta del migrado: los cambios, solo aqui. No uses no-aplica.txt ni cambies el arnes para tapar la diferencia.\n1. Lee las diferencias de ese job en migracion-<batch>\\datos\\prueba-local.json (en la carpeta del migrado: esta, sin -rescate) y dame, por caso, la primera fila distinta en cada lado.\n2. Busca el cambio que lo ha movido: git log -p en esta carpeta sobre el codigo que escribe esa hoja y sus tests, desde el commit que probo la prueba completa anterior. Dime commit, fichero:linea y para que se hizo (si fue para que pasara un test unitario, cual).\n3. Arreglalo para que el migrado escriba en la misma fila que el original (cita la linea del original que lo decide). Si un test unitario esperaba la fila desplazada, cambialo a la del original. mvn test en verde y un commit.\n4. Comprobacion final con la herramienta, desde la carpeta java-scripts, solo ese job (todos sus casos), y dame su tabla: todos sus casos tienen que salir igual o sin probar, como en la prueba completa anterior. No la lances mientras corre otra prueba de este batch.\n   .\\prueba-local.ps1 -Legacy \"<original>\" -Migrado \"<migrado>\" -Job <job>\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "60",
   "titulo": "Perfil de Spring al arrancar",
   "donde": "ventana",
   "texto": "PROMPT 60 (en la misma ventana de Copilot del prompt del arranque, si su cambio activa un perfil de Spring al arrancar)\n\nTu cambio del arranque activa un perfil de Spring tambien en el servidor. Antes de probarlo:\n1. Dame cada bean, propiedad o fichero de configuracion que cambia con ese perfil (fichero:linea): datasources, rutas, H2, mocks, servidores falsos de SFTP o de correo, datos de ejemplo.\n2. Si ese perfil solo hace que exista el job, dejalo. Si ademas activa algo de pruebas o de local, no lo actives en el arranque del servidor: deja solo lo necesario para que exista el job, como la referencia. Cambia el test del arranque para que lo compruebe, mvn test en verde y un commit.\n3. Comprobacion final: git status limpio, git log --oneline -3 y, con los argumentos del original, que perfiles quedan activos y que job se lanza.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "61",
   "titulo": "Lo que el servidor hace y la prueba no",
   "donde": "rescate",
   "texto": "PROMPT 61 (lo que el servidor hace y la prueba en local no; abre Copilot en la carpeta de rescate del batch: la del migrado acabada en -rescate)\n\nLa prueba en local lanza cada job desde un test: no mira como acaba el proceso ni que pasa al relanzarlo. Compara el original, la referencia y el migrado en estos puntos. Los datos del batch estan en la carpeta del migrado (esta, sin -rescate): migracion-<batch>\\datos\\estado.json; legacy es la carpeta del original y plantilla la del batch de referencia. No hagas commits en el repo del original ni en el de referencia, y no deshagas el que hay. No toques la carpeta del migrado: los cambios, solo aqui. Cita fichero:linea de todo.\n1. Codigo de salida: con que codigo acaba el proceso cuando el job acaba COMPLETED y cuando acaba FAILED o con una excepcion (System.exit, SpringApplication.exit, ExitCodeGenerator), y que hace con ese codigo el script de arranque del original. El planificador da por bueno un 0.\n2. Relanzar: que pasa si el planificador lanza dos veces seguidas con los mismos argumentos, y si relanza tras un FAILED (incrementer, parametros del job, restartable). Si el original guardaba ese estado en memoria y el migrado en una base, sin incrementer el segundo lanzamiento del migrado con los mismos argumentos falla y el del original no: ahi el incrementer es lo que lo deja igual que el original; no lo quites.\n3. Fin del proceso: si el proceso termina solo cuando acaba el job (spring.main.web-application-type, hilos o pools que se quedan vivos).\n4. JVM: las opciones -X y -D del script de arranque del original (memoria y otras) y si el migrado o el configmap de referencia las ponen. En el contenedor, las opciones de Java y la zona horaria salen sobre todo del fichero de valores del despliegue (values.yaml) del migrado y de la referencia: miralo antes que el Dockerfile. Y la version de Java de esos values frente a la del pom y la de la referencia.\n5. Zona horaria y locale: cuales usa el original (script, -Duser.timezone, TZ) y cuales tendra el migrado en el contenedor (values.yaml del despliegue, configmap, Dockerfile; en values.yaml busca tz y TZ); y donde calcula el batch fechas como hoy, ayer o el mes anterior.\n6. Una tabla: punto | original | referencia | migrado | igual o distinto.\n7. Si el 1 o el 2 salen distintos del original: cambialo aqui para que el migrado haga lo mismo que el original, sin cambiar nada mas, con un test unitario que lo compruebe (para el 1: el mismo codigo que el original cuando el job acaba COMPLETED, cuando acaba FAILED y con una excepcion), y Javadoc en las clases y metodos publicos que crees. mvn test en verde y un commit. Del 3 al 5 no cambies codigo: dime que falta y donde se pondria (configmap o guion de pre).\n8. Comprobacion final: git status limpio aqui, git log --oneline -3 y la tabla del 6 otra vez.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "62",
   "titulo": "Valores de la referencia en el configmap",
   "donde": "configmap",
   "texto": "PROMPT 62 (valores de la referencia en el repo de configmap; abre Copilot en la carpeta del repo de configmap nuevo del batch)\n\nEl repo de configmap nuevo sale del repo de configmap de referencia. Algunos valores son de la plataforma (iguales en todos los batch) y otros son de la aplicacion de referencia y no valen para este batch. No escribas contrasenas ni valores de secretos. No hagas commits en el repo del original ni en el de referencia, y no deshagas el que hay. Sin push. Cambia <migrado> por la carpeta del migrado de este batch. Los datos estan en la carpeta del migrado, no en la referencia: <migrado>\\migracion-<batch>\\datos\\configmap.json (su campo referencia es la carpeta del repo de configmap de referencia) y <migrado>\\migracion-<batch>\\datos\\estado.json (su campo plantilla es la carpeta del repo de aplicacion de referencia).\n1. Busca al lado los repos de configmap de otros batch que ya estan en el remoto (con un nombre del mismo estilo; no la referencia ni las carpetas -antes) y dime cuales usas. Para cada valor de este repo que sea igual que en la referencia (nombres de Secret y sus claves, identificadores de aplicacion o de CI, nombre del configmap, imagen, proyecto de Sonar o Fortify, rutas, hosts), una fila: fichero:linea | valor | igual en los otros batch? | lleva el nombre del batch de referencia?\n2. Si lleva el nombre del batch de referencia, o en los otros batch cambia, es de la aplicacion: ponlo con el mismo patron que en los otros batch pero con este batch (cita el patron) o, si no hay patron, <PENDIENTE: valor de este batch>.\n3. Los ficheros que traia el remoto y la migracion borra o cambia (git diff --stat entre la rama del remoto y HEAD; por ejemplo CODEOWNERS o los workflows de la plataforma): dejalos como en el remoto (git checkout <rama del remoto> -- <fichero>), salvo un valor de este batch. Si crees que sobran, dilo para la PR, pero no los borres. El nombre del configmap (en los ficheros de valores del despliegue) tiene que ser el que espera el despliegue del migrado: buscalo en el repo del migrado y compara con como casan esos dos nombres en la referencia (su repo de aplicacion y su repo de configmap). Dime tambien el nombre del repo remoto de este configmap y el del migrado (git remote -v en los dos): tienen que casar como en la referencia. Si no casan, no cambies nada de esto, para y dimelo.\n4. Un commit con los cambios.\n5. Comprobacion final: git status limpio, git log --oneline -3, la tabla del 1 con lo que ha quedado, cuantos <PENDIENTE> quedan por entorno y el mensaje para plataforma o para el equipo del batch: los Secret con sus claves por entorno (solo nombres) y los valores que tienen que dar ellos.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "63",
   "titulo": "Zona horaria y repos de configmap de todos (solo lee)",
   "donde": "la carpeta padre de java-scripts",
   "texto": "PROMPT 63 (zona horaria y repos de configmap de todos los batch; solo lee; abre Copilot en la carpeta padre de java-scripts, donde estan los batch)\n\nSolo lee: no cambies, no borres ni muevas nada, y sin commits ni push en ningun repo. No hagas commits en el repo del original y no deshagas el que hay. Cada batch tiene sus datos en la carpeta de su migrado, en migracion-(nombre del batch)\\datos\\: estado.json (legacy es la carpeta del original y plantilla la del repo de aplicacion de referencia) y, si ya tiene configmap, configmap.json (destino es la carpeta del repo de configmap nuevo y referencia la del repo de configmap de referencia). Buscalos aqui y en las subcarpetas, hasta 6 niveles, sin entrar en carpetas acabadas en -rescate, -prueba-local o -antes, ni en target o .git. Cita fichero:linea de todo.\n1. Los batch: carpeta del migrado | rama | remoto (git remote get-url origin) | destino del configmap.\n2. Zona horaria. En el repo de aplicacion de referencia y en cada migrado, en su fichero de valores del despliegue (values.yaml, dentro de las carpetas que empiezan por punto; no el del repo de configmap): la linea de la zona horaria (tz o TZ) y las opciones de Java (JAVA_OPTS, -Duser.timezone). En el repo de configmap de cada batch: si alguna variable pone TZ o -Duser.timezone. Una fila por batch: batch | zona en values.yaml (fichero:linea y valor, o no tiene) | zona en las opciones de Java | zona en el configmap | igual que la referencia?\n3. Repos de configmap. Para cada batch: su destino (aunque no sea git) y las demas carpetas de aqui que son clones del mismo remoto (el mismo git remote get-url origin). Una fila por carpeta: carpeta | es el destino de configmap.json? | rama | primera linea de git status -sb y cuantos ficheros sin commit (git status --short) | git log --oneline -3 | marcas <PENDIENTE por entorno (sin contar PENDIENTE.md) | PENDIENTE.md esta en git? Si un batch tiene mas de una carpeta: en que se diferencian sus ficheros (git diff --no-index --stat entre las dos, sin .git) y cual esta mas completa.\n4. Nombres. En cada carpeta de configmap: el nombre del configmap, el de la imagen y la clave del proyecto de Sonar. Tienen que salir del nombre del remoto del migrado, no del nombre de su carpeta. Una fila: carpeta | fichero:linea | valor | casa con el remoto del migrado?\n5. Comprobacion final: git status de cada repo que has mirado, igual que al empezar (no has cambiado nada), y otra vez las tablas del 2 y del 3.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "64",
   "titulo": "Claves con valor por defecto que faltan en un entorno",
   "donde": "configmap",
   "texto": "PROMPT 64 (claves que el migrado lee con un valor por defecto y que un entorno del configmap no pone; abre Copilot en la carpeta del repo de configmap nuevo del batch)\n\nEl migrado lee algunas claves con un valor por defecto (en su application.yml, como ${CLAVE:valor}). Si este repo no las pone en un entorno, alli se usa ese valor por defecto, que puede no valer. PENDIENTE.md las lista en \"Con valor por defecto en el migrado\"; si no tiene esa seccion, sacalas del application.yml del migrado. No escribas contrasenas ni valores de secretos. No hagas commits en el repo del original ni en los de referencia, y no deshagas el que hay. En el migrado no cambies nada. Sin push. Los datos estan en la carpeta del migrado: <migrado>\\migracion-<batch>\\datos\\configmap.json (referencia es la carpeta del repo de configmap de referencia) y <migrado>\\migracion-<batch>\\datos\\estado.json (legacy es el original y plantilla el repo de aplicacion de referencia). Cita fichero:linea de todo.\n1. Una fila por clave y entorno de este repo que el migrado lee con valor por defecto y este repo no pone: clave | valor por defecto en el migrado | valor en el original para ese entorno | lo pone el configmap de referencia en ese entorno? con que valor | valor por defecto en el repo de aplicacion de referencia.\n2. Solo las claves de la tabla: no cambies, alinees ni borres ninguna otra. Las rutas del SFTP y los nombres de fichero son de cada batch: nunca copies los de la referencia. Haz lo que hace la referencia. Si el configmap de referencia la pone en ese entorno, ponla aqui igual, con este batch en lugar del suyo. Si no la pone, no la pongas. Una excepcion: un valor de negocio del original (dias, puertos, limites; no rutas de su servidor, que en el contenedor no existen) distinto del valor por defecto va al entorno donde el original lo tiene. Si dudas, pon <PENDIENTE: el motivo> y apuntalo en PENDIENTE.md.\n3. Un commit con los cambios, sin PENDIENTE.md.\n4. Comprobacion final: la tabla del 1 con una columna mas (que has puesto, o por que nada), git status limpio y git log --oneline -2.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "65",
   "titulo": "Avisos del cierre que no cambian lo que hace el batch",
   "donde": "rescate",
   "texto": "PROMPT 65 (avisos del cierre que no cambian lo que hace el batch; abre Copilot en la carpeta de rescate del batch: la del migrado acabada en -rescate)\n\nEl cierre ya esta hecho y dejo avisos que no lo paran. Estan en la carpeta del migrado (sin -rescate): migracion-<batch>\\datos\\estado.json, en cierre.avisos. Arreglalos aqui sin cambiar lo que hace el batch. No hagas commits en el repo del original y no deshagas el que hay. Cita fichero:linea de todo.\n1. javadoc-tipo y javadoc-metodo: pon el Javadoc que falta, en el idioma del resto del batch, sin tocar el codigo.\n2. estilo-logger: pasa esa clase a @Slf4j de Lombok, como el resto del batch (el campo se llama log), y quita el campo del logger. Nada mas en esa clase. Si el logger tiene un nombre propio (getLogger con un texto) o es de otra clase, no lo cambies y dime si ese nombre sale en la configuracion de logs: puede escribir en otro fichero.\n3. limpieza (puede ser codigo muerto): para cada clase, busca quien la usa en src/main, en la configuracion (yml, properties, xml) y por su nombre en texto (reflexion, nombres de bean). Busca tambien su equivalente en el original (legacy en estado.json): si el original lo usa en algun job, no la borres y dime donde lo usa (job y step) y que hace el migrado en ese mismo step (fichero:linea), o di claro que le falta. Borrala, con sus tests, solo si nadie la usa y el original no usa su equivalente. Si dudas, no la borres y dime por que.\n4. Cualquier otro aviso: dime que es y no lo cambies.\n5. mvn test en verde y un commit.\n6. Comprobacion final: una fila por aviso: aviso | fichero:linea | que has hecho (o por que nada). Despues, git status limpio y git log --oneline -2.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "66",
   "titulo": "Lo que falta en el configmap antes del push",
   "donde": "configmap",
   "texto": "PROMPT 66 (lo que falta en el repo de configmap antes del push; abre Copilot en la carpeta del repo de configmap nuevo del batch)\n\nAntes del push de este repo de configmap, arregla esto. No escribas contrasenas ni valores de secretos. No hagas commits en los repos de referencia ni en el del original, y no deshagas los commits que hay. Sin push. Los datos estan en la carpeta del migrado: <migrado>\\migracion-<batch>\\datos\\configmap.json (referencia es la carpeta del repo de configmap de referencia) y <migrado>\\migracion-<batch>\\datos\\estado.json (legacy es el original y plantilla el repo de aplicacion de referencia). Cita fichero:linea de todo.\n1. Las variables que el configmap de referencia saca de un Secret (por ejemplo la URL, el usuario y la contrasena de la base de Spring Batch): si el migrado las lee, aqui tienen que salir del mismo Secret y con la misma clave, no del fichero de variables. Si el migrado no las lee, no las pongas. El driver de esa base, como en la referencia.\n2. Las claves que lee el migrado (@Value, @ConfigurationProperties o ${...} de su application.yml) y este repo no pone en alguno de sus entornos (pre, pro y los demas que tenga, como cert), o pone con <PENDIENTE>: una fila por clave y entorno con el valor por defecto del migrado (si tiene), el del original en ese entorno (su inventario; si alli esta vacio o no esta, de donde lo sacaba el original: sus properties o un Secret) y el del configmap de referencia en ese mismo entorno. Si el inventario del original tiene esa clave (o la que el original usaba para lo mismo) en ese entorno, va su valor exacto, siempre: tambien las rutas de entrada, salida o copia, los puertos, dias, limites, correos y asuntos. Nunca lo cambies por uno inventado ni por el de la referencia. Solo lo que el original no tiene (servidores de log, endpoints de la plataforma) va como la referencia en ese mismo entorno; en un entorno que el inventario no tiene (como cert), cada clave de negocio lleva el valor de pre (acordado), y lo de la plataforma, como la referencia en ese entorno; si el valor por defecto del migrado ya es el del original, no pongas nada (y quita la linea si tenia <PENDIENTE>). Si no sabes el valor, <PENDIENTE: el motivo> y apuntalo en PENDIENTE.md. Nunca copies rutas del SFTP de la referencia ni cambies claves que no esten en la tabla.\n3. Los ficheros que este repo tiene y el de referencia no: de donde salen (git log --diff-filter=A) y si el despliegue los usa. Si los anadio esta migracion y no los usa nadie, sacalos de git. Y los que traia el remoto y la migracion borra o cambia (git diff --stat entre la rama del remoto y HEAD; por ejemplo CODEOWNERS o los workflows de la plataforma): dejalos como en el remoto, salvo un valor de este batch; si crees que sobran, dilo para la PR, pero no los borres.\n4. La descripcion de la tarea en la CI (properties.env de la carpeta de CI): si es generica o es la de la referencia, pon una de este batch en una linea, con el mismo formato que la referencia.\n5. Un commit, sin PENDIENTE.md.\n6. Comprobacion final: la tabla del 2 con lo que has puesto (o por que nada), de donde sale cada variable del 1 en cada entorno, git status limpio y git log --oneline -3.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "67",
   "titulo": "Las CVE de la CI, sin cambiar de version mayor",
   "donde": "rescate",
   "texto": "PROMPT 67 (las CVE que paran la CI de la PR, sin cambiar de version mayor; abre Copilot en la carpeta de rescate del batch: la del migrado acabada en -rescate)\n\nLa CI de la PR del migrado falla, o fallara, por dependencias con CVE (el analisis SCA y el de la imagen). Arreglalo aqui, en la rama de rescate, no en la carpeta del migrado, sin cambiar la version mayor de nada. Solo el pom y las dependencias: lo de Sonar va aparte. Sin push. No hagas commits en el repo del original ni en el de referencia, y no deshagas los commits que hay. El repo de aplicacion de referencia es plantilla en <migrado>\\migracion-<batch>\\datos\\estado.json.\n1. Antes de tocar nada: git status limpio (si no, para y dimelo) y mvn -q dependency:list -DoutputFile=.rescate\\deps-antes.txt. Compara el parent y la version de Spring Boot, Spring Batch y Spring Framework de aqui con los de la referencia.\n2. Si el parent de la referencia tiene la misma version mayor de Spring Boot, Spring Batch y Spring Framework que el de aqui: ponlo exactamente como en la referencia y quita las versiones fijadas a mano que ya gestiona. Si sube alguna version mayor: no lo pongas, deja el parent de ahora y ve al 4. No anadas ni quites dependencias.\n3. mvn test en verde. Si algo falla por el parent nuevo, arreglalo sin cambiar lo que hace el batch; si no puedes, vuelve al parent de antes (git checkout -- pom.xml), dime por que y sigue con el 4.\n4. Las CVE criticas y altas: estan en el log del ultimo run de la PR (en la carpeta del migrado: gh run list --limit 3 y gh run view <id> --log-failed); si la PR aun no tiene run, en el informe de la CI de otro batch con el mismo parent. Para cada una, la version mas baja que la arregla. Si esa version no cambia la version mayor, subela (con la propiedad de version que gestiona el parent o en dependencyManagement; de Spring Boot, la ultima de su misma version menor). Si solo se arregla con una version mayor, no la toques.\n5. mvn test en verde otra vez y un commit con todo lo del 2 y el 4, en la rama de rescate. Si al final no has cambiado nada, git status limpio y sin commit.\nComprobacion final: al principio, en una linea, cuantas CVE criticas y altas quedan que solo se arreglan con una version mayor. Despues: git log --oneline -3, git status, el resumen de mvn test, mvn -q dependency:list -DoutputFile=.rescate\\deps-despues.txt con las versiones que cambian (antes | despues), y una tabla: CVE | dependencia | version de ahora | version que la arregla | sin version mayor (si o no) | que has hecho.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "68",
   "titulo": "Cobertura para el Quality Gate de Sonar",
   "donde": "rescate",
   "texto": "PROMPT 68 (solo si rescate.ps1 -Cobertura no puede: cobertura para el Quality Gate de Sonar; abre Copilot en la carpeta de rescate del batch: la del migrado acabada en -rescate)\n\nEl Quality Gate de Sonar pide una cobertura minima: el umbral sale en el mensaje de la CI o de Sonar; si no lo encuentras, 65 %. Sonar cuenta lineas y ramas juntas: (lineas cubiertas + ramas cubiertas) / (lineas + ramas). Sube la cobertura con tests nuevos en src/test, aqui en la rama de rescate. No cambies src/main ni pom.xml. Sin push. No hagas commits en el repo del original y no deshagas los commits que hay.\n1. Mide sin tocar el pom: mvn org.jacoco:jacoco-maven-plugin:prepare-agent test org.jacoco:jacoco-maven-plugin:report, y calcula la cobertura como Sonar con target/site/jacoco/jacoco.csv (columnas LINE y BRANCH).\n2. Ordena las clases por lineas y ramas sin cubrir y escribe tests para las primeras hasta pasar el umbral con 5 puntos de margen. Cada test comprueba lo que hace el codigo hoy (salidas y casos de error), con los mocks que ya usan los tests de aqui. Nada de tests que llaman a un metodo sin comprobar nada.\n3. mvn test en verde. Un commit con los tests.\nComprobacion final: la cobertura como Sonar antes y despues, las clases que has cubierto, git log --oneline -2 y git status limpio.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "69",
   "titulo": "Medir el salto a la version mayor de la referencia",
   "donde": "migrado",
   "texto": "PROMPT 69 (medir el salto a la version mayor de la referencia en una copia desechable; abre Copilot en la carpeta del migrado; no cambia nada)\n\nLa referencia usa un parent con otra version mayor de Spring Boot, Spring Batch y Spring Framework. Antes de decidir si este batch se pasa a esas versiones, mide cuanto cambiaria, en una copia desechable. No hagas commits ni push en ningun repo, no cambies la carpeta del migrado ni la de rescate y no deshagas nada; no hagas commits en el repo del original y no deshagas el que hay. El repo de aplicacion de referencia es plantilla en <migrado>\\migracion-<batch>\\datos\\estado.json.\n1. La copia: git worktree add --detach \"<esta carpeta>-mayor\" HEAD (al lado de esta carpeta). Todo lo demas, en esa copia.\n2. En la copia, pon el parent exactamente como en la referencia y los starters de Spring Boot y de Spring Batch con los nombres que usa la referencia (fichero:linea de los dos). No cambies codigo todavia.\n3. mvn -B -q test-compile, con la salida en \"<esta carpeta>-mayor.log\" (al lado, fuera de la copia). Agrupa los errores: paquete o clase movidos, clase o metodo que ya no existe, firma cambiada, configuracion (starters o propiedades), otros. Una tabla: grupo | errores | ficheros | un ejemplo fichero:linea | como lo hace la referencia (fichero:linea) o \"la referencia no lo usa\".\n4. Si hay imports de paquetes movidos, arregla solo esos imports en la copia y vuelve a compilar para ver lo que hay debajo; como mucho 3 vueltas. Apunta los errores antes y despues de cada vuelta.\n5. Si compila: mvn -B test y el resumen (cuantos pasan y, de cada uno que falla, el motivo en una linea). Y las propiedades de Spring Boot y Spring Batch de src/main/resources que la referencia escribe distinto (en el migrado | en la referencia).\n6. El repositorio de Spring Batch: como lo configura el migrado y como la referencia (base de datos o en memoria, clases y anotaciones, fichero:linea), y si las tablas BATCH_ de la base de datos del migrado valen tal cual o piden un cambio (por ejemplo, el nombre de una secuencia).\n7. Al final borra la copia: git worktree remove --force \"<esta carpeta>-mayor\" y git worktree prune. git status de esta carpeta, igual que al principio.\nComprobacion final: primero, en 5 lineas: errores de compilacion al principio y despues de las vueltas, ficheros que habria que cambiar, tests que fallan, y tu estimacion: cuanto es mecanico (imports, nombres) y cuanto pide decidir algo (como se lanza el job, el repositorio, la configuracion). Despues las tablas del 3, el 5 y el 6, git worktree list y git status.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "70",
   "titulo": "Pasar a la version mayor de la referencia (su parent)",
   "donde": "rescate",
   "texto": "PROMPT 70 (pasar el batch a la version mayor de la referencia: el parent de la referencia; abre Copilot en la carpeta de rescate del batch: la del migrado acabada en -rescate)\n\nLa referencia usa un parent con otra version mayor de Spring Boot, Spring Batch y Spring Framework, y ya funciona en el entorno con el. Pasa este batch a ese parent, aqui, en la rama de rescate, sin cambiar lo que hace el batch. Sin push. No hagas commits en el repo del original ni en el de referencia, y no deshagas los commits que hay. El repo de aplicacion de referencia es plantilla en <migrado>\\migracion-<batch>\\datos\\estado.json.\n1. Antes de tocar nada: git status limpio (si no, para y dimelo) y mvn -q dependency:list -DoutputFile=.rescate\\deps-antes.txt.\n2. En el pom: el parent exactamente como en la referencia, y los starters y las dependencias de Spring con los nombres que usa la referencia (fichero:linea de los dos). Quita las versiones que fijen Spring Boot, Spring Batch o Spring Framework a la version vieja.\n3. mvn -B -q test-compile y arregla cada error mirando como lo resuelve la referencia (fichero:linea). Si la referencia no lo usa, sigue la guia de migracion de esa version de Spring Boot y de Spring Batch (paquetes y nombres nuevos, @MockBean pasa a @MockitoBean en los tests). No cambies la logica ni lo que escribe el batch, y no borres ni desactives tests. No cambies como se lanzan los jobs: si el batch los lanza a mano (por ejemplo un CommandLineRunner con JobLauncher), dejalo asi, que JobLauncher sigue en esta version, y no toques spring.batch.job.enabled. Un writer o reader propio que ya no compila: adaptalo a la API nueva sin cambiar lo que escribe o lee.\n4. Las propiedades de src/main/resources y de src/test/resources que la version nueva renombra o ya no lee: con el nombre nuevo, como la referencia. Solo esas: no copies otras diferencias con la referencia. Si el repositorio de Spring Batch (base de datos o en memoria, y su configuracion) no es como el de la referencia, dejalo como el de la referencia y dime que ha cambiado.\n5. mvn -B test en verde. Si un test falla, arregla la causa en el codigo, no el test; si no sabes, para y dime cual falla y por que.\n6. mvn -q dependency:list -DoutputFile=.rescate\\deps-despues.txt y un solo commit: git add de cada fichero que has cambiado, por su ruta.\nComprobacion final: primero, en una linea, cuantos ficheros has cambiado fuera del pom y si mvn test esta en verde. Despues: git log -3 --oneline, git status, el parent de aqui y el de la referencia (Select-String -Path pom.xml,<pom de la referencia> -Pattern \"<parent>\" -Context 0,4), una tabla de los cambios (fichero | que cambia | como lo hace la referencia, fichero:linea) las versiones de Spring Boot, Spring Batch y Spring Framework en deps-antes y en deps-despues, y una tabla de las claves de propiedades que has cambiado de nombre (antes | despues | fichero:linea), porque el configmap tiene que llevar la clave nueva: si no, el valor queda vacio sin ningun error.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  }
 ],
 "pasos": {
  "1": [
   {
    "id": "p59",
    "tipo": "prompt",
    "prompt": "59",
    "hecho": true,
    "nota": "Hecho el 30-11: commit en rescate."
   },
   {
    "id": "p61",
    "tipo": "prompt",
    "prompt": "61",
    "hecho": true,
    "nota": "Hecho el 30-11: commit en rescate."
   },
   {
    "id": "prueba-2",
    "tipo": "comando",
    "comando": "prueba",
    "hecho": true,
    "nota": "Hecha el 30-11: 0 distintos, 13 sin probar."
   },
   {
    "id": "cierre-2",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 30-11: 6 commits juntados, cobertura 78,8 %, 11 avisos."
   },
   {
    "id": "p65",
    "tipo": "prompt",
    "prompt": "65",
    "hecho": true,
    "nota": "Hecho el 30-11: commit en rescate."
   },
   {
    "id": "dudas-65",
    "tipo": "espera",
    "texto": "Hecho el 30-11: no hay que arreglar nada.",
    "hecho": true
   },
   {
    "id": "prueba-3",
    "tipo": "comando",
    "comando": "prueba",
    "hecho": true,
    "nota": "Hecha el 01-12: los 5 distintos eran por la hora; repetidos despues de la 01:00, iguales."
   },
   {
    "id": "p58",
    "tipo": "prompt",
    "prompt": "58",
    "hecho": true,
    "nota": "Hecho el 01-12: un commit en su repo de configmap, sin push."
   },
   {
    "id": "cierre-3",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 01-12: cobertura 78,8 %, 4 avisos de posible codigo muerto."
   },
   {
    "id": "p62",
    "tipo": "prompt",
    "prompt": "62",
    "hecho": true,
    "nota": "Hecho el 01-12: un commit en el configmap; CODEOWNERS y el workflow, como en el remoto."
   },
   {
    "id": "p66",
    "tipo": "prompt",
    "prompt": "66",
    "hecho": true,
    "nota": "Hecho el 01-12: un commit; quedan 6 PENDIENTE en pre y pro y 8 en cert (SFTP y log, del equipo)."
   },
   {
    "id": "p56",
    "tipo": "prompt",
    "prompt": "56",
    "hecho": true,
    "nota": "Hecho el 01-12: limpio en el migrado; parent y Java como la referencia."
   },
   {
    "id": "cobertura",
    "tipo": "espera",
    "texto": "Hecho el 01-12: 78,8 % -> 84,3 %, un commit de tests en rescate.",
    "hecho": true
   },
   {
    "id": "seguimiento-66",
    "tipo": "espera",
    "texto": "Hecho el 01-12: el endpoint de cert y el patron de .gitignore; quedan 6, 6 y 7 PENDIENTE del equipo.",
    "hecho": true
   },
   {
    "id": "push-configmap",
    "tipo": "espera",
    "texto": "Rechazado: el remoto aun no tiene main y la regla de .github es de la organizacion. Ahora, solo leer: el workflow de inicio y el configmap de B3 (paso 2 de COMANDOS).",
    "aLaVez": true
   },
   {
    "id": "cierre-4",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 01-12: 1 commit juntado, cobertura 84,3 %, configmap respetado."
   },
   {
    "id": "push",
    "tipo": "espera",
    "texto": "Ahora: push del migrado y su PR contra development. Despues, el texto de la PR.",
    "aLaVez": true
   },
   {
    "id": "rutas-66",
    "tipo": "espera",
    "texto": "Cuando quieras: las rutas, del inventario del original (texto 5 de COMANDOS); sin push hasta decidir lo de .github."
   },
   {
    "id": "sonar",
    "tipo": "espera",
    "texto": "Corriendo desde las 06:00: rescate.ps1 -Sonar, sin ajustes (96 Major; al final, menos de 50). Dejalo acabar.",
    "aLaVez": true
   },
   {
    "id": "prueba-5",
    "tipo": "comando",
    "comando": "prueba",
    "nota": "Despues de -Sonar: la prueba completa (cambia src/main)."
   },
   {
    "id": "cierre-5",
    "tipo": "comando",
    "comando": "cierre",
    "nota": "Despues de la prueba: otro cierre; mirar que ningun commit toque .github en el configmap."
   },
   {
    "id": "push-2",
    "tipo": "espera",
    "texto": "Despues del cierre: git push del migrado (la PR se actualiza sola)."
   }
  ],
  "2": [
   {
    "id": "p60",
    "tipo": "prompt",
    "prompt": "60",
    "hecho": true,
    "nota": "Hecho el 30-11: commit en tu rama."
   },
   {
    "id": "p61",
    "tipo": "prompt",
    "prompt": "61",
    "hecho": true,
    "nota": "Hecho el 30-11: commit en rescate."
   },
   {
    "id": "conflicto-2",
    "tipo": "espera",
    "texto": "Conflicto juntado en rescate el 30-11: los dos lados, mvn test en verde.",
    "hecho": true
   },
   {
    "id": "cierre-3",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 30-11: 25 de 25 iguales."
   },
   {
    "id": "p62",
    "tipo": "prompt",
    "prompt": "62",
    "aLaVez": true,
    "hecho": true,
    "nota": "Hecho el 30-11: nada que cambiar."
   },
   {
    "id": "p56-1",
    "tipo": "prompt",
    "prompt": "56",
    "hecho": true,
    "nota": "Hecho el 01-12: un fichero de salida, la version de Java de la CI y tres cosas del configmap."
   },
   {
    "id": "arreglo-56",
    "tipo": "espera",
    "texto": "Hecho el 01-12: el fichero de salida fuera de git (commit en tu rama).",
    "hecho": true
   },
   {
    "id": "cm-56",
    "tipo": "espera",
    "texto": "Hecho el 01-12: la base de Spring Batch desde el Secret, las claves y la descripcion (commit en el configmap).",
    "hecho": true
   },
   {
    "id": "sonar-b2",
    "tipo": "espera",
    "texto": "Primero, en la carpeta de rescate: la foto de Rule en Sonar, el xlsx y rescate.ps1 -Sonar. Es lo largo (COMANDOS, BATCH 2, paso 1).",
    "aLaVez": true
   },
   {
    "id": "reintentar-b2",
    "tipo": "espera",
    "texto": "Cuando acabe el -Sonar: la foto del final, git pull y -Sonar con -Reintentar (COMANDOS, BATCH 2, paso 1)."
   },
   {
    "id": "p66",
    "tipo": "prompt",
    "prompt": "66",
    "aLaVez": true,
    "nota": "A la vez, en una ventana nueva en la carpeta del configmap: valores exactos del original y sin <PENDIENTE> (COMANDOS, BATCH 2, paso 2)."
   },
   {
    "id": "push-app",
    "tipo": "espera",
    "texto": "A la vez, el push del migrado a tu rama (su PR se actualiza): COMANDOS, BATCH 2, paso 3.",
    "aLaVez": true
   },
   {
    "id": "push",
    "tipo": "espera",
    "texto": "Push del configmap a una rama nueva y su PR contra main: COMANDOS, BATCH 2, paso 4."
   },
   {
    "id": "deprecated-b2",
    "tipo": "espera",
    "texto": "Sin prisa: la foto de los 19 @Deprecated marcados para quitar, en Sonar (COMANDOS, BATCH 2, paso 6)."
   },
   {
    "id": "parent-b2",
    "tipo": "espera",
    "texto": "Ahora, en unos segundos: el parent del pom con Select-String y la foto. Si no es el de la referencia, el PROMPT 70 al acabar el -Sonar (COMANDOS, BATCH 2, paso 5)."
   },
   {
    "id": "ritmo-b2",
    "tipo": "espera",
    "texto": "Ahora: la foto del ritmo del -Sonar desde intentos.tsv (COMANDOS, BATCH 2, paso 7)."
   }
  ],
  "3": [
   {
    "id": "cierre-1",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Juntado en su rama el 30-11."
   },
   {
    "id": "p61",
    "tipo": "prompt",
    "prompt": "61",
    "hecho": true,
    "nota": "Hecho el 30-11: commit en rescate."
   },
   {
    "id": "prueba-2",
    "tipo": "comando",
    "comando": "prueba",
    "hecho": true,
    "nota": "Hecha el 30-11: sin distintos."
   },
   {
    "id": "cierre-2",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Juntado el 30-11; el configmap respeta tus cambios."
   },
   {
    "id": "p62",
    "tipo": "prompt",
    "prompt": "62",
    "aLaVez": true,
    "hecho": true,
    "nota": "Hecho el 30-11: commit en el repo de configmap."
   },
   {
    "id": "p56",
    "tipo": "prompt",
    "prompt": "56",
    "hecho": true,
    "nota": "Hecho el 30-11: un fichero de salida en un commit, dos Javadoc y claves que PRE y PRO no ponen."
   },
   {
    "id": "arreglo-1",
    "tipo": "espera",
    "texto": "Hecho el 30-11: el fichero de salida fuera de git y los dos Javadoc (commit en rescate).",
    "hecho": true
   },
   {
    "id": "prueba-3",
    "tipo": "comando",
    "comando": "prueba",
    "hecho": true,
    "nota": "Hecha el 30-11: sin distintos."
   },
   {
    "id": "cierre-3",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Juntado el 01-12."
   },
   {
    "id": "p64",
    "tipo": "prompt",
    "prompt": "64",
    "hecho": true,
    "nota": "Hecho el 01-12: dias de copia en PRE y PRO. Toco tambien el SFTP, que no se pedia."
   },
   {
    "id": "sftp-64",
    "tipo": "espera",
    "texto": "En la misma ventana del 64, el texto de PROMPTS.txt (COMANDOS, BATCH 3): deja las rutas del SFTP como estaban, sin las de la referencia, en un commit nuevo."
   },
   {
    "id": "p56-2",
    "tipo": "prompt",
    "prompt": "56",
    "hecho": true,
    "nota": "Hecho el 01-12: Java 17 en la CI y la base de Spring Batch en el configmap."
   },
   {
    "id": "java-ci",
    "tipo": "espera",
    "texto": "Hecho el 01-12: Java 21 en la CI, un commit.",
    "hecho": true
   },
   {
    "id": "p66",
    "tipo": "prompt",
    "prompt": "66",
    "aLaVez": true,
    "hecho": true,
    "nota": "Hecho el 01-12: un commit; datasource desde el Secret, rutas de fichero en PRE y PRO."
   },
   {
    "id": "push-app",
    "tipo": "espera",
    "texto": "Hecho el 01-12: push del migrado a una rama nueva y su PR.",
    "hecho": true
   },
   {
    "id": "p67",
    "tipo": "prompt",
    "prompt": "67",
    "hecho": true,
    "nota": "Hecho el 01-12: parado en el punto 2, sin commit. El parent de la referencia sube Spring Boot 3 a 4, Batch 5 a 6 y Framework 6 a 7."
   },
   {
    "id": "sonar-xlsx",
    "tipo": "espera",
    "texto": "Hecho el 01-12: el xlsx de la rama de la PR.",
    "hecho": true
   },
   {
    "id": "sonar",
    "tipo": "espera",
    "texto": "Hecho el 01-12: 37 de 47 arreglados, compila y tests en verde. Quedan 10 atascados (9 de Javadoc) y 1 vulnerabilidad dejada con motivo.",
    "hecho": true
   },
   {
    "id": "pom-rescate",
    "tipo": "espera",
    "texto": "Hecho el 01-12: rescate bien, parent 1.5.0 y sin commit foto.",
    "hecho": true
   },
   {
    "id": "p69",
    "tipo": "prompt",
    "prompt": "69",
    "hecho": true,
    "nota": "Hecho el 01-12: sobre todo mecanico (el pom y 27 ficheros de imports); queda un writer propio con 4 lineas."
   },
   {
    "id": "pom-migrado",
    "tipo": "espera",
    "texto": "Hecho el 01-12: el pom.xml del migrado como en su commit. Falta borrar 4 .TXT sin rastrear (git clean -f, COMANDOS, BATCH 3, paso A).",
    "aLaVez": true
   },
   {
    "id": "sonar-reintentar",
    "tipo": "espera",
    "texto": "Hecho el 01-12: -Reintentar; Sonar queda en 46 de 47. Falta la vulnerabilidad, que va con el 70.",
    "hecho": true
   },
   {
    "id": "p70",
    "tipo": "prompt",
    "prompt": "70",
    "nota": "Ahora, paso C: en una ventana NUEVA en la carpeta de rescate, con el texto de COMANDOS debajo (la vulnerabilidad y las claves del lote 10). Pasa a Spring Boot 4."
   },
   {
    "id": "prueba-4",
    "tipo": "comando",
    "comando": "prueba",
    "nota": "Cuando acabe el 70: una sola prueba para Sonar y el 70. Mira que los jobs lean las propiedades de la clase que partio el lote 10: un prefijo mal puesto da un valor vacio sin error."
   },
   {
    "id": "cobertura",
    "tipo": "espera",
    "texto": "A la vez que la prueba, en otra PowerShell: rescate.ps1 -Cobertura. Solo escribe tests.",
    "aLaVez": true
   },
   {
    "id": "cierre-4",
    "tipo": "comando",
    "comando": "cierre",
    "nota": "Cuando acaben la prueba y la cobertura."
   },
   {
    "id": "push-app-2",
    "tipo": "espera",
    "texto": "git push en la carpeta del migrado: la PR se actualiza sola."
   },
   {
    "id": "push-cm-2",
    "tipo": "espera",
    "texto": "Si el cierre cambia el configmap: git push en su carpeta. Si GitHub lo rechaza, mandame la foto.",
    "aLaVez": true
   },
   {
    "id": "cm-rutas",
    "tipo": "espera",
    "texto": "Hecho el 01-12: las rutas de fichero de pre y pro, del inventario del original (otro commit). 0 PENDIENTE.",
    "hecho": true
   },
   {
    "id": "push",
    "tipo": "espera",
    "texto": "Hecho el 01-12: push del configmap a una rama nueva y su PR contra main.",
    "hecho": true
   },
   {
    "id": "cm-cert",
    "tipo": "espera",
    "texto": "A la vez, paso CM3: en la ventana del 66, cert con los valores de pre (COMANDOS, BATCH 3); despues git push en la carpeta del configmap.",
    "aLaVez": true
   },
   {
    "id": "cm-claves",
    "tipo": "espera",
    "texto": "Solo si el 70 renombra una clave que usa el configmap: un seguimiento en el configmap y git push a su PR. Te doy el texto.",
    "aLaVez": true
   },
   {
    "id": "texto-pr-cm",
    "tipo": "espera",
    "texto": "Cuando quieras: el TEXTO DE LA PR en la ventana de Copilot del configmap, y pegalo en la descripcion de su PR."
   }
  ],
  "4": [
   {
    "id": "p55",
    "tipo": "prompt",
    "prompt": "55",
    "hecho": true,
    "nota": "Hecho el 30-11: los dos arneses miran el correo igual."
   },
   {
    "id": "p61",
    "tipo": "prompt",
    "prompt": "61",
    "hecho": true,
    "nota": "Hecho el 30-11: commit en rescate (codigo de salida). Iba sin rellenar: no vio la referencia."
   },
   {
    "id": "tz",
    "tipo": "espera",
    "texto": "Hecho el 01-12: el migrado tiene la zona horaria igual que los otros.",
    "hecho": true
   },
   {
    "id": "pasada",
    "tipo": "comando",
    "comando": "pasada",
    "hecho": true,
    "nota": "Hecha el 01-12: 88 casos, 0 iguales, 15 distintos. El test del migrado no arranca ningun job."
   },
   {
    "id": "parent",
    "tipo": "espera",
    "texto": "Hecho el 01-12: el parent ya es el de la referencia (Boot 4). El 70 no hace falta.",
    "hecho": true
   },
   {
    "id": "arnes-http",
    "tipo": "espera",
    "texto": "Hecho el 01-12: el test del migrado ya arranca los jobs. Un caso por job: 3 iguales, 2 distintos por el correo y 1 sin probar.",
    "hecho": true
   },
   {
    "id": "arnes-2",
    "tipo": "espera",
    "texto": "En la MISMA ventana de Copilot del arreglo del test, el texto 1 de COMANDOS, BATCH 4: el job sin probar y los dos correos. Foto."
   },
   {
    "id": "prueba-1",
    "tipo": "comando",
    "comando": "prueba",
    "nota": "Cuando el texto 1 acabe y, si hace falta, el arreglo en rescate. Unos 80 min. Foto del final."
   },
   {
    "id": "cierre-1",
    "tipo": "comando",
    "comando": "cierre",
    "nota": "Cuando la prueba salga sin distintos o con los que te diga. Anade -ConfigMapSinInventario pre al comando del cierre: cert toma los valores de negocio de pre."
   }
  ],
  "5": [
   {
    "id": "cierre-1",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 30-11: 2 commits juntados."
   },
   {
    "id": "p57-2",
    "tipo": "prompt",
    "prompt": "57",
    "hecho": true,
    "nota": "Hecho el 30-11: commit en rescate (arranca solo el unico job)."
   },
   {
    "id": "dudas-57",
    "tipo": "espera",
    "texto": "Hecho el 30-11: sin incrementer; la URL de BATCH sale del configmap.",
    "hecho": true
   },
   {
    "id": "incrementer-57",
    "tipo": "espera",
    "texto": "Hecho el 01-12: incrementer y su test (commit en rescate).",
    "hecho": true
   },
   {
    "id": "oracle-57",
    "tipo": "espera",
    "texto": "Hecho el 01-12: la URL de la base de Spring Batch sale de la base de negocio; en la referencia, de un Secret.",
    "hecho": true
   },
   {
    "id": "p61",
    "tipo": "prompt",
    "prompt": "61",
    "hecho": true,
    "nota": "Hecho el 01-12: quito el incrementer, que no se pedia."
   },
   {
    "id": "deshacer-61",
    "tipo": "espera",
    "texto": "Hecho el 01-12: el incrementer otra vez y Java 21 en el despliegue (commits en rescate).",
    "hecho": true
   },
   {
    "id": "cm-secret",
    "tipo": "espera",
    "texto": "Hecho el 01-12: la base de Spring Batch desde el Secret (commit en el configmap bueno).",
    "hecho": true
   },
   {
    "id": "p62",
    "tipo": "prompt",
    "prompt": "62",
    "hecho": true,
    "nota": "Hecho el 30-11: quedan los valores de plataforma."
   },
   {
    "id": "p63",
    "tipo": "prompt",
    "prompt": "63",
    "hecho": true,
    "nota": "Hecho el 30-11: la zona horaria esta igual que la referencia; el configmap bueno es el clon del remoto."
   },
   {
    "id": "prueba-2",
    "tipo": "comando",
    "comando": "prueba",
    "hecho": true,
    "nota": "Hecha el 01-12: 9 de 9 iguales."
   },
   {
    "id": "cierre-2",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 01-12: 5 commits juntados, cobertura 68 % (327 de 481 lineas), 8 avisos de buenas practicas."
   },
   {
    "id": "p56",
    "tipo": "prompt",
    "prompt": "56",
    "hecho": true,
    "nota": "Hecho el 01-12: el migrado, limpio; el parent es el de la referencia (no hace falta el 67). Su punto 5 miro la copia del configmap, no el clon bueno."
   },
   {
    "id": "p66",
    "tipo": "prompt",
    "prompt": "66",
    "hecho": true,
    "nota": "Hecho el 01-12: un commit en el clon bueno. Quedan el Secret del SFTP con el nombre de la referencia y las rutas del SFTP."
   },
   {
    "id": "cobertura",
    "tipo": "espera",
    "texto": "Hecho el 01-12: rescate.ps1 -Cobertura, de 68 % a 77,1 % de lineas. Lo que falta son clases de configuracion que no se proponen.",
    "hecho": true
   },
   {
    "id": "estado-prs",
    "tipo": "espera",
    "texto": "Hecho el 01-12: el migrado tiene su PR 2 en una rama nueva; el configmap, la PR 1 (clon bueno) y la 2 (copia).",
    "hecho": true
   },
   {
    "id": "push",
    "tipo": "espera",
    "texto": "Hecho el 01-12: push del migrado a una rama nueva, con su PR (la 2).",
    "hecho": true
   },
   {
    "id": "cierre-3",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 01-12: 10 commits juntados en la rama de la PR 2, cobertura 77,1 %."
   },
   {
    "id": "cm-arreglo",
    "tipo": "espera",
    "texto": "Hecho el 01-12: un commit en el clon bueno. Secret del SFTP con este batch; quedan 4 <PENDIENTE> por entorno (SFTP y java.io.tmpdir).",
    "hecho": true
   },
   {
    "id": "push-2",
    "tipo": "espera",
    "texto": "Ahora: git push del migrado y el TEXTO DE LA PR (con la nota para el senior).",
    "aLaVez": true
   },
   {
    "id": "cm-negocio",
    "tipo": "espera",
    "texto": "A la vez, en la ventana del arreglo del configmap: el seguimiento (base de negocio, solo lee; fuera java.io.tmpdir, el staging y el puerto si la referencia no los pone).",
    "aLaVez": true
   },
   {
    "id": "push-configmap",
    "tipo": "espera",
    "texto": "Configmap: git push en el clon bueno (PR 1), cerrar la PR 2 de la copia y borrar su rama del remoto. Despues, el TEXTO DE LA PR con los <PENDIENTE> y quien los da."
   },
   {
    "id": "sonar",
    "tipo": "espera",
    "texto": "Con la PR del migrado analizada: la cobertura de Sonar (65 %; si no llega, PROMPT 68). git pull y rescate.ps1 -Sonar sin ajustes, con el xlsx del ultimo analisis del migrado. Menos de 50 Major. Despues, prueba completa, cierre y git push."
   }
  ]
 },
 "porDefecto": [
  {
   "id": "pasada",
   "tipo": "comando",
   "comando": "pasada"
  },
  {
   "id": "cierre",
   "tipo": "comando",
   "comando": "cierre"
  },
  {
   "id": "configmap",
   "tipo": "comando",
   "comando": "configmap"
  },
  {
   "id": "p56",
   "tipo": "prompt",
   "prompt": "56",
   "nota": "En la carpeta del migrado. Solo lee: mandame la foto."
  },
  {
   "id": "push",
   "tipo": "espera",
   "texto": "Push: cuando te lo diga."
  }
 ]
};
