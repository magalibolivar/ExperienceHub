# Plantilla universal de contexto del proyecto

Completá lo que sepas y dejá en blanco lo que no aplique. Pegala dentro de `<contexto>` en el [prompt maestro](../prompts/00-prompt-maestro.md) o en lugar del bloque «Contexto del proyecto» de cualquier [ficha](../README.md#diagramas).

Una buena plantilla ahorra la mayoría de los errores de los diagramas: nombres inconsistentes, roles inventados, alcance difuso. No hace falta que esté completa para empezar; con las secciones 1 a 4 alcanza para un primer borrador.

```markdown
# Contexto del proyecto

## 1. Identificación
- Nombre del sistema:
- Versión o iteración:
- Descripción en una o dos frases:
- Problema que resuelve:
- Etapa actual: [ ] análisis inicial  [ ] diseño  [ ] en desarrollo  [ ] implementado
- Metodología de trabajo (si importa para los diagramas):

## 2. Alcance
- Qué incluye:
- Qué queda explícitamente afuera:
- Alcance de los diagramas pedidos: [ ] todo el sistema  [ ] un módulo: ______  [ ] un proceso: ______

## 3. Público y uso de los diagramas
- Quién los va a leer (docentes, usuarios, equipo técnico, auditoría):
- Para qué (aprobar el alcance, construir, documentar, rendir, mantener):
- Idioma de las etiquetas:
- Nivel de detalle: [ ] alto nivel  [ ] intermedio  [ ] detallado

## 4. Actores y roles
| Rol | Tipo (persona / sistema externo / tiempo) | Responsabilidad principal | Accede a |
|---|---|---|---|
|  |  |  |  |

## 5. Procesos de negocio
| Código | Proceso | Disparador | Resultado | Roles que participan |
|---|---|---|---|---|
|  |  |  |  |  |

## 6. Casos de uso o funciones
| Código | Nombre (verbo + objeto) | Actor | Proceso | Prioridad |
|---|---|---|---|---|
|  |  |  |  |  |

## 7. Reglas de negocio
| Código | Regla | Dónde se aplica |
|---|---|---|
|  |  |  |

## 8. Entidades y conceptos del dominio
| Concepto | Descripción | Atributos clave | Tiene ciclo de vida (estados) |
|---|---|---|---|
|  |  |  |  |

## 9. Arquitectura y tecnología
- Estilo arquitectónico (capas, hexagonal, MVC, microservicios, cliente-servidor…):
- Capas, módulos o servicios:
- Lenguajes y frameworks:
- Motor de base de datos:
- Integraciones externas (sistema, protocolo, para qué):
- Entornos y despliegue (equipos, servidores, nube, contenedores):

## 10. Convenciones de nombres
- Idioma del código:
- Estilo (PascalCase, camelCase, snake_case):
- Prefijos o sufijos (Servicio, Repository, Form, Controller…):
- Códigos de documentación (ej.: PN01, CU-001, T02):

## 11. Fuentes disponibles
- [ ] Documentación funcional o propuesta:
- [ ] Requisitos o historias de usuario:
- [ ] Código fuente (repositorio, carpetas relevantes):
- [ ] Esquema de base de datos (script, diagrama, migraciones):
- [ ] Archivos de despliegue (instalador, Dockerfile, pipelines):
- Prioridad si se contradicen:

## 12. Glosario
| Término | Significado | Sinónimos que NO usar |
|---|---|---|
|  |  |  |

## 13. Identidad visual
- Usar: [ ] estilo por defecto del kit  [ ] tema: ______  [ ] guía propia adjunta
- Restricciones (impresión en blanco y negro, tamaño de página, logos):
```

## Consejos para completarla
- **Roles antes que personas.** Escribí «Supervisor», no el nombre de quien ocupa el puesto.
- **Un nombre por concepto.** Si en tu equipo dicen «cliente», «usuario» y «socio» para lo mismo, elegí uno y anotá los otros en «Sinónimos que NO usar».
- **Reglas con código.** Numerar las reglas (RN01, RN02…) permite citarlas en notas de los diagramas y en las especificaciones.
- **Fuentes con prioridad.** Si el sistema ya existe, el código y la base mandan sobre la documentación vieja.
