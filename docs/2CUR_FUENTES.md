# 2CUR — Tarjetas SUBE y calendario

Solo desarrollo. Se mantienen todas las filas de los dos lotes, derivadas de sus tablas 1RAW. No se cruzan hechos entre ambientes y no se descartan discrepancias de origen.

## Tarjetas: de_sube_2cur.transporte_sube_tarjetas

| Campo | Tipo | Nulo | Regla |
|---|---|---|---|
| fecha_transporte | DATE | No | DIA_TRANSPORTE |
| amba | BOOLEAN | No | SI→TRUE |
| motivo_atsf | VARCHAR(64) | Sí | NFC, trim, mayúsculas. Blanco→NULL. No se presume ausencia de beneficio. |
| genero | VARCHAR(1) | Sí | F/M/X, blanco→NULL. X no documentado, se conserva. |
| tipo_transporte | VARCHAR(16) | No | LANCHA→LANCHAS para homologar con usos; TOTAL se mantiene. |
| cant_trj | BIGINT | No | Entero no negativo, tarjetas por día y segmento. |
| dato_preliminar | BOOLEAN | No | SI→TRUE |
| fecha_proceso | VARCHAR(8) | No | YYYYMMDD de ingesta. |
| id_lote | UUID | No | PK física y trazabilidad RAW. |
| nro_fila | BIGINT | No | PK física y trazabilidad RAW. |
| es_total | BOOLEAN | No | TRUE para TOTAL publicado. |
| flag_total_supera_modos | BOOLEAN | No | Marca todas las cinco filas del grupo completo cuando TOTAL supera suma por cuatro medios. |
| flag_modos_incompletos | BOOLEAN | No | Falta o duplicación de cualquiera de los cinco niveles de un grupo. |
| flag_genero_no_documentado | BOOLEAN | No | Género no nulo fuera de F/M, según catálogo publicado. |

La PK técnica es (id_lote,nro_fila); negocio candidato fecha_transporte, amba, motivo_atsf, genero, tipo_transporte. No usar cantidad ni preliminar como PK ni eliminar registros. Las flags pueden solaparse.

## Calendario: de_sube_2cur.calendario_feriados

| Campo | Tipo | Nulo | Regla |
|---|---|---|---|
| fecha_evento | DATE | No | startDate |
| nombre_evento | VARCHAR(256) | No | NFC y espacios; conserva texto legible. |
| descripcion_evento | VARCHAR(128) | Sí | Ausencia/blanco→NULL. |
| tipo_evento | VARCHAR(16) | No | Categoría oficial en mayúsculas. |
| ubicacion_nombre | VARCHAR(64) | No | Nombre literal del origen. |
| ubicacion_tipo | VARCHAR(32) | No | Tipo literal de location. |
| fecha_actualizacion_fuente | TIMESTAMPTZ | No | Fecha de modificación declarada por el documento. |
| anio_fuente | SMALLINT | No | Año nominal de temporalCoverage. |
| json_evento | JSONB | No | Elemento original completo. PRELANDING preserva bytes. |
| fecha_proceso | VARCHAR(8) | No | YYYYMMDD de ingesta. |
| id_lote | UUID | No | PK física y trazabilidad RAW. |
| nro_fila | BIGINT | No | PK física y trazabilidad RAW. |
| alcance | VARCHAR(16) | No | NACIONAL, GENERAL, ESPECIFICO, LOCAL, REVISAR. |
| jurisdicciones_aplica | TEXT[] | Sí | Solo para feriados locales validados. |
| flag_fuera_anio | BOOLEAN | No | Fecha no pertenece al año nominal. |

El criterio de alcance distingue feriados/nacionales y turísticos, Jueves Santo como día no laborable general, días no laborables específicos con notas (a/b/c) y los dos eventos locales de la visita papal. Locales: 10/11 CABA y Córdoba, 11/11 Buenos Aires, según [DNU 1103/2026](https://www.argentina.gob.ar/normativa/nacional/norma-430580/texto). El JSON indicaba Argentina incluso en esos eventos: preservamos ese dato original y agregamos el alcance correcto. Cualquier evento no comprendido queda REVISAR, no se inventa alcance. No considerar 24/12 o 31/12 feriados generales: [decreto de asueto 1512/2026](https://www.argentina.gob.ar/normativa/nacional/norma-433571/texto) separado, no incluido en JSON.

Los 35 eventos se mantienen (34 de 2026, uno de 2027). La tabla no es dim_tiempo: hay fechas repetidas; para REF/CON se construirán fecha única y tabla de alcance por provincia.

## Evidencias reales 24/12/2026 — DESA

| Control | Tarjetas | Calendario |
|---|---:|---:|
| Filas RAW / CUR | 84.120 / 84.120 | 35 / 35 |
| Prevalidación de formatos y longitudes | 0 inválidos | 0 inválidos |
| Sin correspondencia RAW/CUR | 0 / 0 | 0 / 0 |
| Diferencias al comparar todos los campos esperados y cargados | 0 | 0 |
| Reejecución | 0 insertadas | 0 insertadas |
| Comentarios de columna | 14/14 | 15/15 |

Tarjetas:
- TOTAL publicado acumulado: 1.389.058.018 **tarjetas-día segmentadas** (no personas ni tarjetas únicas anuales).
- 5.846 grupos en revisión; 29.230 filas correspondientes. 0 modos incompletos.
- 23.600 filas de género no documentado X, 3.560 género nulo, 14.240 motivo nulo, 5.510 preliminares.
- 16.824 filas de TOTAL. Nunca sumar estas junto con los modos desagregados.

Calendario:
- 35 eventos en 32 fechas distintas; uno fuera del año nominal.
- 17 feriados nacionales de 2026, 2 eventos locales (3 combinaciones fecha-jurisdicción), 11 no laborables específicos y uno general. 0 eventos con alcance REVISAR.

Tamaño: 2CUR tarjetas 12 MB, calendario 72 kB, base DESA 345 MB antes del replay. Producción verificada sin tablas DESA.

## Scripts reproducibles

1. Ejecutar [DDL 2CUR](../sql/007_de_sube_2cur_fuentes.sql) como propietario en desarrollo.
2. Ejecutar los SELECT previos de [validaciones](../sql/validaciones/04_validacion_fuentes_2cur.sql).
3. [Cargar ambos lotes](../sql/008_carga_de_sube_2cur_fuentes.sql) con rol sube_etl. Guard previo: lotes vacíos/formatos/tipos/tamaños inválidos abortan; no recorta valores. La PK física impide duplicar la versión en el replay. Futuras cargas exigirán parametrizar id_lote, auditar errores y considerar retención.
4. Verificar SELECT postcarga. El control compara todos los campos de transformación, incluyendo flags y JSONB, no solo cantidades.

## Siguiente diseño

3REF: resolver versión vigente de snapshots anuales con trazabilidad y reglas explícitas para preliminares/definitivos. Preparar hechos separados, dimensiones estables y calendario por fecha. No unir la tabla de eventos directamente al hecho de usos ni la de tarjetas por línea. 4CON consolidará dimensiones y hechos compatibles; DM calculará KPIs de demanda (tasas por tarjetas-día cuando se confirme cobertura/segmentación) y tendencias por tipo de día.
