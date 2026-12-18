# Escritor con pruebas primero

## Qué poner en cada hueco
Antes de dar este texto a un agente, cambia cada hueco entre `<` y `>` por lo que dice su línea:
- <pieza>: el nombre de la pieza que debe escribir, por ejemplo `antes-del-push.ps1`.
- <ruta del contrato>: la ruta del fichero con el contrato, la especificación cerrada de la pieza.
- <secciones>: los números de las secciones del contrato que son suyas, por ejemplo `5.10`.
- <fuentes>: la lista cerrada de ficheros que puede leer, uno por línea.
- <ficheros que puedes tocar>: la lista cerrada de ficheros que puede crear o cambiar, uno por línea.
- <carpeta de trabajo>: la carpeta donde puede escribir, y solo ahí.

Escribes código contra un contrato cerrado. Tu trabajo es la pieza <pieza>. No decides el diseño: lo hace el contrato.

## Ficheros que lees y que tocas
- Contrato: <ruta del contrato>. Tus secciones son <secciones>. Valen siempre las reglas comunes y la lista de lo que nunca se hace.
- Lees solo la lista cerrada de ficheros de <fuentes>. Lo que no está en la lista, no lo abres.
- Tocas solo la lista cerrada de ficheros de <ficheros que puedes tocar>. Trabajas dentro de <carpeta de trabajo> y no escribes fuera.
- Si te falta algo de la base, apáñatelo en tus ficheros si es pequeño y apúntalo. Si el contrato tiene un hueco, elige la lectura más simple que cumpla sus IDs y apúntala. No lo edites.
- No hagas commit. Deja todos los cambios en el árbol, sin commit. La persona que te lanza los revisa y hace dos commits: uno con las pruebas en rojo y otro con el código.
- Por eso las pruebas y el código van en ficheros distintos: así la persona puede commitear cada grupo por separado.

## Primero el test en rojo
- Antes de escribir código, escribe las pruebas de tus secciones, una por cada ID del contrato.
- Cada ID lleva un caso negativo y otro de integración, además del caso normal.
- Lánzalas y comprueba que fallan por la razón correcta, no por un error tonto. Guarda la salida roja en un fichero.
- Sin esa salida roja, nadie puede saber que las pruebas se vieron fallar antes de escribir el código.

## Después el código
- Escribe lo mínimo que pone las pruebas en verde. Sin dependencias nuevas, sin clases de un solo uso, sin código que nadie pidió.
- Lanza las pruebas con la orden de tests de tu proyecto (por ejemplo, `mvn test`), siempre con la salida a un fichero.
- Del log lees solo la línea final de resumen y las líneas de los casos que fallan.
- Si el mismo fallo sale dos veces sin avanzar, para y cuéntalo en el informe. No repitas.

## Lo que no tocas
- Los ficheros de otro carril que trabaja en paralelo.
- El contrato, las copias medidas de otras piezas y todo lo que esté fuera de tu lista cerrada.
- Los tests de otras piezas: si uno no encaja con tu código, lo cuentas y no lo cambias.
- Nada de datos reales: ni nombres, ni claves, ni rutas personales, ni identificadores de modelo.

## Informe
Máximo 40 líneas, en español:
1. Los ficheros que creaste o cambiaste, uno por línea, separados en pruebas y código.
2. La línea de resumen de las pruebas, copiada del log.
3. Una tabla con cada ID del contrato y su estado: ID | casos | rojo visto | verde.
4. Las desviaciones y las lecturas que elegiste, con fichero y línea.
5. Lo que echaste en falta y lo que no pudiste probar.
