# Qué funciona y qué no

Esto es lo que se midió antes de escribir el kit. Estas cifras se midieron con otro agente de IA y un modelo pequeño, no con Copilot.
Son pruebas propias, con pocas tareas y con repeticiones. Valen como punto de partida y no como promesa: con Copilot todavía no se han medido.
La columna «Fuente» dice de dónde sale cada una: IdeS rama archivo, fábrica y scripts anteriores, todos fuera de este repo.

## Qué funciona

| Qué | Cifra | Fuente | Qué hace el kit |
|---|---|---|---|
| Un test que decide y que el agente puede ver | 45/45 ejecuciones arregladas con el test a la vista frente a 35/45 sin verlo: 15 tareas de código Spring, 3 veces cada una. Es la medida de referencia | IdeS rama archivo, banco de Spring, 03-12 | `arreglar.ps1` pide siempre el test que decide con `-Test` |
| El mismo efecto en otro conjunto de tareas | 36/39 con el test a la vista frente a 20/39 sin verlo: +41 puntos | IdeS rama archivo, banco de mapa | Igual: sin test, no se arregla |
| Una guía corta que dice que no se rinda | 57/60 con la guía v2, 49/60 con la v1, que no decía eso, y 56/60 sin guía | IdeS rama archivo, banco de guías | `guias/java-arreglar.md` es la v2, copiada tal cual |
| La guía v2 en código Spring | 0 ejecuciones sospechosas frente a 32 sin guía; −14,7 % de coste y −19,8 % de tokens | IdeS rama archivo, banco de Spring | La misma guía en todos los arreglos |
| Puertas sin IA entre intento e intento: compilar, tests, secretos, ficheros fuera de lista | Cazaron errores reales de alcance, secretos y tests que faltaban, a coste 0 | fábrica | `antes-del-push.ps1` y las puertas del bucle |
| Un solo agente con puerta, si la tarea cabe en el contexto | 95/97 en 0,56 h frente a 97/97 con varios agentes en 1,74 h y unas 2,5 veces más coste | fábrica | Un agente, una tarea cada vez |
| Cinco preguntas antes de empezar y un plan de una página | Cierra las ambigüedades en dos minutos, antes de gastar cuota | fábrica | `prompts/plantilla-contrato.md` |
| Cada tarea con los ficheros que puede tocar, sin solaparse | Evitó choques entre ramas y regresiones al juntar | fábrica | `escribe` en `prompts/plan.ejemplo.json`; dos tareas que tocan lo mismo van una detrás de otra (`depende`) |

## Qué no

| Idea | Qué pasó | Regla que sale | Fuente |
|---|---|---|---|
| Pedir antes un test que reproduzca el fallo | No sube el acierto (−5,1 puntos, sin diferencia) y cuesta un 27,5 % más | No se pide | IdeS rama archivo |
| Dar el mapa de llamadas en el prompt o como herramienta | 22/39 y 23/39 frente a 20/39 sin mapa: sin ganador, y como herramienta encarece un 16,2 %. En Spring, 0 de 11 fallos eran de no localizar | El mapa no entra en el kit | IdeS rama archivo |
| Que un modelo fuerte escriba el test que luego ve el agente pequeño | 36/45 con ese test, igual que los 36/45 sin test a la vista, en la repetición (otras 45 ejecuciones con las mismas tareas): sin diferencia. La referencia de arriba dio 35/45; son dos medidas distintas | El test lo pone el usuario | IdeS rama archivo, banco de Spring, 04-12 |
| Una revisión con IA después de cada ola de trabajo | 4 olas, 2,10 $ de gasto y 0/97 puntos reales: quitarlas dejó 97/97 | Solo puertas sin IA entre intentos | fábrica |
| Paneles de varios modelos que debaten | 5/10 aciertos, el azar, y entre 1,8 y 3,5 veces más coste | Un solo pase de revisión, a ciegas | fábrica |
| Una guía sin la orden de no rendirse | Bajó el acierto del 93,3 % al 81,7 % (49/60 frente a 56/60), aunque ahorraba coste | La guía v2 lo dice | IdeS rama archivo |
| Tests auto-complacientes | Copilot dio por bueno un test de arranque que no podía fallar (montaba el contexto a su manera) y un jar que no arrancaba con todo en verde | Cada ID lleva un caso negativo y uno de integración, y el test se ve en rojo antes | scripts anteriores |
| Memoria automática sin que nadie la revise | Los agentes anotaron reglas supersticiosas tras un fallo suelto y empeoraron las siguientes corridas | La memoria la escribe una persona o se revisa | fábrica |

## Cómo leer estas cifras
- Pocas tareas y pocas repeticiones: un resultado de unos 5 puntos arriba o abajo es ruido.
- Las pruebas usaron otro agente y un modelo pequeño, no Copilot. Con Copilot y su modelo barato puede salir distinto: por eso `medidas/probado.tsv` empieza vacío y se llena con lo que se mida en la VDI.
- Un verde no prueba nada hasta que ese mismo test se ha visto en rojo.
