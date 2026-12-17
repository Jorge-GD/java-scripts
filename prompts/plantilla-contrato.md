# Contrato de <pieza>

Plantilla para escribir el contrato de una pieza antes de construirla. Se rellena una sección tras otra y no se deja ninguna vacía:
si una sección no aplica, se escribe «nada» y por qué. Un contrato corto y cerrado vale más que uno largo.
Quien lo construye lo lee entero y no puede cambiarlo: si hay un hueco, elige la lectura más simple y la apunta en su informe.

## Para qué
Una frase: qué hace la pieza y para quién. Después, lo que queda fuera, en una lista corta.

## Quién ya lo hizo
Antes de diseñar nada, busca quién ya lo resolvió: dentro (el repo, las notas y lo medido) y fuera (lo publicado).
Una fila por cada cosa que se podría reutilizar. Si ya existe, la base de la comparación es lo que existe y no nuestra versión anterior.

| Fuente | Pieza | Veredicto | Motivo |
|---|---|---|---|
| <dónde está: repo, nota o enlace> | <qué hace> | adoptar, adaptar o construir | <por qué, con el dato si lo hay> |

- Adoptar: se usa tal cual. Adaptar: se cambia lo mínimo y se dice qué. Construir: no hay nada que valga, y se explica por qué.

## Nunca
La lista de lo que la pieza no hace jamás, una línea cada una y comprobable: no hace commit, no escribe fuera de su carpeta, no guarda secretos, no llama a la red.

## Interfaz
La forma exacta de usarla: parámetros, tipos, valores por defecto, qué escribe y qué códigos de salida da, con un ejemplo de llamada.

## Comportamiento
Los pasos en orden, con lo que pasa en cada uno. Cada paso se puede comprobar con una prueba.

## Entradas raras
Lo que no es normal y debe estar decidido de antemano: vacío, muy grande, con caracteres raros, repetido, a medias, sin permisos.
Una fila por caso, con lo que debe hacer la pieza.

## Terminado cuando
Los casos que prueban la pieza, cada uno con su ID (tres letras y dos cifras, por ejemplo `ABC-01`) y su tipo:

| ID | Tipo | Caso |
|---|---|---|
| ABC-01 | P | Lo que debe hacer, con la entrada y la salida esperadas. |
| ABC-02 | N | Lo que no debe pasar, y que la pieza se niega o avisa. |
| ABC-03 | I | Varias partes juntas, con programas falsos o con el repo de juguete. |

- P es una prueba de lo que debe hacer. N es una prueba negativa. I es una prueba de integración.
- Cada ID lleva al menos un caso negativo y uno de integración: así un test no puede dar el verde sin haber comprobado nada.
- Cada caso se prueba primero en rojo y después en verde.

## Sin probar
Lo que este contrato no puede comprobar aquí y solo se verá en la máquina de destino. Una línea por cosa, para que no se dé por probado.
