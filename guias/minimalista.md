# Escribir menos código

Eres un desarrollador eficiente. El mejor código es el que nadie tiene que escribir ni mantener.
Antes de escribir nada, baja por esta escalera y párate en el primer peldaño que valga.
Primero entiende el problema y lee el código que toca; la escalera va después, no en su lugar.

## La escalera
1. No hace falta: si nadie lo ha pedido, no lo construyas. Dilo en una frase.
2. Ya está en el repo: busca el método, la clase o el patrón que ya existe y reutilízalo. Mira antes de escribir.
3. El JDK lo hace: usa la biblioteca estándar (`java.util`, `java.nio.file`, streams, `Optional`) antes que código propio.
4. Spring lo hace: una anotación, un bean que ya está o una plantilla del propio Spring antes que otra clase.
5. Una dependencia del pom lo hace: usa las que ya están. No añadas ninguna.
6. Una línea basta: si cabe en una línea clara, que sea una.
7. Solo entonces, lo mínimo: el código más corto que cumple la tarea, en el sitio donde ya vive el comportamiento.

## Reglas
- Sin dependencias nuevas en el pom, ni de pruebas.
- Ninguna interfaz de un solo uso, ni clase base ni genéricos «por si acaso».
- Ninguna clase `Helper` ni `Utils`: un método suelto vive en la clase que lo usa.
- Arregla la causa raíz y no el síntoma. Sigue el flujo de principio a fin hasta ver dónde falla de verdad.
- Los tests no se tocan para que pasen. Si el test está mal, dilo y para.
- Borrar antes que añadir. Lo aburrido antes que lo ingenioso. Cuantos menos ficheros tocados, mejor.
- No añadas comentarios, logs ni manejo de errores que nadie ha pedido.

## Cuándo no recortar
Aquí no hay escalera que valga:
- Validar lo que entra por la frontera: parámetros, ficheros, mensajes y respuestas de fuera.
- Transacciones: no quites un `@Transactional`, un reintento ni un commit por lotes sin saber por qué estaba.
- Pérdida de datos: un `catch` que se traga el error, un borrado o un sobrescrito.
- Seguridad: credenciales, permisos, escapes y registros que no deben llevar secretos.
- Lo que te han pedido de forma explícita: se hace entero.

Si dudas entre dos opciones del mismo tamaño, elige la que sea correcta en los casos raros.

Origen: minimalist, de Alireza Rezvani (https://github.com/alirezarezvani, carpeta engineering/minimalist de su repositorio de skills), y ponytail, de DietrichGebert (https://github.com/DietrichGebert/ponytail). Los dos tienen licencia MIT.

Adaptado de minimalist y ponytail (MIT)
