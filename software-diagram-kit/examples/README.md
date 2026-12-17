# Ejemplos

Los 12 tipos de diagrama aplicados a un mismo dominio genérico: el sistema de préstamos de una biblioteca.

- [`specs/`](specs): especificaciones JSON, listas para `python -m sdkit render`.
- [`output/`](output): resultado de cada especificación en SVG (editable) y PNG (2×).

Para regenerarlos desde `scripts/`:

```bash
python -m sdkit render ../examples/specs/*.json -o ../examples/output
```

Para probar otro tema, agregá `--theme azul` o `--theme monocromo`.
