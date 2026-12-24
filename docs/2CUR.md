# 2CUR · Usos SUBE — desarrollo

## Alcance y granularidad

Tabla `de_sube_2cur.transporte_sube_usos`, únicamente en la rama Neon development. Una fila por registro de origen por lote. Clave física (`id_lote`, `nro_fila`); la clave de negocio candidata para el hecho vigente es (`fecha_transporte`, `id_servicio`), no una restricción que descarte datos en CUR. El identificador de servicio deriva SHA-256 del arreglo JSONB ordenado de nombre_empresa, linea, amba, tipo_transporte, jurisdiccion, provincia y municipio (incluye nulos de manera inequívoca). No es un código oficial: un cambio en atributos puede cambiar el id. RAW y PRELANDING permanecen intactas.

## Diccionario de datos

| Campo | Tipo PostgreSQL | Nulo | Origen / regla |
|---|---|---|---|
| fecha_transporte | DATE | No | dia_transporte ISO; fecha de negocio. |
| nombre_empresa | VARCHAR(128) | No | RAW: NFC, espacios no separables a normales, compactar, trim, mayúsculas. |
| linea | VARCHAR(64) | No | RAW: misma normalización; conserva códigos alfanuméricos. |
| amba | BOOLEAN | No | RAW SI→true, NO→false. |
| tipo_transporte | VARCHAR(16) | No | RAW normalizado; COLECTIVO, TREN, SUBTE, LANCHAS. |
| jurisdiccion | VARCHAR(16) | Sí | RAW normalizado; blanco→NULL. |
| provincia | VARCHAR(32) | Sí | RAW normalizado; blanco→NULL; JN se conserva como código. |
| municipio | VARCHAR(64) | Sí | RAW normalizado; blanco→NULL; SD/SN como códigos. |
| cantidad | BIGINT | No | RAW entero no negativo; cero válido. |
| dato_preliminar | BOOLEAN | No | RAW SI→true, NO→false. |
| fecha_proceso | VARCHAR(8) | No | Fecha de ingesta YYYYMMDD, no fecha de transporte. |
| id_lote | UUID | No | Identificador de lote RAW y manifiesto. |
| nro_fila | BIGINT | No | Ordinal de RAW, parte de PK. |
| id_servicio | VARCHAR(64) | No | SHA-256 hexadecimal de los siete atributos normalizados. |
| flag_revision | BOOLEAN | No | True cuando fecha+empresa+línea agrupa estados preliminar y definitivo con jurisdicciones diferentes dentro del lote. |
| motivo_revision | VARCHAR(64) | Sí | PRELIMINAR_DEFINITIVO_JURISDICCION para casos marcados; NULL resto. |

## Ejecución reproducible

1. [DDL con comentarios y permisos](../sql/003_de_sube_2cur.sql), ejecutar como propietario en desarrollo.
2. [Validación sin escrituras, carga y controles](../sql/validaciones/02_validacion_2cur.sql), primero ejecutar los SELECT previos.
3. [Carga por lote](../sql/004_carga_de_sube_2cur.sql) en una transacción. El guard comprueba formato, tipos, dominios y tamaños; la carga falla sin truncar ni descartar si no cumple. Reprocesar el mismo lote no duplica registros. Para un lote nuevo parametrizar el UUID en ambas sentencias antes de automatizar.
4. Ejecutar los SELECT postcarga del paso 2. No sumar snapshots entre lotes: 3REF resolverá la versión vigente, los cambios históricos y las incidencias. Los 42 pares quedan marcados en ambas filas (84 registros); todavía no hay regla de negocio validada para descontar las preliminares. No contabilizar automáticamente las dos filas como hechos independientes.

## Evidencias del 24/12/2026 — lote 9ac94814-5599-4e93-9666-f0c84afab8c1

| Control | Resultado |
|---|---:|
| Prevalidación (formato, tipos, dominios, longitudes, metadatos) | 0 inválidos |
| Filas 1RAW / 2CUR | 592.401 / 592.401 |
| Suma de usos 1RAW / 2CUR | 3.447.720.912 / 3.447.720.912 |
| Sin correspondencia RAW / CUR | 0 / 0 |
| Diferencias en cantidad/fecha de transporte/fecha de proceso por fila | 0 |
| Claves físicas y candidatas distintas | 592.401 / 592.401 |
| Filas con flag_revision | 84 (42 pares) |
| Filas con tres campos geográficos NULL | 2.492 |
| Filas preliminares | 37.434 |
| Fecha mínima / máxima | 2026-01-01 / 2026-12-22 |
| Reejecución de INSERT | 0 filas insertadas |
| Comentarios | 16/16 columnas y tabla |
| Tamaño CUR con índice / base completa antes del replay | 163 MB / 316 MB |
| Producción | la tabla DESA no existe allí; no hubo cambios |

Se ejecutó como `sube_etl` (SELECT/INSERT en CUR). El guard bloquea lotes malformados; un futuro mecanismo de control registrará rechazos y errores sin perder el RAW. Validar también volumen y retención antes de conservar múltiples revisiones del CSV anual, por límites del plan gratuito.

## Consulta en DBeaver

```sql
SELECT fecha_transporte,nombre_empresa,linea,tipo_transporte,jurisdiccion,
       cantidad,dato_preliminar,flag_revision,motivo_revision
FROM de_sube_2cur.transporte_sube_usos
WHERE flag_revision
ORDER BY fecha_transporte,nombre_empresa,linea,jurisdiccion;
```

## Próximos enriquecimientos

Necesidad: entender variaciones de demanda y su contexto temporal. Incorporar [tarjetas activas SUBE 2026](https://datos.transporte.gob.ar/dataset/sube-cantidad-de-tarjetas-usuarios-por-fecha/archivo/bbbc243f-ca39-4852-9168-dc656813f552) y [feriados oficiales](https://www.argentina.gob.ar/feriados) con pipelines propios. Luego evaluar [SMN](https://datos.gob.ar/dataset/smn-observaciones-diarias-temperaturas-extremas) y [población INDEC](https://api.indec.gob.ar/datasets/estimaciones_poblacion_departamento_2022_2035). No juntar granularidades que multipliquen tarjetas/operaciones: tarjeta activa no equivale a persona, y las tarjetas por modo pueden solaparse. Los indicadores por tarjeta deben usar un nivel compatible de fecha, AMBA/interior y modo. Las geografías desconocidas no se imputarán.

4CON tendrá hechos de usos y tarjetas, dimensiones de tiempo, servicio y geografía; DM publicará agregaciones y KPIs. Por ahora solo se completaron PRELANDING, 1RAW y 2CUR de usos.
