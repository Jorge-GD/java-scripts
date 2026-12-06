// Lo genera el mantenedor: los prompts y los pasos de cada batch (por numero). Las rutas y los nombres de tus batch
// los pones en el panel y se quedan en tu navegador.
window.PLAN = {
 "fecha": "2026-11-30",
 "prompts": [
  {
   "n": "56",
   "titulo": "Antes del push (solo lee)",
   "donde": "migrado",
   "texto": "PROMPT 56 (antes del push; abre Copilot en la carpeta del migrado; solo lee)\n\nEl cierre ya ha juntado la carpeta de rescate en la rama del migrado. Antes del push, comprueba esto. Solo lees: no hagas commits, push, stash ni cambios en ningun repo. No escribas contrasenas ni valores de secretos: de un secreto, solo su nombre y fichero:linea. Los datos del batch estan en migracion-<batch>\\datos.\n1. La rama: git status -sb; que es la rama de la pasada (ramaOrigen en estado.json); los commits que subiria el push (git log --oneline @{u}..HEAD, o -15 si no tiene upstream); los commits posteriores al cierre (git log --oneline <cierre.sha de estado.json>..HEAD), que no deberian tocar codigo; y los ficheros que subiria fuera de src y pom.xml (git diff --stat @{u}..HEAD -- . ':!src' ':!pom.xml'). Y que la version de Java del despliegue y de la CI del migrado (values y properties.env) tiene el mismo valor exacto que en la referencia, no solo el mismo numero (fichero:linea de los dos); y que el parent del pom y la version de Spring Boot son los de la referencia: si no, dilo, porque la CI de la PR fallara por las CVE de las dependencias.\n   Tambien los restos del batch de referencia en el repo del migrado fuera de src: valores de su CI (properties.env, por ejemplo la descripcion de la tarea), lineas de .gitignore o nombres que son de la referencia y no de este batch (fichero:linea de cada uno).\n2. Los commits que el cierre marco como de configuracion (cierre.revisar en estado.json): de cada uno, que claves cambia y de donde sale su valor (fichero:linea del original si viene de el).\n3. Los avisos del cierre (cierre.avisos en estado.json) que pueden cambiar lo que pasa en el servidor, con cita. Y si el parent es de Spring Boot 4: cada import de Jackson 2 que quede en src/main (com.fasterxml.jackson.databind, .core o .datatype; las anotaciones com.fasterxml.jackson.annotation si valen), con fichero:linea. Compila, pero falla en el servidor al leer JSON. Y las carpetas locales del contenedor (file.input, file.output, file.backup y las parecidas): su valor por defecto en el application.yml del migrado y el de la referencia, con fichero:linea de los dos. Si no son iguales (por ejemplo, \".\" frente a una carpeta absoluta), dimelo: se arregla en rescate como la referencia, antes del cierre.\n4. La prueba en local (prueba-local.json): por job, cuantos casos iguales acabaron COMPLETED en los dos lados. Si un job no tiene ninguno, o todos sus iguales son el mismo fallo en los dos lados, dimelo: ese job no se ha probado de verdad.\n5. El repo de configmap (su carpeta es destino en configmap.json):\n   a) si es un repo git; git status; commits sin subir; que PENDIENTE.md no se vaya a subir; que no lleve carpetas ni ficheros de herramientas que no tenga el repo de configmap de referencia; que ningun fichero tenga una contrasena o un token escritos (solo fichero:linea); si el usuario o la contrasena de una base de negocio salen del Secret de Spring Batch (no deben: van en un Secret propio del batch); cuantos <PENDIENTE> quedan en los ficheros por entorno; y que ningun valor lleva el nombre del batch de referencia (nombres de Secret, de configmap, de imagen, de proyecto), y que ninguna ruta del SFTP es la de la referencia. Y de los hallazgos de la revision que lista PENDIENTE.md, cuales siguen en los ficheros (fichero:linea).\n   b) las claves del inventario del original (inventario en configmap.json) que en algun entorno no acaban en ninguna variable del configmap, y si el migrado tiene esa clave con un valor fijo en su application*.yml: entonces el valor de ese entorno se pierde.\n   c) las claves que lee el codigo del migrado (@Value, @ConfigurationProperties, System.getenv, o ${...} que solo definen los perfiles local, dev o test) y no tienen valor en el configmap de pre o de pro.\n   d) si algun entorno tomo los valores de otro (secciones \"Puesto de ...\" de PENDIENTE.md) y cual: pro nunca debe llevar valores de pre. Que cert lleve los valores de pre es lo acordado: no es una duda.\n   e) los secretos que hay que pedir (solo nombres).\n   f) los hallazgos de la revision de PENDIENTE.md: de cada uno, si es real (con cita del fichero del configmap) o no, y por que.\n   g) las variables que el configmap de referencia saca de un Secret: aqui tienen que salir del mismo Secret y con la misma clave, no del fichero de variables con un valor del original.\n6. Acaba con la lista de lo que falta antes del push y los comandos de push que lanzaria yo, sin lanzarlos. Antes, mira si la rama del migrado y la del configmap ya tienen una PR abierta (gh pr list --head <rama> --state open): si la tienen, di su numero; el push la actualiza, y no propongas otra rama ni otra PR. Si no la tienen: la rama del migrado y el configmap a una rama nueva (nunca directo a main ni a development), cada uno con su PR.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "62",
   "titulo": "Valores de la referencia en el configmap",
   "donde": "configmap",
   "texto": "PROMPT 62 (valores de la referencia en el repo de configmap; abre Copilot en la carpeta del repo de configmap nuevo del batch)\n\nEl repo de configmap nuevo sale del repo de configmap de referencia. Algunos valores son de la plataforma (iguales en todos los batch) y otros son de la aplicacion de referencia y no valen para este batch. No escribas contrasenas ni valores de secretos. No hagas commits en el repo del original ni en el de referencia, y no deshagas el que hay. Sin push. Cambia <migrado> por la carpeta del migrado de este batch. Los datos estan en la carpeta del migrado, no en la referencia: <migrado>\\migracion-<batch>\\datos\\configmap.json (su campo referencia es la carpeta del repo de configmap de referencia) y <migrado>\\migracion-<batch>\\datos\\estado.json (su campo plantilla es la carpeta del repo de aplicacion de referencia).\n1. Busca al lado los repos de configmap de otros batch que ya estan en el remoto (con un nombre del mismo estilo; no la referencia ni las carpetas -antes) y dime cuales usas. Para cada valor de este repo que sea igual que en la referencia (nombres de Secret y sus claves, identificadores de aplicacion o de CI, nombre del configmap, imagen, proyecto de Sonar o Fortify, rutas, hosts), una fila: fichero:linea | valor | igual en los otros batch? | lleva el nombre del batch de referencia?\n2. Si lleva el nombre del batch de referencia, o en los otros batch cambia, es de la aplicacion: ponlo con el mismo patron que en los otros batch pero con este batch (cita el patron) o, si no hay patron, <PENDIENTE: valor de este batch>.\n3. Los ficheros que traia el remoto y la migracion borra o cambia (git diff --stat entre la rama del remoto y HEAD; por ejemplo CODEOWNERS o los workflows de la plataforma): dejalos como en el remoto (git checkout <rama del remoto> -- <fichero>), salvo un valor de este batch. Si crees que sobran, dilo para la PR, pero no los borres. El nombre del configmap (en los ficheros de valores del despliegue) tiene que ser el que espera el despliegue del migrado: buscalo en el repo del migrado y compara con como casan esos dos nombres en la referencia (su repo de aplicacion y su repo de configmap). Dime tambien el nombre del repo remoto de este configmap y el del migrado (git remote -v en los dos): tienen que casar como en la referencia. Si no casan, no cambies nada de esto, para y dimelo.\n4. Un commit con los cambios.\n5. Comprobacion final: git status limpio, git log --oneline -3, la tabla del 1 con lo que ha quedado, cuantos <PENDIENTE> quedan por entorno y el mensaje para plataforma o para el equipo del batch: los Secret con sus claves por entorno (solo nombres) y los valores que tienen que dar ellos.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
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
   "texto": "PROMPT 66 (lo que falta en el repo de configmap antes del push; abre Copilot en la carpeta del repo de configmap nuevo del batch)\n\nAntes del push de este repo de configmap, arregla esto. No escribas contrasenas ni valores de secretos. No hagas commits en los repos de referencia ni en el del original, y no deshagas los commits que hay. Sin push. Los datos estan en la carpeta del migrado: <migrado>\\migracion-<batch>\\datos\\configmap.json (referencia es la carpeta del repo de configmap de referencia; inventario es el inventario del original, de donde salen sus valores por entorno: leelo ahi, no en la historia de git de este repo) y <migrado>\\migracion-<batch>\\datos\\estado.json (legacy es el original y plantilla el repo de aplicacion de referencia). Cita fichero:linea de todo.\n1. Las variables que el configmap de referencia saca de un Secret (por ejemplo la URL, el usuario y la contrasena de la base de Spring Batch): si el migrado las lee, aqui tienen que salir del mismo Secret y con la misma clave, no del fichero de variables. Si el migrado no las lee, no las pongas. El driver de esa base, como en la referencia. Si el batch usa ademas una base de negocio (la del original, relacional o documental) distinta de la de Spring Batch: sus credenciales nunca salen del Secret de Spring Batch. Si la referencia conecta con una base de ese mismo tipo, como la referencia (por ejemplo, credenciales montadas como volumen). Si no, de un Secret nuevo, solo para esa base (no el del SFTP ni otro que ya exista): su nombre sigue el mismo patron que los otros Secret propios de la referencia (por ejemplo el del SFTP), y lleva las claves username y password; si la conexion es una URI que lleva dentro el usuario y la contrasena, la URI entera va en ese Secret. Lo crea la plataforma con los valores que usaba el original: dilo para la PR. La URL sin credenciales sale del inventario.\n2. Las claves que lee el migrado (@Value, @ConfigurationProperties o ${...} de su application.yml) y este repo no pone en alguno de sus entornos (pre, pro y los demas que tenga, como cert), o pone con <PENDIENTE>: una fila por clave y entorno con el valor por defecto del migrado (si tiene), el del original en ese entorno (su inventario; si alli esta vacio o no esta, de donde lo sacaba el original: sus properties o un Secret) y el del configmap de referencia en ese mismo entorno. Si el inventario del original tiene esa clave (o la que el original usaba para lo mismo) en ese entorno, va su valor exacto, siempre: tambien los puertos, dias, limites, correos y asuntos. Nunca lo cambies por uno inventado ni por el de la referencia. Con Spring Boot 4 hay claves renombradas (por ejemplo, las de la base documental: spring.data.<base>.* pasa a spring.<base>.*, segun la guia de migracion de Spring Boot 4.0): aqui va el nombre que lee el migrado, con el valor de la clave vieja del inventario, y la vieja se quita si ya no la lee nadie. Las rutas del SFTP (salida, trabajo o staging) tambien: son las carpetas que ya usaba el original en su inventario, y no se piden a plataforma ni al equipo del SFTP. Si una ruta del inventario empieza por varias barras (///), escribela con una sola / al principio: es la misma carpeta. Las carpetas del inventario van SOLO en las claves del SFTP. Las rutas locales del contenedor (las carpetas de su propio disco donde el batch baja, mueve o copia ficheros, por ejemplo file.input, file.output o file.backup) van como la referencia: si la referencia no las pone, quitalas de todos los entornos y comprueba que el valor por defecto del migrado (su application.yml) es una carpeta del contenedor como las de la referencia; si no lo es, dilo y no la cambies. Solo lo que el original no tiene (servidores de log, endpoints de la plataforma) va como la referencia en ese mismo entorno; en un entorno que el inventario no tiene (como cert), cada clave de negocio lleva el valor de pre (acordado), y lo de la plataforma, como la referencia en ese entorno; si el valor por defecto del migrado ya es el del original, no pongas nada (y quita la linea si tenia <PENDIENTE>). Si no sabes el valor, <PENDIENTE: el motivo> y apuntalo en PENDIENTE.md. Nunca copies rutas del SFTP de la referencia ni cambies claves que no esten en la tabla.\n3. Los ficheros que este repo tiene y el de referencia no: de donde salen (git log --diff-filter=A) y si el despliegue los usa. Si los anadio esta migracion y no los usa nadie, sacalos de git. Y los que traia el remoto y la migracion borra o cambia (git diff --stat entre la rama del remoto y HEAD; por ejemplo CODEOWNERS o los workflows de la plataforma): dejalos como en el remoto, salvo un valor de este batch; si crees que sobran, dilo para la PR, pero no los borres.\n4. La descripcion de la tarea en la CI (properties.env de la carpeta de CI): si es generica o es la de la referencia, pon una de este batch en una linea, con el mismo formato que la referencia.\n5. Un commit, sin PENDIENTE.md.\n6. Comprobacion final: la tabla del 2 con lo que has puesto (o por que nada), de donde sale cada variable del 1 en cada entorno, git status limpio y git log --oneline -3.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "68",
   "titulo": "Cobertura para el Quality Gate de Sonar",
   "donde": "rescate",
   "texto": "PROMPT 68 (solo si rescate.ps1 -Cobertura no puede: cobertura para el Quality Gate de Sonar; abre Copilot en la carpeta de rescate del batch: la del migrado acabada en -rescate)\n\nEl Quality Gate de Sonar pide una cobertura minima: el umbral sale en el mensaje de la CI o de Sonar; si no lo encuentras, 65 %. Sonar cuenta lineas y ramas juntas: (lineas cubiertas + ramas cubiertas) / (lineas + ramas). Sube la cobertura con tests nuevos en src/test, aqui en la rama de rescate. No cambies src/main ni pom.xml. Sin push. No hagas commits en el repo del original y no deshagas los commits que hay.\n1. Mide sin tocar el pom: mvn org.jacoco:jacoco-maven-plugin:prepare-agent test org.jacoco:jacoco-maven-plugin:report, y calcula la cobertura como Sonar con target/site/jacoco/jacoco.csv (columnas LINE y BRANCH).\n2. Ordena las clases por lineas y ramas sin cubrir y escribe tests para las primeras hasta pasar el umbral con 5 puntos de margen. Cada test comprueba lo que hace el codigo hoy (salidas y casos de error), con los mocks que ya usan los tests de aqui. Nada de tests que llaman a un metodo sin comprobar nada.\n3. mvn test en verde. Un commit con los tests.\nComprobacion final: la cobertura como Sonar antes y despues, las clases que has cubierto, git log --oneline -2 y git status limpio.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "70",
   "titulo": "Pasar a la version mayor de la referencia (su parent)",
   "donde": "rescate",
   "texto": "PROMPT 70 (pasar el batch a la version mayor de la referencia: el parent de la referencia; abre Copilot en la carpeta de rescate del batch: la del migrado acabada en -rescate)\n\nLa referencia usa un parent con otra version mayor de Spring Boot, Spring Batch y Spring Framework, y ya funciona en el entorno con el. Pasa este batch a ese parent, aqui, en la rama de rescate, sin cambiar lo que hace el batch. Sin push. No hagas commits en el repo del original ni en el de referencia, y no deshagas los commits que hay. El repo de aplicacion de referencia es plantilla en <migrado>\\migracion-<batch>\\datos\\estado.json.\n1. Antes de tocar nada: git status limpio (si no, para y dimelo) y mvn -q dependency:list -DoutputFile=.rescate\\deps-antes.txt.\n2. En el pom: el parent exactamente como en la referencia, y los starters y las dependencias de Spring con los nombres que usa la referencia (fichero:linea de los dos). Quita las versiones que fijen Spring Boot, Spring Batch o Spring Framework a la version vieja.\n3. mvn -B -q test-compile y arregla cada error mirando como lo resuelve la referencia (fichero:linea). Si la referencia no lo usa, sigue la guia de migracion de esa version de Spring Boot y de Spring Batch (paquetes y nombres nuevos, @MockBean pasa a @MockitoBean en los tests). No cambies la logica ni lo que escribe el batch, y no borres ni desactives tests. No cambies como se lanzan los jobs: si el batch los lanza a mano (por ejemplo un CommandLineRunner con JobLauncher), dejalo asi, que JobLauncher sigue en esta version, y no toques spring.batch.job.enabled. Un writer o reader propio que ya no compila: adaptalo a la API nueva sin cambiar lo que escribe o lee.\n4. Jackson: Spring Boot 4 trae Jackson 3 (paquetes tools.jackson.databind y tools.jackson.core; las anotaciones siguen en com.fasterxml.jackson.annotation). Busca com.fasterxml.jackson.databind, com.fasterxml.jackson.core y com.fasterxml.jackson.datatype en src/main y src/test y pasa cada uso a Jackson 3 como la referencia (fichero:linea). Con Jackson 2 compila igual, pero falla al leer JSON (por ejemplo, la respuesta de un REST).\n5. Las propiedades de src/main/resources y de src/test/resources que la version nueva renombra o ya no lee: con el nombre nuevo, como la referencia. Solo esas: no copies otras diferencias con la referencia. Si el repositorio de Spring Batch (base de datos o en memoria, y su configuracion) no es como el de la referencia, dejalo como el de la referencia y dime que ha cambiado.\n6. mvn -B test en verde. Si un test falla, arregla la causa en el codigo, no el test; si no sabes, para y dime cual falla y por que.\n7. mvn -q dependency:list -DoutputFile=.rescate\\deps-despues.txt y un solo commit: git add de cada fichero que has cambiado, por su ruta.\nComprobacion final: primero, en una linea, cuantos ficheros has cambiado fuera del pom y si mvn test esta en verde. Despues: git log -3 --oneline, git status, el parent de aqui y el de la referencia (Select-String -Path pom.xml,<pom de la referencia> -Pattern \"<parent>\" -Context 0,4), una tabla de los cambios (fichero | que cambia | como lo hace la referencia, fichero:linea) las versiones de Spring Boot, Spring Batch y Spring Framework en deps-antes y en deps-despues, y una tabla de las claves de propiedades que has cambiado de nombre (antes | despues | fichero:linea), porque el configmap tiene que llevar la clave nueva: si no, el valor queda vacio sin ningun error.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "71",
   "titulo": "Guia de prueba en pre para alguien nuevo (solo lee)",
   "donde": "migrado",
   "texto": "PROMPT 71 (guia de prueba en pre del batch para alguien que no lo conoce; abre Copilot en la carpeta del migrado; solo lee)\n\nSolo lee el codigo: sin cambios y sin commits. No hagas commits en el repo del original y no deshagas el que hay. Solo escribes un fichero nuevo, <migrado>\\migracion-<batch>\\guia-prueba-pre.html (esa carpeta no entra en git). Es una guia de prueba en pre de este batch para alguien que no lo conoce: frases cortas, pasos numerados y nada de jerga. Usa el codigo del migrado, el del original (legacy en <migrado>\\migracion-<batch>\\datos\\estado.json), el inventario del original, el repo de configmap de este batch y la pagina 1 del informe. Cita fichero:linea de cada dato, sin datos de personas.\n1. Que lee: que base (documental o relacional), que coleccion o tabla y con que filtro. Que tiene que haber en pre para que salga algo.\n2. Que cambia al acabar: si marca registros como ya tratados o actualiza algo en alguna base, que campo y con que valor, en el original y en el migrado. Si cambia algo, como dejarlo como estaba para que el segundo encuentre lo mismo. Si no cambia nada, dilo en una frase.\n3. Los ficheros: carpeta (la clave y su valor en pre, del inventario del original y del repo de configmap de este batch, no de src/main/resources, que son los de local), nombre exacto con la fecha, si sobrescribe o anade lineas al final, y donde queda cada salida: la del original, en su servidor; la del migrado, en local o en el SFTP, segun el configmap de pre.\n4. El correo: de donde saca los destinatarios, desde que direccion, el asunto y el adjunto. Si en pre le llega a gente real, como evitarlo y quien lo autoriza.\n5. Como se lanza cada uno en pre. El original: script, planificador y parametros. El migrado no se lanza con el script del original: va como el batch de referencia (su repo de configmap y la CI: job, cronjob o planificador). Si el original esta planificado en pre, hay que pararlo durante la prueba. Lo que no salga del codigo: quien lo sabe.\n6. El HTML: una sola pagina, sin JavaScript ni enlaces externos. Arriba, en 3 lineas, que hace el batch. Despues, una tabla \"que lee, que escribe, que envia\", con donde. Despues, los pasos en 4 bloques: antes de empezar; el original (lanzarlo y apartar su salida a una carpeta \"original\": ficheros, correo y log); el migrado (lanzarlo con el mismo dia y los mismos parametros, y su salida a \"migrado\"); comparar y dejarlo todo como estaba (lo que se cambio para la prueba, y el planificador del original otra vez activo). Cada paso lleva una casilla, donde y que hacer, y el fichero:linea en letra pequena. Apartar no es deshacer: dilo donde toque. Al final, \"lo que hay que preguntar\", con quien lo sabe. Sin contrasenas ni datos de personas: de los destinatarios, solo cuantos son.\nComprobacion final: la ruta del fichero, cuantos pasos tiene, lo que no has podido saber del codigo y quien lo sabe, y git status -sb sin cambios.\nAl final, en una o dos lineas: que te ha faltado de la herramienta (un dato, un mensaje o un comando) para hacerlo mas rapido o sin equivocarte."
  },
  {
   "n": "72",
   "titulo": "Texto de la PR, despues del push (solo lee)",
   "donde": "migrado",
   "texto": "PROMPT 72 (texto de la PR, despues del push; abre Copilot en la carpeta que has subido; solo lee)\n\nSolo lee: sin cambios, sin commits y sin push. Escribe en espanol el texto de la PR de la rama de ahora contra su rama base (development o main), para el revisor, en menos de 30 lineas. Si es el repo del migrado: que hace la migracion (version de Java y de Spring Boot, mismo comportamiento que el original); como se ha probado (casos iguales por job, de migracion-*\\datos\\prueba-local.json en esta carpeta); lo que hay que confirmar en pre (los avisos del cierre de migracion-*\\datos\\estado.json); el codigo de salida frente al del original; y lo que queda para despues (cobertura y Sonar). Si es el repo de configmap: los Secret con sus claves por entorno que tiene que crear la plataforma (solo los nombres), lo que queda <PENDIENTE> y lo que dice su PENDIENTE.md. Sin contrasenas, hosts, usuarios ni valores de secretos."
  }
 ],
 "pasos": {
  "1": [
   {
    "id": "p59",
    "hecho": true,
    "nota": "Hecho el 30-11: commit en rescate.",
    "tipo": "espera",
    "texto": "59 Filas desplazadas en un informe (archivado)"
   },
   {
    "id": "p61",
    "hecho": true,
    "nota": "Hecho el 30-11: commit en rescate.",
    "tipo": "espera",
    "texto": "61 Lo que el servidor hace y la prueba no (archivado)"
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
    "hecho": true,
    "nota": "Hecho el 01-12: un commit en su repo de configmap, sin push.",
    "tipo": "espera",
    "texto": "58 Repo de configmap que no es git (archivado)"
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
    "texto": "Rechazado: el remoto aun no tiene main y la regla de .github es de la organizacion. Ahora: el usuario lanza el workflow de inicio (paso 2 de COMANDOS); con main, rehacer la rama sin tocar .github.",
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
    "texto": "Hecho el 01-12: push del migrado (R13) y su PR ya existia.",
    "hecho": true
   },
   {
    "id": "rutas-66",
    "tipo": "espera",
    "texto": "Hecho el 01-12: un commit con las rutas; 0 PENDIENTE. Pero la base documental usa el Secret del SFTP y cert perdio la ruta del informe.",
    "hecho": true
   },
   {
    "id": "seguimiento-c1",
    "tipo": "espera",
    "texto": "Hecho el 01-12: la base con su propio Secret, cert con la ruta del informe de pre y PENDIENTE.md para la plataforma. Siguiente: push (C3).",
    "hecho": true
   },
   {
    "id": "sonar",
    "tipo": "espera",
    "texto": "Hecho el 01-12: 88 arregladas, quedan 16 Major (8 Vulnerability y 2 Bug que el modelo no toca: cambiarian el batch).",
    "hecho": true
   },
   {
    "id": "sonar-s3749",
    "tipo": "espera",
    "texto": "Hecho el 01-12: 2 commits en rescate (reader y enum de columnas); el listener ya asignaba en el constructor; 185 tests en verde.",
    "hecho": true
   },
   {
    "id": "prueba-5",
    "tipo": "comando",
    "comando": "prueba",
    "hecho": true,
    "nota": "Hecha el 01-12 (65 min): 42 iguales, 0 distintos, 13 sin probar."
   },
   {
    "id": "cierre-5",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 01-12: rescate juntado; respeto el configmap; 4 avisos (URI de la base con el prefijo de Boot 4 y el correo sin valor)."
   },
   {
    "id": "como-se-elige",
    "tipo": "espera",
    "texto": "Hecho el 01-12: cada job se elige por perfil de Spring; la plataforma no lo dice en ningun sitio. Va a PENDIENTE.md (C4) y a las dos PR.",
    "hecho": true
   },
   {
    "id": "lanzamiento-c4",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (C4): la URI de la base con el nombre de Boot 4, el correo y PENDIENTE.md con el lanzamiento.",
    "hecho": true
   },
   {
    "id": "sftp-c5",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (C5, 12,6 min): lanzamiento por job en PENDIENTE.md; el fichero de claves del servidor SFTP queda pendiente (la referencia no lo define). Falta ver su log.",
    "hecho": true
   },
   {
    "id": "java-r5",
    "tipo": "espera",
    "texto": "Hecho el 01-12: Java 21 como la referencia; nada de .github; el configmap sin PENDIENTE. R4: FALTA @Repository y DataSource en el migrado.",
    "hecho": true
   },
   {
    "id": "falta-r6",
    "tipo": "espera",
    "texto": "Hecho el 01-12: R6 (la logica esta), R7 a R11 (prueba ve el trabajo, properties.env, base de Batch) y el push del configmap.",
    "hecho": true
   },
   {
    "id": "ids-r12",
    "tipo": "espera",
    "texto": "Hecho el 01-12: los ID de CI del migrado como la referencia (R12) y su push (R13), aceptado.",
    "hecho": true
   },
   {
    "id": "textos-pr",
    "tipo": "espera",
    "texto": "Hecho el 02-12: el texto de cada PR (R14 y C9); lo que faltaba, en el chat.",
    "hecho": true
   },
   {
    "id": "checks",
    "tipo": "espera",
    "texto": "Hecho el 02-12: texto de las dos PR puesto (R15 y C10); en el migrado falla solo Quality (Maven y Sonar).",
    "hecho": true
   },
   {
    "id": "sonar-2",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R19, 44 min): 19 de 23 arregladas; compila y tests en verde.",
    "hecho": true
   },
   {
    "id": "sonar-3",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R20 y R24): 2 S881 en un commit; los 2 Bug que quedaban ya no estan en rescate.",
    "hecho": true
   },
   {
    "id": "prueba-6",
    "tipo": "comando",
    "comando": "prueba",
    "hecho": true,
    "nota": "Hecha el 02-12 (R21, 43 min): 42 iguales, 0 distintos, 13 sin probar."
   },
   {
    "id": "cierre-6",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 02-12 (R22): 4 commits juntados, cobertura 84,3 %, 6 avisos sin IA (base y correo) para antes de pre."
   },
   {
    "id": "push-3",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R23): push del migrado aceptado, b9100ec..5c42c6b.",
    "hecho": true
   },
   {
    "id": "quality",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R16): todos los checks en verde, Quality incluido.",
    "hecho": true
   },
   {
    "id": "antes-de-pre",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R25 a R28): sin nada que arreglar; el perfil de cada job lo pasa la plataforma.",
    "hecho": true
   },
   {
    "id": "fila-pre",
    "tipo": "espera",
    "texto": "Hecho el 02-12: la fila de la peticion, dada en el chat.",
    "hecho": true
   },
   {
    "id": "correo-pre",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R30 y R31): el correo, igual que el viejo; nada que cambiar.",
    "hecho": true
   },
   {
    "id": "cruce-r33",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R33): nada sin valor por defecto queda sin origen; 17 claves con su valor por defecto.",
    "hecho": true
   },
   {
    "id": "sftp-r35",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R34, R35 y C11): el host del SFTP se queda en el Secret; el fichero de hosts del servidor bloquea el arranque en pre.",
    "hecho": true
   },
   {
    "id": "sftp-logs-r36",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R36): la referencia acepta claves desconocidas en el SFTP; al migrado le falta la conexion segura a los logs.",
    "hecho": true
   },
   {
    "id": "arranque-pre",
    "tipo": "espera",
    "texto": "Hecho el 03-12 (R37, tercera vez): tres commits en rescate (SFTP, logs y codigo de salida); R43 dio a Copilot sus instrucciones.",
    "hecho": true
   },
   {
    "id": "arranque-jar",
    "tipo": "espera",
    "texto": "Hecho el 03-12 (R44 y R45): tres commits mas en rescate (test de arranque por perfil, carga de datos de referencia despues del arranque, listeners); el generador del codigo de salida ya no devuelve siempre 0.",
    "hecho": true
   },
   {
    "id": "prueba-y-configmap",
    "tipo": "espera",
    "texto": "Hecho el 03-12: prueba completa sin distintos (42 iguales, 13 sin probar), la variable del SFTP en el configmap (d62f753) y lo que dejo R44.",
    "hecho": true
   },
   {
    "id": "cierre-7",
    "tipo": "espera",
    "texto": "Hecho el 03-12 (R39): juntado en el migrado (70a4ef6); el configmap con la variable del SFTP ya en la PR 1.",
    "hecho": true
   },
   {
    "id": "p56-3",
    "tipo": "espera",
    "texto": "Hecho el 03-12 (R47, R48 y R49): el 56 dice que no hay push; el puerto a 0 en el arnes; el test de arranque no ve un main web.",
    "hecho": true
   },
   {
    "id": "arreglos-r50",
    "tipo": "espera",
    "texto": "Hecho el 03-12 (R50 y R51): tres commits: los tests arrancan como el main, el bean de ficheros con el SFTP encendido y el borrado de informes leido de una variable.",
    "hecho": true
   },
   {
    "id": "mutantes-2",
    "tipo": "espera",
    "texto": "Hecho el 03-12 (R52 y C15): la tabla de R50 y la variable del borrado en el configmap (cdb51c2).",
    "hecho": true
   },
   {
    "id": "prueba-verify",
    "tipo": "espera",
    "texto": "Hecho el 03-12 (R38, R53 y R55): prueba completa sin distintos; mvn verify en rojo (14 tests de perfil); el fallo de log es del montaje del test.",
    "hecho": true
   },
   {
    "id": "verify-verde",
    "tipo": "espera",
    "texto": "Hecho el 04-12 (R56 y R57): 2989b09 rompio 14 tests de perfil; R57 los arreglo en src/test (bf4a953 y f0797cf) y mvn verify sale en verde.",
    "hecho": true
   },
   {
    "id": "asunto-r59",
    "tipo": "espera",
    "texto": "Hechos el 04-12: verify en verde, la prueba completa sin distintos, el cierre, el push del configmap y su texto, el 56 y su revision con datos (nada frena). Ahora: el push del migrado y el texto de las dos PR. Despues: los checks y la peticion de pre.",
    "aLaVez": true
   },
   {
    "id": "p56-2",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (R3): codigo bien (parent, Java, sin Jackson 2); lo pendiente es de plataforma y del configmap.",
    "hecho": true
   },
   {
    "id": "push-2",
    "tipo": "espera",
    "texto": "R4 hecho el 01-12: ahead 19, sin behind; el log de la prueba es del 30-11 (viejo), el json de hoy. Push hecho el 01-12 (R13).",
    "hecho": true
   }
  ],
  "2": [
   {
    "id": "p60",
    "hecho": true,
    "nota": "Hecho el 30-11: commit en tu rama.",
    "tipo": "espera",
    "texto": "60 Perfil de Spring al arrancar (archivado)"
   },
   {
    "id": "p61",
    "hecho": true,
    "nota": "Hecho el 30-11: commit en rescate.",
    "tipo": "espera",
    "texto": "61 Lo que el servidor hace y la prueba no (archivado)"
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
    "texto": "Hecho el 01-12 (4:13 a 15:39): -Sonar, 404 resueltas y faltan 95; mvn test en verde.",
    "hecho": true
   },
   {
    "id": "bugs-b2",
    "tipo": "espera",
    "texto": "Hecho el 01-12: la Vulnerability del constructor (commit en rescate); mvn test lo corren la prueba y -Cobertura.",
    "hecho": true
   },
   {
    "id": "parent-b2",
    "tipo": "espera",
    "texto": "Hecho el 01-12: el parent del migrado ya es el de la referencia; el 70 no hace falta.",
    "hecho": true
   },
   {
    "id": "p66",
    "tipo": "prompt",
    "prompt": "66",
    "hecho": true,
    "nota": "Hecho el 01-12: 0 PENDIENTE en pre, cert y pro (commit en el configmap); la base de negocio pide un Secret nuevo."
   },
   {
    "id": "pasocarpetas",
    "tipo": "espera",
    "texto": "Hecho el 01-12: la carpeta del script de Maven del equipo en PasoCarpetas (una vez para todos).",
    "hecho": true
   },
   {
    "id": "recursos-b2",
    "tipo": "espera",
    "texto": "Hecho el 01-12: los dos Bug de recursos, abre y cierra la misma clase; 220 tests en verde (commit en rescate).",
    "hecho": true
   },
   {
    "id": "prueba-4",
    "tipo": "comando",
    "comando": "prueba",
    "hecho": true,
    "nota": "Hecha el 01-12 (25 de 25 iguales); la cobertura la midio el cierre: 87,1 %."
   },
   {
    "id": "push",
    "tipo": "espera",
    "texto": "Hecho el 02-12: el push del configmap y su PR (C3).",
    "hecho": true
   },
   {
    "id": "docker-b2",
    "tipo": "espera",
    "texto": "Hecho el 02-12: la imagen, el technologyVersion y el properties.env como la referencia (commit en tu rama); R10 y R15 lo comprueban.",
    "hecho": true
   },
   {
    "id": "trabajo-b2",
    "tipo": "espera",
    "texto": "Hecho el 01-12: todo igual o mas en el migrado salvo EntityManagerFactory (lo mira R18).",
    "hecho": true
   },
   {
    "id": "paridad-b2",
    "tipo": "espera",
    "texto": "Hecho el 02-12: ningun paso solo registra un log; hay 5 diferencias con el original (las arregla R25).",
    "hecho": true
   },
   {
    "id": "ve-trabajo-b2",
    "tipo": "espera",
    "texto": "Hecho el 01-12: la prueba ve el trabajo (24 casos del original con correo).",
    "hecho": true
   },
   {
    "id": "em-b2",
    "tipo": "espera",
    "texto": "Hecho el 02-12: falta la unidad JPA de cada base de negocio; la prueba local no lo ve (H2).",
    "hecho": true
   },
   {
    "id": "jpa-b2",
    "tipo": "espera",
    "texto": "Hecho el 02-12: una unidad JPA por base de negocio y la de Spring Batch aparte; test en rojo y despues en verde; 223 tests (commit en rescate).",
    "hecho": true
   },
   {
    "id": "dialecto-b2",
    "tipo": "espera",
    "texto": "Hecho el 02-12: los lectores JDBC van a la base de festivos, como en el original, y el dialecto es el de z/OS; 224 tests (commit en rescate).",
    "hecho": true
   },
   {
    "id": "claves-cm-b2",
    "tipo": "espera",
    "texto": "Hecho el 02-12: las claves de las dos bases en pre, cert y pro (commit en el configmap); falta el nombre de un Secret.",
    "hecho": true
   },
   {
    "id": "arnes-b2",
    "tipo": "espera",
    "texto": "Hecho el 02-12: el arnes del migrado con las dos bases de negocio en la misma H2 que el original; un caso con datos.sql igual byte a byte.",
    "hecho": true
   },
   {
    "id": "cierre-4",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 02-12: 25 de 25 iguales, cobertura 87,1 %, 22 commits juntados."
   },
   {
    "id": "secret-b2",
    "tipo": "espera",
    "texto": "Hecho el 02-12: el Secret de la base de festivos en pre, cert y pro; PENDIENTE: pre 0, cert 1 (la URL), pro 0.",
    "hecho": true
   },
   {
    "id": "paridad-arreglo-b2",
    "tipo": "espera",
    "texto": "Hecho el 02-12: las diferencias de R14, como en el original, con sus tests; queda un job, el de produccion (commit en rescate).",
    "hecho": true
   },
   {
    "id": "cierre-5",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 02-12: 25 de 25 iguales con el job de produccion, cobertura 87,3 %."
   },
   {
    "id": "ci-cm-b2",
    "tipo": "espera",
    "texto": "Hecho el 02-12: los ID de CI y la Java de la CI del configmap, iguales que los de los otros configmap.",
    "hecho": true
   },
   {
    "id": "p56-2",
    "tipo": "prompt",
    "prompt": "56",
    "hecho": true,
    "nota": "Hecho el 02-12: las bases de negocio no tienen puente desde las claves del configmap y faltan valores del original (R27)."
   },
   {
    "id": "config-b2",
    "tipo": "espera",
    "texto": "Hecho el 02-12: el puente de las bases de negocio y los valores del original, con test (commit en rescate).",
    "hecho": true
   },
   {
    "id": "sftp-logs-b2",
    "tipo": "espera",
    "texto": "Hecho el 02-12: el SFTP sin fichero de hosts y el bloque de logs como la referencia (dos commits en rescate); en cert faltan cuatro variables de logs.",
    "hecho": true
   },
   {
    "id": "prueba-5",
    "tipo": "comando",
    "comando": "prueba",
    "hecho": true,
    "nota": "Hecha el 02-12: 25 de 25 iguales con R27 y R28."
   },
   {
    "id": "salida-b2",
    "tipo": "espera",
    "texto": "Hecho el 03-12: el codigo de salida como la referencia, 0 solo con COMPLETED (commit en rescate; cambia src/main).",
    "hecho": true
   },
   {
    "id": "arranque-b2",
    "tipo": "espera",
    "texto": "Hecho el 03-12: el contexto arranca como el main, sin el arnes (solo un test; commit en rescate).",
    "hecho": true
   },
   {
    "id": "prueba-6",
    "tipo": "comando",
    "comando": "prueba",
    "hecho": true,
    "nota": "Hecha el 03-12: 25 de 25 iguales con R29 y R30."
   },
   {
    "id": "cierre-6",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 03-12: 5 commits juntados, cobertura 88,8 %."
   },
   {
    "id": "logs-cm-b2",
    "tipo": "espera",
    "texto": "Hecho el 03-12: las variables de logs de la plataforma en cert (commit en el configmap).",
    "hecho": true
   },
   {
    "id": "push-cm-c4",
    "tipo": "espera",
    "texto": "Hecho el 03-12: el push del configmap con las variables de logs de cert (C4).",
    "hecho": true
   },
   {
    "id": "pr-cm-b2",
    "tipo": "espera",
    "texto": "Hecho el 03-12: el texto de la PR del configmap con la tabla de los 10 Secret (C9); el usuario lo pega en la PR 1.",
    "hecho": true
   },
   {
    "id": "perfil-b2",
    "tipo": "espera",
    "texto": "Hecho el 03-12: el CD pone el perfil de cada entorno, como la referencia.",
    "hecho": true
   },
   {
    "id": "mutantes-b2",
    "tipo": "espera",
    "texto": "Hecho el 03-12: el test de arranque ve el @Primary del listener de step, pero no el main en modo web.",
    "hecho": true
   },
   {
    "id": "test-main-b2",
    "tipo": "espera",
    "texto": "Hecho el 03-12: el test de arranque usa la construccion del main; 240 tests (commit en rescate).",
    "hecho": true
   },
   {
    "id": "prueba-7",
    "tipo": "comando",
    "comando": "prueba",
    "hecho": true,
    "nota": "Hecha el 03-12: 25 de 25 iguales con R35 (65 min)."
   },
   {
    "id": "cierre-7",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 03-12: junta el commit de R35; cobertura 88,9 %."
   },
   {
    "id": "pr-cm-texto-b2",
    "tipo": "espera",
    "texto": "Hecho el 03-12: el texto de C9 en la PR 1 del configmap (C10 y gh pr edit).",
    "hecho": true
   },
   {
    "id": "puerto-tests-b2",
    "tipo": "espera",
    "texto": "Hecho el 03-12: el puerto de salud a 0 y los interruptores de pre en el test de arranque; falla con el SFTP encendido (R37).",
    "hecho": true
   },
   {
    "id": "sftp-test-b2",
    "tipo": "espera",
    "texto": "Hecho el 03-12: el test de arranque contra un servidor SFTP local, 240 tests (R39, commit en rescate); los mutantes bien (R33).",
    "hecho": true
   },
   {
    "id": "hibernate-b2",
    "tipo": "espera",
    "texto": "Hecho el 03-12: la clave de Hibernate no cambia nada; nadie pagina con Hibernate y Hibernate 6 no la tiene (R40; va a la PR con R34).",
    "hecho": true
   },
   {
    "id": "topics-cert-b2",
    "tipo": "espera",
    "texto": "Hecho el 03-12: los 4 topics de cert como la referencia (C11 y R41) y su push (C4).",
    "hecho": true
   },
   {
    "id": "p56-3",
    "tipo": "prompt",
    "prompt": "56",
    "hecho": true,
    "nota": "Hecho el 03-12: NO por los topics de cert (C11) y la clave de Hibernate (R40); lo demas va a la PR (R7)."
   },
   {
    "id": "cierre-8",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 03-12: junta los 2 commits de src/test (R37 y R39); cobertura 89,1 %."
   },
   {
    "id": "push-mig-b2",
    "tipo": "espera",
    "texto": "Hecho el 03-12: el push del migrado, 34 commits, ninguno toca .github (R8).",
    "hecho": true
   },
   {
    "id": "ci-id-b2",
    "tipo": "espera",
    "texto": "Hecho el 02-12: los ID de CI de la referencia en el CD del migrado (commit en tu rama).",
    "hecho": true
   },
   {
    "id": "push-cm-2",
    "tipo": "espera",
    "texto": "Hecho el 03-12: el configmap no dice ahead tras el cierre; nada que subir.",
    "hecho": true
   },
   {
    "id": "pr-mig-b2",
    "tipo": "espera",
    "texto": "Hecho el 04-12: el texto de R34 en la PR del migrado (C10 y gh pr edit).",
    "hecho": true
   },
   {
    "id": "verify-b2",
    "tipo": "espera",
    "texto": "Hecho el 03-12: mvn verify en verde sobre el commit subido, 240 tests, sin fallos de logs (R42).",
    "hecho": true
   },
   {
    "id": "p56-4",
    "tipo": "espera",
    "texto": "Hecho el 04-12: NO solo por la clave de Hibernate, ya decidida con datos (R40) y explicada en la PR; lo demas, a la PR (R7).",
    "hecho": true
   },
   {
    "id": "xlsx-b2",
    "tipo": "espera",
    "texto": "Hecho el 04-12: los ficheros de R9 son de este batch, 120 incidencias y todas con fichero (R44).",
    "hecho": true
   },
   {
    "id": "checks-b2",
    "tipo": "espera",
    "texto": "La puerta de Sonar tiene una sola condicion: Reliability Rating peor que A en el codigo entero (C por los 2 bugs, que R9 ya arreglo). Seguridad y duplicados (4,0 %) no son condicion. Se comprueba con la CI del push siguiente (R38)."
   },
   {
    "id": "sonar-b2-2",
    "tipo": "espera",
    "texto": "Hecho el 04-12: R9, 94 resueltas y tests en verde; quedan 1 Vulnerability y 25 Major (5 atascadas de Javadoc, 1 @Bean de 25 parametros y 19 de API deprecada sin automatizar).",
    "hecho": true
   },
   {
    "id": "vuln-b2",
    "tipo": "espera",
    "texto": "Hecho el 04-12: S3749, el campo del listener se asigna en el constructor; 240 tests en verde antes y despues (R45).",
    "hecho": true
   },
   {
    "id": "p56-5",
    "tipo": "espera",
    "texto": "Hecho el 04-12: NO solo por el SQL por consola de la unidad de correo (R7). Lo demas va a la PR.",
    "hecho": true
   },
   {
    "id": "sql-b2",
    "tipo": "espera",
    "texto": "Hecho el 04-12: el original pasa el SQL por consola a las dos unidades; la de correo ya lo hace, con test (241 en verde) (R46).",
    "hecho": true
   },
   {
    "id": "p56-6",
    "tipo": "espera",
    "texto": "Hecho el 05-12: R4 25 de 25 iguales; R6 junta el arreglo de R46; R42 verde con 241 tests y el test de arranque corrido; R7 en LISTO PARA PUSH.",
    "hecho": true
   },
   {
    "id": "push-mig-3",
    "tipo": "espera",
    "texto": "Hecho el 05-12: el push del migrado, 10 commits, ninguno toca .github (R8).",
    "hecho": true
   },
   {
    "id": "pr-b2",
    "tipo": "espera",
    "texto": "Ahora: R34 y C10 (texto de la PR y gh pr edit); cuando acabe la CI, R38 con Quality en verde; despues gh pr ready y la prueba contra pre."
   },
   {
    "id": "jar-b2",
    "tipo": "espera",
    "texto": "Descartado el 05-12 (el organizador con el usuario): R47 y R48 no se lanzan. La meta es la CI en verde y la prueba del usuario contra pre.",
    "hecho": true
   },
   {
    "id": "pre-b2",
    "tipo": "espera",
    "texto": "Despues de R38: la prueba contra pre en el PC del usuario, como B5 (opcion b): el jar del commit de R8, perfil de pre como variable de entorno, sin argumentos del programa, las variables y claves de pre del configmap puestas a mano. Escribe en pre: correo a buzones de prueba. La linea esta en el AHORA."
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
    "hecho": true,
    "nota": "Hecho el 30-11: commit en rescate.",
    "tipo": "espera",
    "texto": "61 Lo que el servidor hace y la prueba no (archivado)"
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
    "hecho": true,
    "nota": "Hecho el 01-12: dias de copia en PRE y PRO. Toco tambien el SFTP, que no se pedia.",
    "tipo": "espera",
    "texto": "64 Claves con valor por defecto que faltan en un entorno (archivado)"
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
    "hecho": true,
    "nota": "Hecho el 01-12: parado en el punto 2, sin commit. El parent de la referencia sube Spring Boot 3 a 4, Batch 5 a 6 y Framework 6 a 7.",
    "tipo": "espera",
    "texto": "67 Las CVE de la CI, sin cambiar de version mayor (archivado)"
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
    "hecho": true,
    "nota": "Hecho el 01-12: sobre todo mecanico (el pom y 27 ficheros de imports); queda un writer propio con 4 lineas.",
    "tipo": "espera",
    "texto": "69 Medir el salto a la version mayor de la referencia (archivado)"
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
    "hecho": true,
    "nota": "Hecho el 01-12: Spring Boot 4.0.8, Batch 6.0.5 y Framework 7.0.9, como la referencia; vulnerabilidad arreglada; 34 tests en verde. Renombra una clave del datasource."
   },
   {
    "id": "r1",
    "tipo": "espera",
    "texto": "Hecho el 01-12: el codigo lee igual /// que / (Path y SFTP); el lote 10 no cambia claves ni prefijos.",
    "hecho": true
   },
   {
    "id": "r2",
    "tipo": "espera",
    "texto": "Hecho el 01-12: las rutas del configmap son las del inventario del original, tambien la de entrada. El inventario no tiene rutas del SFTP aparte.",
    "hecho": true
   },
   {
    "id": "arnes-batch6",
    "tipo": "espera",
    "texto": "Hecho el 01-12: el test guardado del migrado, solo imports de Batch 6; compila.",
    "hecho": true
   },
   {
    "id": "prueba-4",
    "tipo": "comando",
    "comando": "prueba",
    "nota": "Hecho el 01-12: 38 casos, 31 iguales, 0 distintos, 7 sin probar (fallos externos que no se simulan en local).",
    "hecho": true
   },
   {
    "id": "cobertura",
    "tipo": "espera",
    "texto": "Hecho el 01-12: 61 a 86,1 %. Su e2e con 2 errores es una falsa alarma (el test usa la utilidad de Batch 6).",
    "hecho": true
   },
   {
    "id": "ref-locales",
    "tipo": "espera",
    "texto": "Hecho el 01-12: la referencia no tiene carpetas locales (solo usa el SFTP); los dos Dockerfile ponen WORKDIR /opt/app y un USER que no es root.",
    "hecho": true
   },
   {
    "id": "disco-local",
    "tipo": "espera",
    "texto": "Hecho el 01-12: con SFTP el job no escribe en el disco del contenedor (errores, copia y retencion van por SFTP): el valor por defecto \".\" se queda.",
    "hecho": true
   },
   {
    "id": "cierre-4",
    "tipo": "comando",
    "comando": "cierre",
    "nota": "Hecho el 01-12 (14 min): 110 avisos del configmap sin IA, casi todos claves del inventario que el migrado no lee; 4 secretos por pedir y 15 hallazgos en PENDIENTE.md. Los mira C1.",
    "hecho": true
   },
   {
    "id": "p56-3",
    "tipo": "prompt",
    "prompt": "56",
    "nota": "Hecho el 01-12 (26,6 min): no sale limpio. Pide la version de Java del despliegue, valores de la referencia en el CI, la clave del driver en pre y pro, separar credenciales (por ver), el Secret del SFTP y las claves del inventario sin destino.",
    "hecho": true
   },
   {
    "id": "arreglos-lista",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (26 min): reales: Java 17 en el despliegue, marcadores en el CI, el nombre de la variable del driver; por ver: la base de negocio del original y la clave del STS; el resto, falsa alarma o para el texto de la PR.",
    "hecho": true
   },
   {
    "id": "base-negocio",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (21 min): el migrado NO hace el trabajo del batch. Sus pasos de proceso y de correo solo escriben un log; faltan la base de negocio, el repositorio, el servicio, el lector, el procesador y el escritor, y la lectura del correo. La prueba no lo vio: simula la base vacia.",
    "hecho": true
   },
   {
    "id": "ver-proceso",
    "tipo": "espera",
    "texto": "Hecho el 01-12: visto en pantalla; los dos tasklets ponen un log en el proceso y en el correo. Lo hizo el paso de paridad de rescate (dos lotes) al crear los jobs que faltaban.",
    "hecho": true
   },
   {
    "id": "plan-portar",
    "tipo": "espera",
    "texto": "Hecho el 01-12: el plan por piezas (base y repositorio; servicio y chunk; correo). Ni el original ni rescate tienen tablas ni filas de la base de negocio en sus pruebas.",
    "hecho": true
   },
   {
    "id": "lib-negocio",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (R9): en la .m2 hay versiones de la libreria para Spring Boot 2.7, 3.5 y una 2.0.0 para Spring Boot 4.1 con clases de Java 17.",
    "hecho": true
   },
   {
    "id": "lib-2",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (R10): ningun proyecto usa aun la 2.0.0; otro batch migrado usa la 1.3.10. Se usa la 2.0.0, la de Spring Boot 4. Rescate tiene una sola clase de arranque.",
    "hecho": true
   },
   {
    "id": "arnes-negocio",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (R11): el arnes del original apunta sus tres bases a un H2 y 14 casos siembran filas; todos los casos del original acaban bien.",
    "hecho": true
   },
   {
    "id": "por-que-iguales",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (R12): la prueba solo compara el estado, las entradas y las tablas sembradas. No ve lo que el batch escribe ni el correo: por eso dio iguales.",
    "hecho": true
   },
   {
    "id": "log-original",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (R13): el log del original en el caso mas rico solo deja ver errores de su segundo pool contra el H2 (no encuentra el esquema); el migrado pasa sus cuatro pasos en milisegundos, solo con logs.",
    "hecho": true
   },
   {
    "id": "pieza-1",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (R14, 20 min): la base de negocio con la libreria 2.0.0, el puerto y el adaptador con las tres consultas tal cual, y su test sobre H2 con seis casos. Spring Boot sigue en 4.0.8; mvn test: 80 tests, 0 fallos; un commit en rescate. La libreria va apagada en los tests: su arranque de Oracle no casa con H2.",
    "hecho": true
   },
   {
    "id": "quien-usa-lib",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (R17): 16 pom de la organizacion nombran la libreria: 3 batch con la 1.1.8 y 13 micros que toman la version del padre de la empresa. Ninguno con la 2.x.",
    "hecho": true
   },
   {
    "id": "base-batch",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R19, 32 min): dos commits en rescate. Uno quita la version explicita de la libreria (la da el padre: 2.0.0; Spring Boot 4.0.8). El otro separa la base de Spring Batch: el test, escrito antes, fallaba (el JobRepository escribia en la base de negocio) y ahora pasa. mvn test: 81 tests, 0 fallos.",
    "hecho": true
   },
   {
    "id": "padre-lib",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R18): el padre 2.2.0 fija la libreria en la 2.0.0 (Spring Boot 4.0.8). Regla del organizador: quitar la version explicita (punto 0 de R19).",
    "hecho": true
   },
   {
    "id": "arnes-original",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R15, 54 min): arnes del original arreglado (el esquema en minusculas del segundo pool; un proxy que da SELECT 1 al SQL de arranque de Oracle de la libreria; el correo a envios/). Caso 20 del job mensual: COMPLETED, un correo con tres adjuntos y cuatro ficheros de salida. El arnes del migrado no se adapto: su copia era de antes de la pieza 1.",
    "hecho": true
   },
   {
    "id": "caso20-rojo",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R16, 5,6 min, sin IA): el original y el original-2 acaban COMPLETED con un correo (tres adjuntos) y 7 ficheros; el migrado acaba EXCEPCION (UnsatisfiedDependencyException) sin envios. Distinto, pero no por la razon buena.",
    "hecho": true
   },
   {
    "id": "arnes-migrado",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R20, 7 min): el migrado no arrancaba porque su arnes excluia la configuracion global de la libreria, y la libreria la necesita. Quitada esa exclusion (el gestor de configuracion y la cola siguen apagados), el caso 20 acaba COMPLETED en la copia del migrado, sin envios y solo con las entradas.",
    "hecho": true
   },
   {
    "id": "caso20-rojo-bueno",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R16, 5,7 min, sin IA): el migrado acaba COMPLETED, pero le faltan el correo y 4 ficheros de salida. Es el rojo bueno.",
    "hecho": true
   },
   {
    "id": "pieza-2",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R21, 61 min): el proceso de los dos jobs (lector, procesador, escritor, chunk de 10). El test del caso 20 fallaba antes y ahora sus 4 ficheros salen iguales que los del original, byte a byte. mvn test: 91 tests, 0 fallos; el test de aislamiento de bases sigue en verde. Un commit.",
    "hecho": true
   },
   {
    "id": "pieza-3",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R22, 42 min): el correo (puerto y adaptador, la base de los destinatarios aislada, los adjuntos desde local o SFTP) en los dos jobs. TDD: fallaba sin el correo; ahora mvn test da 98 tests, 0 fallos. Sustituto del correo y claves de la base de destinatarios en arnes\\migrado.",
    "hecho": true
   },
   {
    "id": "caso20-igual",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R16, 3,1 min, sin IA): IGUAL. El migrado acaba COMPLETED con el mismo correo (destinatarios, asunto y 3 adjuntos) y los mismos 7 ficheros que el original.",
    "hecho": true
   },
   {
    "id": "jobs-unicos",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R24): la prueba y el arranque lanzan los mismos dos jobs, por su nombre de bean. Pero hay otra definicion de cada uno con el mismo nombre de job y un job de ejemplo de la plantilla.",
    "hecho": true
   },
   {
    "id": "jobs-sobran",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R25): un solo job por ruta. Las clases de job no son beans: las llama el bean de cada job en la configuracion principal. Sobra la clase de job de ejemplo de la plantilla: la mira R26.",
    "hecho": true
   },
   {
    "id": "prueba-completa",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R23, 75 min, 7 llamadas a Copilot para 7 casos sin probar): 38 casos, 31 iguales, 0 distintos, 7 sin probar (fallos de fuera que no se preparan con entradas). Arneses sin tocar; 1 caso con envios y 77 ficheros en los dos lados.",
    "hecho": true
   },
   {
    "id": "paridad-pasos",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R26, 12 min, solo lee): flujo, proceso, correo, listeners y eleccion del job, iguales. Distinto: el error 2A del diario, mayusculas en los nombres, errores que el original se traga, la limpieza de logs, los saltos de linea y la salida sin argumentos. Sobra el job de ejemplo.",
    "hecho": true
   },
   {
    "id": "paridad-arreglo",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R27, 35 min): a, b, c, e y f como el original, con tests en rojo y luego en verde; d no aplica (el migrado no escribe logs en fichero); quitado el job de ejemplo. mvn test: 104 tests, 0 fallos. Sin claves nuevas.",
    "hecho": true
   },
   {
    "id": "codigo-salida",
    "tipo": "espera",
    "texto": "Hecho el 02-12 (R30, 24 min): 0 solo si el job acaba COMPLETED, como la referencia; 1 si falla, con un tipo que no existe, sin argumentos, si no se puede lanzar o al relanzar con los mismos parametros. mvn test: 108 tests, 0 fallos. A la PR: el original acababa con 0 por un fallo y sus scripts esperaban otro codigo.",
    "hecho": true
   },
   {
    "id": "arranque-real",
    "tipo": "espera",
    "texto": "Hecho el 03-12 (R32, 25 min, 699a6dd): el main ya era no web, los listeners no chocan y la base de Spring Batch es @Primary con las demas por @Qualifier, como pide la regla. Test nuevo que arranca el contexto como el main, sin perfil ni sustitutos; no fallaba, asi que no hubo arreglo. mvn test: 110 tests, 0 fallos.",
    "hecho": true
   },
   {
    "id": "mutantes-arranque",
    "tipo": "espera",
    "texto": "HECHO (R42, 03-12): sin mutante, 110 tests bien y 0 errores del puerto; el main en modo web falla (el contexto no arranca como servlet: una autoconfiguracion de log de la plataforma no deduce su bean); sin @Primary en la base de Batch falla (mas de un DataSource). Ninguno por el puerto. El test de arranque usa la construccion del main (Application.java:65 y :87; test :81, no web :84; management.server.port=0 en tres tests)."
   },
   {
    "id": "prueba-completa-2",
    "tipo": "espera",
    "texto": "HECHO (R23, 03-12 13:08; 43 min): codigo 0, ningun distinto. Diario: 17 casos, 13 iguales, 4 sin probar (08, 14, 16 y 17: fallos de disco, de correo o una interrupcion que no se preparan con entradas). Mensual: 21 casos, 18 iguales, 3 sin probar (03, 15 y 19). Iguales que el caso vacio: mensual 02, 04, 14 y 21. Arneses igual que el respaldo. R43 a R47 (solo leen): claves del configmap completas; las reglas de reemplazo no tocan el batch. R34 (el cierre) hecho 03-12 16:00: 11 commits, cobertura 90 %."
   },
   {
    "id": "portar-negocio",
    "tipo": "espera",
    "texto": "Antes de la prueba completa: respaldo de arnes\\ con la fecha; despues, si la IA rehizo el arnes del migrado y ya no deja envios, devolverlo del respaldo y repetir con -Caso. Despues de R16 en rojo, piezas 2 y 3 hasta que el caso 20 salga igual (con la libreria 2.0.0: dependency:tree sin cambio de Boot; la cola y el gestor de configuracion apagados solo en los tests; sus claves al configmap; la PR dice el cambio de version): portar a rescate, pieza a pieza (base y repositorio; servicio y chunk; correo), cada una con test, mvn test en verde y commit. Antes, las semillas de la prueba. Luego prueba completa, cierre, 56, configmap con esas bases y su Secret, y push."
   },
   {
    "id": "java21-ci",
    "tipo": "espera",
    "texto": "Hecho el 01-12: Dockerfile y CD en Java 21, copiados de la referencia, y el CI relleno (commit sin push, sin tocar src ni pom).",
    "hecho": true
   },
   {
    "id": "peticion-plataforma",
    "tipo": "espera",
    "texto": "Despues del push: antes de dar la fila de B3 en la peticion a plataforma, leer \"Antes de rellenar tu fila\" en comandos/peticion-plataforma-pre.md (8 comprobaciones de B5, con pasos para copiar; tambien en INICIO). Ojo: gh pr checks sale con 1 en una rama sin checks, y no es un fallo."
   },
   {
    "id": "configmap-bases",
    "tipo": "espera",
    "texto": "Hecho el 03-12: R31 (9cb8cbc, puente env.* con test) y C3 (7adb641 en el configmap: 27 claves y referencias a Secret por entorno; PENDIENTE: pre 0, cert 4, pro 0). La plataforma tiene que crear tres Secret: las dos bases de la libreria y la de los destinatarios. Push del configmap despues del cierre.",
    "hecho": true
   },
   {
    "id": "ci-ids",
    "tipo": "espera",
    "texto": "Al llegar al push (copiar R15 y R16 del COMANDOS de B2, con la numeracion de B3): antes del merge de las dos PR, buscar el marcador del ID de CI de la plantilla en el CD y la CI del migrado y del configmap, y cambiarlo por los CI reales que da el usuario (Read-Host; ningun ID en ficheros). Un commit en la rama de cada PR, sin 56."
   },
   {
    "id": "push-app-2",
    "tipo": "espera",
    "texto": "Hecho el 04-12 (R51): push del migrado (d69181d, 23 commits) y del configmap (7adb641), con guardas. Siguiente: R52 y R53, el texto de las dos PR.",
    "hecho": true
   },
   {
    "id": "p72-app",
    "tipo": "prompt",
    "prompt": "72",
    "nota": "Despues del push: en una ventana NUEVA en la carpeta del migrado; copia su resultado en la descripcion de su PR."
   },
   {
    "id": "push-cm-2",
    "tipo": "espera",
    "texto": "Hecho el 01-12: push del configmap con el driver y el STS.",
    "hecho": true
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
    "texto": "Hecho el 01-12: cert con las rutas y los dias de pre (commit sin push).",
    "hecho": true
   },
   {
    "id": "cm-claves",
    "tipo": "espera",
    "texto": "Hecho el 01-12: el configmap ponia la clave del driver; renombrada en los tres entornos. No hay otra base de datos.",
    "hecho": true
   },
   {
    "id": "cm-barras",
    "tipo": "espera",
    "texto": "Hecho el 01-12: una sola / en todas las rutas; el SFTP de cert, igual que pre.",
    "hecho": true
   },
   {
    "id": "push-cm-3",
    "tipo": "espera",
    "texto": "Hecho el 01-12: push del configmap; su PR se actualiza sola.",
    "hecho": true
   },
   {
    "id": "cm-locales",
    "tipo": "espera",
    "texto": "Hecho el 01-12: quitadas las tres rutas locales en pre, pro y cert (push hecho). Su valor por defecto en el migrado es la carpeta actual: lo mira C1.",
    "hecho": true
   },
   {
    "id": "cm-props",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (13,4 min): 4 secretos por pedir; las claves sin destino no las lee el original; para pre: el driver, el perfil, el Secret del SFTP y otra clave de la plataforma (por ver en R4).",
    "hecho": true
   },
   {
    "id": "cm-driver",
    "tipo": "espera",
    "texto": "Hecho el 01-12: la variable del driver con el nombre que lee el migrado en los tres entornos, y el STS en pre y pro con el valor de la referencia (commit sin push).",
    "hecho": true
   },
   {
    "id": "p72-cm",
    "tipo": "prompt",
    "prompt": "72",
    "nota": "Al final, cuando el configmap ya no cambie (el trabajo del batch pedira las claves de su base de negocio)."
   }
  ],
  "4": [
   {
    "id": "p55",
    "tipo": "espera",
    "texto": "Hecho el 30-11 (PROMPT 55, archivado): los dos arneses miran el correo igual.",
    "hecho": true
   },
   {
    "id": "p61",
    "tipo": "espera",
    "texto": "Hecho el 30-11 (PROMPT 61, archivado): commit en rescate (codigo de salida). Iba sin rellenar: no vio la referencia.",
    "hecho": true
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
    "texto": "Hecho el 01-12: 5 de 6 casos iguales. Queda Jackson 2 en un adaptador REST (codigo).",
    "hecho": true
   },
   {
    "id": "jackson",
    "tipo": "espera",
    "texto": "Hecho el 01-12: Jackson 3 en 4 adaptadores REST y sus tests; mvn test en verde.",
    "hecho": true
   },
   {
    "id": "commit-r1",
    "tipo": "espera",
    "texto": "Hecho el 01-12: rescate limpio con el commit de Jackson 3.",
    "hecho": true
   },
   {
    "id": "prueba-1",
    "tipo": "comando",
    "comando": "prueba",
    "hecho": true,
    "nota": "Hecha el 01-12 (61 min): 53 iguales, 12 distintos de un job, 23 sin probar."
   },
   {
    "id": "distintos-1",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (36 min): arneses arreglados (adjuntos por bytes, reintento HTTP). Quedan 2 diferencias de codigo.",
    "hecho": true
   },
   {
    "id": "rescate-2",
    "tipo": "espera",
    "texto": "R2: .\\paso.ps1 4 R2. Copilot en rescate: plantilla del correo, motivo del rechazo, Java de la imagen y claves de Boot 4. Un commit."
   },
   {
    "id": "ci-id",
    "tipo": "espera",
    "texto": "R10: .\\paso.ps1 4 R10, ya, a la vez que R2: marcadores del ID de CI, lineas de CI y clusters de los CD y properties.env (solo lee). R11 pone los ID reales despues del cierre y de C2."
   },
   {
    "id": "trabajo",
    "tipo": "espera",
    "texto": "R6: .\\paso.ps1 4 R6, ya (solo lee): lo que hace trabajo en el original y en rescate, y los commits de paridad."
   },
   {
    "id": "como-ref",
    "tipo": "espera",
    "texto": "R13: Copilot en rescate, despues de R2: arranque real del jar (test y 3 mutantes), codigo de salida, SFTP, logs, puerto de las sondas y restos de la plantilla."
   },
   {
    "id": "trivy",
    "tipo": "espera",
    "texto": "R14: .\\paso.ps1 4 R14 -Seguido, despues de R13: snappy-java 1.1.10.9 si llega la 1.1.10.7 (CVE HIGH de trivy); sigue con R3, R4 y R5."
   },
   {
    "id": "casos-1",
    "tipo": "espera",
    "texto": "R3: va con R14 -Seguido: los 12 casos distintos solos (unos 15 min); sigue con R4 y R5."
   },
   {
    "id": "prueba-2",
    "tipo": "comando",
    "comando": "prueba",
    "nota": "R4: la prueba completa (unos 80 min: el original se ejecuta otra vez)."
   },
   {
    "id": "cierre-1",
    "tipo": "comando",
    "comando": "cierre",
    "nota": "R5, si la prueba sale sin distintos. Lleva -ConfigMapSinInventario pre: cert toma los valores de negocio de pre."
   },
   {
    "id": "ve-trabajo",
    "tipo": "espera",
    "texto": "R12, despues de la prueba completa: envios simulados y ficheros por caso (solo lee). Sin SFTP en el original, si el batch sube ficheros, se mira antes del push."
   },
   {
    "id": "p56",
    "tipo": "prompt",
    "prompt": "56",
    "nota": "R7, despues del cierre. Uno solo. Lo que no sea codigo del migrado, al texto de la PR."
   },
   {
    "id": "push-migrado",
    "tipo": "espera",
    "texto": "R8 lo lanzas tu (paso.ps1 no hace push): rama nueva, push y PR. R9: el texto de la PR (el 72 con como se lanza cada job)."
   },
   {
    "id": "p62",
    "tipo": "prompt",
    "prompt": "62",
    "aLaVez": true,
    "nota": "C1, despues del cierre (rehace el configmap)."
   },
   {
    "id": "p66",
    "tipo": "prompt",
    "prompt": "66",
    "aLaVez": true,
    "nota": "C2. Hace falta 0 PENDIENTE en pre y pro."
   },
   {
    "id": "c5",
    "tipo": "espera",
    "texto": "C5: Copilot en el configmap, despues de C2: SFTP, logs en los tres entornos y bases de negocio como la referencia."
   },
   {
    "id": "c6",
    "tipo": "espera",
    "texto": "C6, despues de C5: las variables que lee el migrado en cada entorno del configmap (solo lee, sin Copilot)."
   },
   {
    "id": "push-configmap",
    "tipo": "espera",
    "texto": "C3 lo lanzas tu: rama nueva, push y PR. C4: el 72 para su texto."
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
    "hecho": true,
    "nota": "Hecho el 30-11: commit en rescate (arranca solo el unico job).",
    "tipo": "espera",
    "texto": "57 Arranque como en el servidor (archivado)"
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
    "hecho": true,
    "nota": "Hecho el 01-12: quito el incrementer, que no se pedia.",
    "tipo": "espera",
    "texto": "61 Lo que el servidor hace y la prueba no (archivado)"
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
    "hecho": true,
    "nota": "Hecho el 30-11: la zona horaria esta igual que la referencia; el configmap bueno es el clon del remoto.",
    "tipo": "espera",
    "texto": "63 Zona horaria y repos de configmap de todos (solo lee) (archivado)"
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
    "id": "cm-negocio",
    "tipo": "espera",
    "texto": "Hecho el 01-12: rutas del SFTP desde el inventario del original (con la triple barra, como los otros batch); fuera java.io.tmpdir, el staging y el puerto; 0 <PENDIENTE>.",
    "hecho": true
   },
   {
    "id": "cm-secret-negocio",
    "tipo": "espera",
    "texto": "Hecho el 01-12: usuario y contrasena de la base de negocio desde un Secret propio de este batch; Spring Batch, desde el suyo.",
    "hecho": true
   },
   {
    "id": "cm-barras",
    "tipo": "espera",
    "texto": "Hecho el 01-12: las rutas con una sola / en pre, pro y cert; ningun valor empieza por //.",
    "hecho": true
   },
   {
    "id": "cm-rutas-locales",
    "tipo": "espera",
    "texto": "Hecho el 01-12: la ruta de salida local fuera en los tres entornos (la referencia no la pone).",
    "hecho": true
   },
   {
    "id": "cm-claves-nuevas",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (un commit en el configmap bueno; la URI documental sale de un Secret). Revisado: el endpoint documental solo esta en la referencia; este configmap no lo lleva.",
    "hecho": true
   },
   {
    "id": "push-configmap-2",
    "tipo": "espera",
    "texto": "Hecho el 01-12: git push del configmap (el clon bueno); la PR 1 lleva el commit de C1.",
    "hecho": true
   },
   {
    "id": "texto-pr-configmap",
    "tipo": "espera",
    "texto": "El TEXTO DE LA PR 1 del configmap, con los Secret a pedir, CERT = PRE, sin staging, puerto ni salida local."
   },
   {
    "id": "push-configmap",
    "tipo": "espera",
    "texto": "Hecho el 01-12: git push del configmap a la PR 1.",
    "hecho": true
   },
   {
    "id": "sonar",
    "tipo": "espera",
    "texto": "Hecho el 01-12: 33 arregladas en rescate, el Bug tambien; quedan 3 Code Smell Major (un DTO con 8 parametros y su Javadoc, y un metodo obsoleto).",
    "hecho": true
   },
   {
    "id": "prueba-3",
    "tipo": "comando",
    "comando": "prueba",
    "hecho": true,
    "nota": "Hecho el 01-12: 9 casos, 9 iguales, en el HEAD de rescate."
   },
   {
    "id": "cierre-4",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 01-12: 3 commits juntados, cobertura 78,4 %."
   },
   {
    "id": "p56-4",
    "tipo": "prompt",
    "prompt": "56",
    "nota": "Hecho el 01-12: migrado limpio salvo el Java de la CI, restos de la referencia y claves fijas que cambian por entorno.",
    "hecho": true
   },
   {
    "id": "push-4",
    "tipo": "espera",
    "texto": "Hecho el 01-12: push del cierre 4 a la PR 2.",
    "hecho": true
   },
   {
    "id": "salida-local",
    "tipo": "espera",
    "texto": "Hecho el 01-12: la salida local por defecto, en una carpeta del contenedor (en rescate, mvn test en verde).",
    "hecho": true
   },
   {
    "id": "rescate-56",
    "tipo": "espera",
    "texto": "Hecho el 01-12: el Java de la CI ya era el de la referencia; la descripcion de la CI, de este batch; las claves fijas, iguales en pre y pro salvo la base documental.",
    "hecho": true
   },
   {
    "id": "limpiar-carpetas",
    "tipo": "espera",
    "texto": "Hecho el 01-12 (decision del usuario): una sola carpeta del migrado, sin sufijo, y rescate sin sufijo; respaldo, stash y git worktree repair. Despues, paso.ps1 -Configurar.",
    "hecho": true
   },
   {
    "id": "base-documental",
    "tipo": "espera",
    "texto": "Hecho el 01-12: en rescate, la URI de la base documental como variable por entorno, sin valor por defecto; el valor de test solo en src/test (88 tests en verde). Lleva credenciales: va a un Secret.",
    "hecho": true
   },
   {
    "id": "prueba-4",
    "tipo": "comando",
    "comando": "prueba",
    "hecho": true,
    "nota": "Hecha el 01-12, tras la salida local y la URI documental: 9 de 9 iguales."
   },
   {
    "id": "cierre-5",
    "tipo": "comando",
    "comando": "cierre",
    "hecho": true,
    "nota": "Hecho el 01-12: 3 commits juntados, cobertura 78,4 % (381 de 486 lineas), 8 avisos de buenas practicas; 1 aviso de las comprobaciones del configmap, falso."
   },
   {
    "id": "p56-5",
    "tipo": "prompt",
    "prompt": "56",
    "hecho": true,
    "nota": "Hecho el 01-12: ningun fallo de codigo; lo de plataforma va a la PR. Antes del push, R9 (comprobacion sin IA)."
   },
   {
    "id": "push-migrado",
    "tipo": "espera",
    "texto": "Push hecho el 01-12 (1801557, PR 2). Falta el TEXTO DE LA PR, con la nota para el senior, y el analisis nuevo de Sonar: cobertura (65 %) y menos de 50 Major.",
    "hecho": true
   },
   {
    "id": "quitar-esqueleto",
    "tipo": "espera",
    "texto": "Decidido por el usuario el 01-12: quitar el esqueleto de la plantilla (segundo paquete raiz que no se carga) en rescate; prueba, cierre y push a la misma PR 2 (R16 a R19)."
   },
   {
    "id": "p71",
    "tipo": "prompt",
    "prompt": "71",
    "nota": "Cuando tengas el despliegue en PRE, no esta noche."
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
