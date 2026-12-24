# 3REF — SUBE (DESA)

## Alcance y evidencia de carga inicial

Se parte de las tres fuentes verificadas en PRELANDING, 1RAW y 2CUR, sin modificar producción. Las tres versiones semilla corresponden a la ingesta del 24/12/2026. La fecha de transporte es de negocio; fecha_proceso (YYYYMMDD) es de ingesta. El historial físico está en RAW y CUR, no se pierde información al modelar las claves de negocio en REF.

| Tabla | PK | Filas / claves únicas |
|---|---|---:|
| dim_fecha | fecha | 366 / 366 |
| dim_servicio | id_servicio | 2.492 / 2.492 |
| dim_segmento_tarjeta | id_segmento | 250 / 250 |
| calendario_eventos | id_lote, nro_fila | 35 / 35 |
| calendario_eventos_locales | id_lote, nro_fila, jurisdiccion_aplica | 3 / 3 |
| fct_usos_diarios | fecha_transporte, id_servicio | 592.401 / 592.401 |
| fct_tarjetas_diarias | fecha_transporte, id_segmento | 84.120 / 84.120 |

Resultados ejecutados en Neon DESA el 24/12:
- Usos: **3.447.720.912** transacciones netas, 37.434 registros preliminares, 84 filas en revisión. No son personas únicas.
- Tarjetas: 1.389.058.018 tarjetas-día segmentadas del nivel TOTAL; 29.230 filas con revisión TOTAL superior a modos, 23.600 con género no documentado. No sumar TOTAL y modos.
- Calendario: 366 fechas (año 2026 completo y 2027-01-01), 35 eventos, 17 feriados nacionales 2026, 3 turísticos, 1 no laborable general y 2 fechas con eventos locales.
- SELECT previo: 0 excedentes de clave. La carga inicial comparó todas las columnas de negocio y de linaje con SELECT esperado mediante EXCEPT bidireccional, 0 diferencias. Replay completo: 0 filas insertadas en todas las tablas, 0 diferencias. Joins de hechos de usos a fecha y servicio: 592.401 filas y 3.447.720.912 cantidad, sin inflación.
- Comentarios: 7/7 tablas, 64/64 columnas. Tamaño de la base: 608 MiB (637.353.984 bytes), frente a 345 MiB antes de REF; fct_usos 229 MiB, fct_tarjetas 33 MiB, incluidos índices. No duplicar hechos completos en 4CON y múltiples snapshots en PostgreSQL sin revisar capacidad.

## Diseño y reglas de negocio

- Fecha única por día; los eventos específicos o locales no vuelven feriado a todo el país. El puente local debe usarse con EXISTS o agregarse antes del join: nunca multiplicar hechos por evento.
- ID de servicio deriva de los siete atributos normalizados (empresa, línea, AMBA, modo, jurisdicción, provincia, municipio). ID de segmento deriva de AMBA, ATSF, género y modo. SHA-256 de arreglos JSONB inequívocos preserva NULL. Dimensiones agrupadas por atributos para formar el catálogo, no DISTINCT para eliminar duplicados de hechos.
- Cada hecho conserva ID de lote, ordinal, fecha_proceso y hash_registro de las medidas/flags. El timestamp de actualización se genera solo en inserción inicial; el replay no lo cambia. La trazabilidad completa es consultable en CUR/RAW.
- Los 42 pares ambiguos (84 filas) todavía no son duplicados confirmados. Se conservan y se marcan. No interpretar la suma como demanda libre de potenciales reclasificaciones. Ninguna baja automática ni corrección inventada.
- No unir tarjetas a usos por empresa/línea: el grano común es fecha, modo, AMBA. Cualquier ratio requiere agregaciones independientes y revisión de cobertura y notas metodológicas. TOTAL no es la suma de medios.

## Diccionario (DDL con comentarios persistentes)

### dim_fecha
Una fila por fecha de calendario 2026 y el primer día de 2027; feriados generales separados de eventos locales y específicos. No unir hechos directamente al calendario de eventos.

| Campo | Tipo/restricción | Significado |
|---|---|---|
| fecha | DATE PRIMARY KEY | Día del calendario civil; clave de la dimensión. |
| anio | SMALLINT NOT NULL | Año calendario. |
| mes | SMALLINT NOT NULL CHECK(mes BETWEEN 1 AND 12) | Mes calendario 1-12. |
| dia | SMALLINT NOT NULL CHECK(dia BETWEEN 1 AND 31) | Día del mes. |
| dia_semana | SMALLINT NOT NULL CHECK(dia_semana BETWEEN 1 AND 7) | Día ISO de la semana, lunes=1. |
| flag_fin_semana | BOOLEAN NOT NULL | Sábado o domingo. |
| flag_feriado_nacional | BOOLEAN NOT NULL | Evento de alcance nacional de tipo INAMOVIBLE o TRASLADABLE; no incluye turismo. |
| flag_turistico | BOOLEAN NOT NULL | Día turístico nacional según calendario oficial. |
| flag_no_laborable_general | BOOLEAN NOT NULL | Día no laborable de alcance general, no confundir con feriado. |
| flag_evento_local | BOOLEAN NOT NULL | Existe evento local; no implica aplicación universal. |
| flag_evento_especifico | BOOLEAN NOT NULL | Existe no laborable específico; no aplicable a toda la población. |
| cantidad_eventos | INTEGER NOT NULL CHECK(cantidad_eventos>=0) | Cantidad de eventos publicados para la fecha en el lote calendario. |
| id_lote_calendario | UUID NOT NULL REFERENCES ctl.control_archivos_calendario(id_lote) | Lote oficial usado para construir indicadores; fecha sin evento también queda vinculada. |

### dim_servicio
Servicio identificado por los siete atributos normalizados de 2CUR; no constituye identificador oficial de operador ni línea.

| Campo | Tipo/restricción | Significado |
|---|---|---|
| id_servicio | VARCHAR(64) PRIMARY KEY CHECK(id_servicio ~ '^[0-9a-f]{64}$') | SHA-256 de atributos canónicos; mismo ID que 2CUR. |
| nombre_empresa | VARCHAR(128) NOT NULL | Nombre normalizado de la empresa según 2CUR. |
| linea | VARCHAR(64) NOT NULL | Código de línea informado, conserva texto. |
| amba | BOOLEAN NOT NULL | Indicador AMBA del origen. |
| tipo_transporte | VARCHAR(16) NOT NULL | Modo homologado en 2CUR. |
| jurisdiccion | VARCHAR(16) | Jurisdicción informada, NULL cuando no consta. |
| provincia | VARCHAR(32) | Código informado, JN no representa provincia. |
| municipio | VARCHAR(64) | Código informado, SD/SN no equivalen a municipios. |
| fecha_primera_observacion | DATE NOT NULL | Menor fecha de transporte observada para este identificador en lote semilla. |

### dim_segmento_tarjeta
Combinación estable de AMBA, motivo ATSF, género y modo. Conserva NULL y nivel TOTAL como dimensiones explícitas.

| Campo | Tipo/restricción | Significado |
|---|---|---|
| id_segmento | VARCHAR(64) PRIMARY KEY CHECK(id_segmento ~ '^[0-9a-f]{64}$') | SHA-256 del arreglo JSONB canónico AMBA, motivo, género y modo; incluye NULL. |
| amba | BOOLEAN NOT NULL | Indicador AMBA del origen. |
| motivo_atsf | VARCHAR(64) | Motivo informado del atributo social federal, nulo desconocido. |
| genero | VARCHAR(1) | Categoría F/M/X o NULL; X conservado sin interpretar. |
| tipo_transporte | VARCHAR(16) NOT NULL | Modo homologado, incluye TOTAL como nivel separado. |
| es_total | BOOLEAN NOT NULL CHECK(es_total=(tipo_transporte='TOTAL')) | Marca TOTAL publicado; no sumarlo junto con modos. |
| flag_genero_no_documentado | BOOLEAN NOT NULL | Género no nulo fuera de F/M enumerados en diccionario. |

### calendario_eventos
Eventos oficiales individuales de lote semilla, incluidas fechas repetidas; conservar por trazabilidad, no unir directamente a hechos.

| Campo | Tipo/restricción | Significado |
|---|---|---|
| id_lote | UUID NOT NULL REFERENCES ctl.control_archivos_calendario(id_lote) | Lote de calendario verificado. |
| nro_fila | BIGINT NOT NULL | Ordinal del evento en JSON fuente. |
| fecha_evento | DATE NOT NULL REFERENCES de_sube_3ref.dim_fecha(fecha) | Fecha de evento oficial. |
| nombre_evento | VARCHAR(256) NOT NULL | Nombre normalizado en CUR. |
| tipo_evento | VARCHAR(16) NOT NULL | Categoría oficial del evento. |
| alcance | VARCHAR(16) NOT NULL | NACIONAL, GENERAL, ESPECIFICO, LOCAL o REVISAR según CUR. |
| jurisdicciones_aplica | TEXT[] | Jurisdicciones validadas para evento LOCAL; NULL en otros casos. |
| fecha_actualizacion_fuente | TIMESTAMPTZ NOT NULL | Fecha de modificación publicada por la fuente. |
| fecha_proceso | VARCHAR(8) NOT NULL | YYYYMMDD de ingesta; el JSON completo y descripción se consultan en CUR. |
| flag_fuera_anio | BOOLEAN NOT NULL | Evento fuera del año nominal de publicación. |

### calendario_eventos_locales
Puente evento-jurisdicción para alcance local. Una fila por evento y jurisdicción, usar EXISTS o agregar por fecha y jurisdicción antes de unir.

| Campo | Tipo/restricción | Significado |
|---|---|---|
| id_lote | UUID NOT NULL | Lote de calendario cuyo evento se referencia. |
| nro_fila | BIGINT NOT NULL | Ordinal del evento fuente. |
| jurisdiccion_aplica | TEXT NOT NULL | Jurisdicción afectada según la validación oficial de 2CUR. |

### fct_usos_diarios
Hecho diario por servicio; versión semilla íntegra, casos de jurisdicción en revisión conservados. PK de negocio fecha+servicio; RAW/CUR preservan todas las versiones.

| Campo | Tipo/restricción | Significado |
|---|---|---|
| fecha_transporte | DATE NOT NULL REFERENCES de_sube_3ref.dim_fecha(fecha) | Fecha de negocio del uso según CUR. |
| id_servicio | VARCHAR(64) NOT NULL REFERENCES de_sube_3ref.dim_servicio(id_servicio) | Identificador canónico del servicio, FK dimensión. |
| cantidad | BIGINT NOT NULL CHECK(cantidad>=0) | Cantidad de usos/transacciones netas, no pasajeros. |
| dato_preliminar | BOOLEAN NOT NULL | Indicador preliminar publicado. |
| flag_revision | BOOLEAN NOT NULL | Caso de potencial reclasificación de jurisdicción; no implica baja. |
| motivo_revision | VARCHAR(64) | Motivo de revisión CUR o NULL. |
| fecha_proceso | VARCHAR(8) NOT NULL CHECK(fecha_proceso ~ '^[0-9]{8}$') | Fecha de ingesta de la versión fuente YYYYMMDD. |
| id_lote | UUID NOT NULL REFERENCES ctl.control_archivos(id_lote) | Lote de la versión observada; manifiesto y prelanding. |
| nro_fila | BIGINT NOT NULL CHECK(nro_fila>0) | Ordinal de fila CUR/RAW, junto a id_lote. |
| hash_registro | VARCHAR(64) NOT NULL CHECK(hash_registro ~ '^[0-9a-f]{64}$') | SHA-256 canónico de cantidad, preliminar y flags/motivo; excluye metadatos de carga y PK. |
| ts_actualizacion | TIMESTAMPTZ NOT NULL DEFAULT now() | Instante de inserción o modificación efectiva del hecho en REF. |

### fct_tarjetas_diarias
Hecho separado de tarjetas diarias por segmento AMBA/motivo/género/modo; el nivel TOTAL se mantiene separado de modos. No equivale a personas únicas.

| Campo | Tipo/restricción | Significado |
|---|---|---|
| fecha_transporte | DATE NOT NULL REFERENCES de_sube_3ref.dim_fecha(fecha) | Fecha de negocio del reporte. |
| id_segmento | VARCHAR(64) NOT NULL REFERENCES de_sube_3ref.dim_segmento_tarjeta(id_segmento) | FK de segmento canónico. |
| cant_trj | BIGINT NOT NULL CHECK(cant_trj>=0) | Tarjetas informadas por día y segmento; no pasajeros ni únicos anuales. |
| dato_preliminar | BOOLEAN NOT NULL | Indicador preliminar publicado. |
| flag_total_supera_modos | BOOLEAN NOT NULL | TOTAL publicado supera la suma de medios en grupo; revisar no corregir. |
| flag_modos_incompletos | BOOLEAN NOT NULL | Falta o duplicación de algún nivel del grupo. |
| fecha_proceso | VARCHAR(8) NOT NULL CHECK(fecha_proceso ~ '^[0-9]{8}$') | Fecha de ingesta de versión YYYYMMDD. |
| id_lote | UUID NOT NULL REFERENCES ctl.control_archivos(id_lote) | Lote fuente verificado. |
| nro_fila | BIGINT NOT NULL CHECK(nro_fila>0) | Ordinal CUR/RAW para trazabilidad. |
| hash_registro | VARCHAR(64) NOT NULL CHECK(hash_registro ~ '^[0-9a-f]{64}$') | SHA-256 canónico de cantidad, preliminar y flags; excluye metadatos y PK. |
| ts_actualizacion | TIMESTAMPTZ NOT NULL DEFAULT now() | Instante de inserción o modificación efectiva en REF. |

## Estrategia de evolución — pendiente probar una segunda versión real

El script 010 es carga inicial de los lotes explícitos, idempotente y transaccional. Si el destino contiene otros registros o valores distintos, revierte; no es un UPSERT incremental. Los scripts de comparación 06 distinguen NUEVO, MODIFICADO, SIN_CAMBIO, AUSENTE_REVISAR con igualdad nula segura. Se ejecutaron con la misma versión a ambos lados como prueba de identidad (592.401 y 84.120 sin cambios), no prueba de una corrección real.

Para futuras publicaciones: validar SHA distinto, fechas y cobertura histórica, unicidad por lote y clave, y manifestación de origen antes de comparar. Comparar toda la ventana solapada, incluso meses anteriores. La versión posterior validada para una misma clave puede cambiar cantidad/preliminar; implementar SCD1 mediante UPSERT por clave solo cuando el hash de contenido difiera, conservar la versión previa en la fuente histórica. Ausencias y posibles cambios de jurisdicción deben quedar en revisión hasta confirmar alcance/corrección, sin baja automática. No considerar fecha_proceso parte de la PK ni preferir 'definitivo' ciegamente sobre una publicación posterior. Si hay dos descargas el mismo día, identificar orden verificable por versión/instante del lote; no desempatar por UUID arbitrario. Para cambios de calendario, validar nueva publicación, recalcular atributos de dim_fecha y puente sin multiplicar hechos. Evaluar almacenamiento de snapshots originales y comparaciones externas por fecha en Parquet antes de volver a materializarlos completos: la huella de DESA ya es 608 MiB.

## Ejecución reproducible

1. [SELECT previos y controles de 3REF](../sql/validaciones/05_validacion_3ref.sql), primer bloque antes de DDL.
2. [DDL con comentarios, PK y FK](../sql/009_de_sube_3ref.sql), propietario, solo DESA.
3. [Carga inicial](../sql/010_carga_de_sube_3ref.sql), transacción con validación previa y conciliación completa al terminar.
4. Reejecutar carga y controles. [Comparación de versiones](../sql/validaciones/06_comparacion_versiones.sql) se prueba con identidad hasta recibir una segunda revisión real, no escribe.

Siguiente etapa: 4CON, integración lógica y enriquecimiento por calendario. Diseñar con huella de almacenamiento medida: preferir vistas sobre hechos refinados y materializar únicamente las salidas que aportan valor, o evaluar alternativas de almacenamiento externo antes de duplicar todos los hechos. Producción permanece intacta.
