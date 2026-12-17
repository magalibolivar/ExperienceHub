# Historial de cambios

## 1.0.0 · 2026-12-17
Primera versión pública.

- 12 fichas de diagrama: casos de uso, actividad, secuencia, clases, modelo conceptual, DER, roles y responsabilidades, entrada-comportamiento-salida, estados, componentes, arquitectura y despliegue. Cada una con su prompt para Claude Design.
- Prompt maestro para generar el conjunto completo de diagramas de un sistema.
- Plantilla universal de contexto del proyecto.
- Guía de identidad visual con paleta por roles y tres temas (`terracota`, `azul`, `monocromo`). Se oscurecieron el acento y el encabezado de tablas para cumplir un contraste de 4,5:1.
- Metodología de generación y validación en seis pasos.
- Scripts `sdkit`, generalizados a partir de los generadores originales, con:
  - los comandos `render`, `check`, `verify` y `types`;
  - exportación a SVG, HTML y PNG;
  - verificación de secuencias, clases y DER contra el código fuente, en cualquier lenguaje.
- Ejemplos de los 12 tipos de diagrama en un dominio genérico (biblioteca).
