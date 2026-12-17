# Instrucciones para Copilot en este repo

Ejemplo para `.github/copilot-instructions.md`. Cambia cada `<marcador>` por el valor del repo.
Deja solo lo que no se deduce del código: lo que se ve leyendo el código no hace falta repetirlo.

## Órdenes
- Compilar: `mvn -B -q compile <opciones del repo>`
- Un test: `mvn -B test -Dtest=<NombreDelTest>`
- Los tests de un módulo: `mvn -B test -pl <modulo>`

## Versiones
- JDK <17 o 21>, Spring Boot <3.x.y>, Maven <3.9.x>.

## Nunca
- No hagas commit, push ni pull request. Lo hago yo.
- No toques los tests para que pasen. Si un test te parece mal, dilo y para.
- No añadas dependencias al pom.

## Convenciones que no se deducen del código
- <convención 1, por ejemplo: los mensajes de error van en castellano>
- <convención 2, por ejemplo: los tests de integración llevan el sufijo IT>
- <trampa conocida, por ejemplo: el test <NombreDelTest> tarda y no hace falta lanzarlo siempre>
