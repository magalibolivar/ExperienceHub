# Cómo contribuir

Gracias por querer mejorar el kit. Estas son las pautas para que siga siendo universal, coherente y fácil de usar.

## Qué se puede aportar
- **Nuevos tipos de diagrama** (por ejemplo: paquetes, comunicación, tiempos, C4, BPMN, flujo de datos).
- **Mejoras en los prompts** que reduzcan errores frecuentes. Si podés, incluí un caso donde el prompt anterior fallaba.
- **Temas** de identidad visual (JSON en `themes/`).
- **Ejemplos de otros dominios** (especificaciones en `examples/specs/`).
- **Traducciones** de las fichas y los prompts.
- **Mejoras en los scripts**: layouts, nuevos formatos de entrada, verificaciones.

## Reglas para el contenido
1. **Nada específico de un proyecto.** Los ejemplos usan dominios genéricos y nombres ficticios.
2. **Prompts autónomos.** Cada prompt tiene que funcionar copiado solo, sin depender de otros archivos.
3. **Misma estructura de ficha.** Las nueve secciones en el mismo orden: objetivo, cuándo usarlo, entradas, prompt, reglas, criterios visuales, ejemplo, checklist y errores frecuentes.
4. **Marcadores en mayúsculas** con el formato `{{NOMBRE}}` o `{{NOMBRE | valor por defecto}}`.
5. **Notación estándar.** UML 2.5 donde aplique. Si una ficha usa una convención propia, tiene que decirlo.
6. **Texto claro.** Oraciones cortas, voz activa, sin jerga innecesaria.

## Reglas para los scripts
- Python 3.9 o superior, sin dependencias nuevas obligatorias más allá de las de `requirements.txt`.
- Los colores se toman siempre de `theme.C`; nada de colores fijos en el código.
- Los errores de especificación se informan con `SpecError` y un mensaje que diga qué corregir.
- Toda función nueva de `builders.py` tiene un ejemplo en `examples/specs/` y su formato documentado en `guias/especificaciones-json.md`.
- Antes de proponer cambios, ejecutá desde `scripts/`:
  ```bash
  python -m unittest discover -s ../tests
  python -m sdkit render ../examples/specs/*.json -o /tmp/salida
  ```
  y mirá los PNG generados.

## Proceso
1. Abrí un issue que describa el problema o la propuesta.
2. Hacé un fork y una rama con un nombre descriptivo.
3. Enviá un pull request con capturas del antes y el después si cambia algo visual.
4. Registrá el cambio en `CHANGELOG.md`.
