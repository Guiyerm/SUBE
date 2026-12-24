# 4CON y Data Mart — SUBE (DESA)

## Arquitectura y alcance

Se usan dos vistas 4CON sobre los hechos/dimensiones 3REF. No materializar todos los hechos nuevamente evita elevar el consumo de PostgreSQL. El DM tiene cinco tablas físicas de métricas y dos vistas de análisis complementario; Streamlit consultará exclusivamente DM usando rol de lectura. No se alteró producción.

- 4CON `de_sube_4con.vw_usos_diarios`: atributos de servicio, fecha, tipo de día, procedencia geográfica y alcance local. Para saber si un evento local aplica se usa EXISTS con el puente de calendario. JN y NULL se mantienen como provincia geográfica desconocida; C.A.B.A se homologa a CABA. En día de evento local, aplicación es NULL para geografía desconocida. El dato representa provincia informada del servicio, no ubicación individual de cada viaje.
- 4CON `de_sube_4con.vw_tarjetas_diarias`: segmento, modo, nivel TOTAL y calendario general. AMBA no permite determinar provincia local. Conservar flags de calidad y trazabilidad.
- Tipo de día general es excluyente (feriado nacional > turístico > no laborable general > fin de semana > día de semana). Flags originales permanecen independientes y pueden coincidir: por ejemplo, un no laborable general puede ser también feriado. No tratar los días locales/específicos como feriados generales.
- Indicadores de cantidad, participación preliminar, días observados, promedio por día y variación diaria. La serie mensual de diciembre es parcial hasta 22/12; no comparar la suma de un mes incompleto con meses completos sin advertencia.
- Tarjetas: sumar únicamente segmentos de un mismo nivel (TOTAL separado de modos), rotular como tarjetas-día segmentadas, no pasajeros o tarjetas únicas anuales. No calcular usos por tarjeta hasta confirmar exclusividad de segmentos y metodología. Comparación demanda vs tarjetas por fecha, modo y AMBA, FULL JOIN después de agregar cada fuente por separado. Ausencias son NULL, no cero. Las flags pueden solaparse.

## Evidencia de ejecución 24/12/2026

| Objeto | Filas / claves únicas | Total conciliado |
|---|---:|---:|
| 4CON usos | 592.401 / 592.401 | 3.447.720.912 |
| 4CON tarjetas | 84.120 / 84.120 | 1.389.058.018 (solo TOTAL) |
| DM usos diarios modo AMBA | 2.065 / 2.065 | 3.447.720.912 |
| DM usos mensuales servicio | 23.600 / 23.600 | 3.447.720.912 |
| DM usos mensuales jurisdicción | 420 / 420 | 3.447.720.912 |
| DM usos mensuales tipo día | 220 / 220 | 3.447.720.912 |
| DM tarjetas diarios modo AMBA | 3.560 / 3.560 | 1.389.058.018 (solo TOTAL) |

- 4CON conserva las 84 filas de usos en revisión y las 29.230 de tarjetas con diferencias de TOTAL frente a suma de medios.
- Evento local 10/11: 85 filas aplican por provincia declarada, 1.638 no coinciden y 140 geografía desconocida. 11/11: 341 aplican, 1.409 no y 139 desconocidas. No se multiplican filas ni se asignan códigos JN.
- DM carga inicial y replay: comparación bidireccional de todos los campos (EXCEPT) sin diferencias; replay 0 nuevas filas en las cinco tablas.
- `vw_demanda_vs_tarjetas_diaria`: 2.848 grupos sin TOTAL; 2.065 con ambas fuentes, 783 SOLO_TARJETAS (todos con 0 tarjetas informadas; usos ausentes quedan NULL), 0 SOLO_USOS. El total de usos de la vista concilia; no inferir ausencia de actividad sin verificar.
- `vw_usos_variacion_diaria`: 2.065 grupos, 2.022 con fecha anterior consecutiva y 43 sin variación porcentual (no se imputa).
- En los 356 días observados, la media nacional de usos por día de semana es 12.098.103 (236 días), fin de semana 5.060.708 (101), feriado nacional 3.871.337 (16) y turístico 6.498.528 (3). Es una asociación descriptiva; no demuestra causalidad.
- Comentarios verificados: 2/2 vistas y 57/57 columnas de 4CON; 7/7 objetos y 91/91 columnas de DM. Rol `sube_dashboard`: SELECT real de cinco tablas y dos vistas; sin INSERT al DM, sin USAGE en REF ni CON. La base queda en 618 MiB (648.290.304 bytes), aproximadamente 10 MiB adicionales sobre REF. Producción: 0 objetos en esquemas CON/DM del proyecto.

## Diccionario de 4CON

### vw_usos_diarios
Hecho de usos refinado con dimensiones y calendario; una fila por fecha y servicio. No duplica físicamente datos ni multiplica eventos.

| Campo | Origen / significado |
|---|---|
| fecha_transporte | Fecha de negocio del uso según CUR. |
| id_servicio | Identificador canónico del servicio, FK dimensión. |
| nombre_empresa | Nombre normalizado de la empresa según 2CUR. |
| linea | Código de línea informado, conserva texto. |
| amba | Indicador AMBA del origen. |
| tipo_transporte | Modo homologado en 2CUR. |
| jurisdiccion | Jurisdicción informada, NULL cuando no consta. |
| provincia | Código informado, JN no representa provincia. |
| municipio | Código informado, SD/SN no equivalen a municipios. |
| provincia_geografica | Provincia informada homologada C.A.B.A a CABA; JN y NULL son desconocidos. No implica recorrido geográfico real. |
| anio | Año calendario de la fecha de negocio. |
| mes | Mes calendario 1-12. |
| dia_semana | Día ISO de semana (lunes=1). |
| flag_fin_semana | Indicador sábado/domingo. |
| flag_feriado_nacional | Feriado nacional, excluye turísticos. |
| flag_turistico | Día turístico nacional. |
| flag_no_laborable_general | Día no laborable general. |
| flag_evento_local | Existe evento local en la fecha, no es feriado universal. |
| flag_evento_especifico | Existe evento no laborable específico, no es feriado universal. |
| tipo_dia_general | Clasificación excluyente con prioridad feriado, turístico, no laborable general, fin de semana y día de semana. No presume que toda persona trabaje. |
| flag_evento_local_aplica | TRUE si provincia informada coincide con una jurisdicción local del día, FALSE si no hay coincidencia o evento, NULL si hay evento local y provincia desconocida. |
| cantidad | Cantidad de usos/transacciones netas, no pasajeros. |
| dato_preliminar | Indicador preliminar publicado. |
| flag_revision | Caso de potencial reclasificación de jurisdicción; no implica baja. |
| motivo_revision | Motivo de revisión CUR o NULL. |
| fecha_proceso | Fecha de ingesta de la versión fuente YYYYMMDD. |
| id_lote | Lote de la versión observada; manifiesto y prelanding. |
| nro_fila | Ordinal de fila CUR/RAW, junto a id_lote. |
| hash_registro | SHA-256 canónico de cantidad, preliminar y flags/motivo; excluye metadatos de carga y PK. |
| ts_actualizacion | Instante de inserción o modificación efectiva del hecho en REF. |

### vw_tarjetas_diarias
Hecho de tarjetas por segmento y día enriquecido con calendario general; no atribuye geografía local a AMBA ni combina TOTAL con modos.

| Campo | Origen / significado |
|---|---|
| fecha_transporte | Fecha de negocio del reporte. |
| id_segmento | FK de segmento canónico. |
| amba | Indicador AMBA del origen. |
| motivo_atsf | Motivo informado del atributo social federal, nulo desconocido. |
| genero | Categoría F/M/X o NULL; X conservado sin interpretar. |
| tipo_transporte | Modo homologado, incluye TOTAL como nivel separado. |
| es_total | Marca TOTAL publicado; no sumarlo junto con modos. |
| flag_genero_no_documentado | Género no nulo fuera de F/M enumerados en diccionario. |
| anio | Año calendario de la fecha de negocio. |
| mes | Mes calendario 1-12. |
| dia_semana | Día ISO de semana (lunes=1). |
| flag_fin_semana | Indicador sábado/domingo. |
| flag_feriado_nacional | Feriado nacional, excluye turísticos. |
| flag_turistico | Día turístico nacional. |
| flag_no_laborable_general | Día no laborable general. |
| flag_evento_local | Existe evento local en la fecha, no es feriado universal. |
| flag_evento_especifico | Existe evento no laborable específico, no es feriado universal. |
| tipo_dia_general | Clasificación excluyente con prioridad feriado, turístico, no laborable general, fin de semana y día de semana. No presume que toda persona trabaje. |
| cant_trj | Tarjetas informadas por día y segmento; no pasajeros ni únicos anuales. |
| dato_preliminar | Indicador preliminar publicado. |
| flag_total_supera_modos | TOTAL publicado supera la suma de medios en grupo; revisar no corregir. |
| flag_modos_incompletos | Falta o duplicación de algún nivel del grupo. |
| fecha_proceso | Fecha de ingesta de versión YYYYMMDD. |
| id_lote | Lote fuente verificado. |
| nro_fila | Ordinal CUR/RAW para trazabilidad. |
| hash_registro | SHA-256 canónico de cantidad, preliminar y flags; excluye metadatos y PK. |
| ts_actualizacion | Instante de inserción o modificación efectiva en REF. |

## Diccionario de DM

### usos_diarios_modo_amba
Indicadores diarios de usos por modo y AMBA; segmentación calendario general sin multiplicar registros.

PK: fecha_transporte,tipo_transporte,amba.

| Campo | Tipo / restricción | Significado |
|---|---|---|
| fecha_transporte | DATE NOT NULL | Fecha de negocio. |
| tipo_transporte | VARCHAR(16) NOT NULL | Modo de transporte homologado. |
| amba | BOOLEAN NOT NULL | Indicador AMBA informado. |
| tipo_dia_general | VARCHAR(24) NOT NULL | Tipo de día general calculado en 4CON; no infiere condición laboral individual. |
| flag_feriado_nacional | BOOLEAN NOT NULL | Marca feriado nacional publicado. |
| flag_turistico | BOOLEAN NOT NULL | Marca turístico nacional. |
| flag_no_laborable_general | BOOLEAN NOT NULL | Marca no laborable general aunque coincida con feriado. |
| cantidad_usos | BIGINT NOT NULL CHECK(cantidad_usos>=0) | Suma de transacciones netas publicadas; no pasajeros. |
| cantidad_usos_preliminares | BIGINT NOT NULL CHECK(cantidad_usos_preliminares>=0) | Suma de cantidad donde dato_preliminar es TRUE. |
| cantidad_usos_revision | BIGINT NOT NULL CHECK(cantidad_usos_revision>=0) | Suma de cantidad de filas con flag_revision de potencial reclasificación. |
| cantidad_registros | BIGINT NOT NULL CHECK(cantidad_registros>0) | Filas de hecho que aportan al agregado. |
| pct_usos_preliminares | NUMERIC(7,2) CHECK(pct_usos_preliminares BETWEEN 0 AND 100) | Porcentaje sobre cantidad_usos, NULL cuando denominador cero. |
| fecha_proceso_max | VARCHAR(8) NOT NULL | Mayor fecha de ingesta de origen entre registros contribuyentes, YYYYMMDD. |

### usos_mensuales_servicio
Indicadores de usos por mes y servicio, conserva empresa, línea, modo y geografía declarada. Ranking debe separar datos preliminares y en revisión.

PK: mes_inicio,id_servicio.

| Campo | Tipo / restricción | Significado |
|---|---|---|
| mes_inicio | DATE NOT NULL | Primer día del mes de negocio. |
| id_servicio | VARCHAR(64) NOT NULL | Identificador estable de servicio de REF. |
| nombre_empresa | VARCHAR(128) NOT NULL | Empresa informada. |
| linea | VARCHAR(64) NOT NULL | Línea informada. |
| tipo_transporte | VARCHAR(16) NOT NULL | Modo homologado. |
| amba | BOOLEAN NOT NULL | Indicador AMBA. |
| jurisdiccion | VARCHAR(16) | Jurisdicción informada, puede ser NULL. |
| provincia_geografica | VARCHAR(32) | Provincia informada homologada; NULL desconocida. |
| cantidad_usos | BIGINT NOT NULL CHECK(cantidad_usos>=0) | Suma de transacciones netas publicadas; no pasajeros. |
| cantidad_usos_preliminares | BIGINT NOT NULL CHECK(cantidad_usos_preliminares>=0) | Suma de cantidad donde dato_preliminar es TRUE. |
| cantidad_usos_revision | BIGINT NOT NULL CHECK(cantidad_usos_revision>=0) | Suma de cantidad de filas con flag_revision de potencial reclasificación. |
| cantidad_registros | BIGINT NOT NULL CHECK(cantidad_registros>0) | Filas de hecho que aportan al agregado. |
| pct_usos_preliminares | NUMERIC(7,2) CHECK(pct_usos_preliminares BETWEEN 0 AND 100) | Porcentaje sobre cantidad_usos, NULL cuando denominador cero. |
| fecha_proceso_max | VARCHAR(8) NOT NULL | Mayor fecha de ingesta de origen entre registros contribuyentes, YYYYMMDD. |
| dias_con_datos | INTEGER NOT NULL CHECK(dias_con_datos>0) | Cantidad de fechas observadas para el grupo, no días calendario totales. |
| promedio_usos_dia | NUMERIC(20,2) NOT NULL | Usos acumulados divididos por días con datos; no imputa ausencias como cero. |

### usos_mensuales_jurisdiccion
Indicadores por mes, modo, AMBA y geografía informada. Identificador de grupo preserva NULL y no atribuye JN a provincia.

PK: mes_inicio,id_geografia,tipo_transporte,amba.

| Campo | Tipo / restricción | Significado |
|---|---|---|
| mes_inicio | DATE NOT NULL | Primer día del mes de negocio. |
| id_geografia | VARCHAR(64) NOT NULL | SHA-256 de jurisdicción y provincia geográfica, con NULL canónico. |
| jurisdiccion | VARCHAR(16) | Jurisdicción informada. |
| provincia_geografica | VARCHAR(32) | Provincia informada; NULL para geografía no determinada. |
| tipo_transporte | VARCHAR(16) NOT NULL | Modo homologado. |
| amba | BOOLEAN NOT NULL | Indicador AMBA. |
| cantidad_usos | BIGINT NOT NULL CHECK(cantidad_usos>=0) | Suma de transacciones netas publicadas; no pasajeros. |
| cantidad_usos_preliminares | BIGINT NOT NULL CHECK(cantidad_usos_preliminares>=0) | Suma de cantidad donde dato_preliminar es TRUE. |
| cantidad_usos_revision | BIGINT NOT NULL CHECK(cantidad_usos_revision>=0) | Suma de cantidad de filas con flag_revision de potencial reclasificación. |
| cantidad_registros | BIGINT NOT NULL CHECK(cantidad_registros>0) | Filas de hecho que aportan al agregado. |
| pct_usos_preliminares | NUMERIC(7,2) CHECK(pct_usos_preliminares BETWEEN 0 AND 100) | Porcentaje sobre cantidad_usos, NULL cuando denominador cero. |
| fecha_proceso_max | VARCHAR(8) NOT NULL | Mayor fecha de ingesta de origen entre registros contribuyentes, YYYYMMDD. |
| dias_con_datos | INTEGER NOT NULL CHECK(dias_con_datos>0) | Cantidad de fechas observadas para el grupo, no días calendario totales. |
| promedio_usos_dia | NUMERIC(20,2) NOT NULL | Usos acumulados divididos por días con datos; no imputa ausencias como cero. |

### usos_mensuales_tipo_dia
Indicadores mensuales por modo, AMBA y tipo de día general, con promedio por días efectivamente observados.

PK: mes_inicio,tipo_transporte,amba,tipo_dia_general.

| Campo | Tipo / restricción | Significado |
|---|---|---|
| mes_inicio | DATE NOT NULL | Primer día del mes de negocio. |
| tipo_transporte | VARCHAR(16) NOT NULL | Modo homologado. |
| amba | BOOLEAN NOT NULL | Indicador AMBA. |
| tipo_dia_general | VARCHAR(24) NOT NULL | Tipo de día general calculado en 4CON; no infiere condición laboral individual. |
| cantidad_usos | BIGINT NOT NULL CHECK(cantidad_usos>=0) | Suma de transacciones netas publicadas; no pasajeros. |
| cantidad_usos_preliminares | BIGINT NOT NULL CHECK(cantidad_usos_preliminares>=0) | Suma de cantidad donde dato_preliminar es TRUE. |
| cantidad_usos_revision | BIGINT NOT NULL CHECK(cantidad_usos_revision>=0) | Suma de cantidad de filas con flag_revision de potencial reclasificación. |
| cantidad_registros | BIGINT NOT NULL CHECK(cantidad_registros>0) | Filas de hecho que aportan al agregado. |
| pct_usos_preliminares | NUMERIC(7,2) CHECK(pct_usos_preliminares BETWEEN 0 AND 100) | Porcentaje sobre cantidad_usos, NULL cuando denominador cero. |
| fecha_proceso_max | VARCHAR(8) NOT NULL | Mayor fecha de ingesta de origen entre registros contribuyentes, YYYYMMDD. |
| dias_con_datos | INTEGER NOT NULL CHECK(dias_con_datos>0) | Cantidad de fechas observadas para el grupo, no días calendario totales. |
| promedio_usos_dia | NUMERIC(20,2) NOT NULL | Usos acumulados divididos por días con datos; no imputa ausencias como cero. |

### tarjetas_diarias_modo_amba
Suma de tarjetas diarias por modo, AMBA y nivel TOTAL separado. Suma de segmentos publicados; no personas ni tarjetas únicas anuales. No usar como denominador hasta validar exclusividad.

PK: fecha_transporte,tipo_transporte,amba.

| Campo | Tipo / restricción | Significado |
|---|---|---|
| fecha_transporte | DATE NOT NULL | Fecha de negocio. |
| tipo_transporte | VARCHAR(16) NOT NULL | Modo de transporte homologado. |
| amba | BOOLEAN NOT NULL | Indicador AMBA informado. |
| es_total | BOOLEAN NOT NULL CHECK(es_total=(tipo_transporte='TOTAL')) | TRUE para TOTAL publicado por fuente, no se suma con los modos. |
| tipo_dia_general | VARCHAR(24) NOT NULL | Tipo de día general calculado en 4CON; no infiere condición laboral individual. |
| tarjetas_dia_segmentadas | BIGINT NOT NULL CHECK(tarjetas_dia_segmentadas>=0) | Suma de cantidades de segmentos motivo/género del grupo y día. No equivale a personas. |
| tarjetas_dia_preliminares | BIGINT NOT NULL CHECK(tarjetas_dia_preliminares>=0) | Suma de tarjetas-día segmentadas en filas preliminares. |
| cantidad_segmentos | BIGINT NOT NULL CHECK(cantidad_segmentos>0) | Cantidad de filas/segmentos publicados del grupo. |
| segmentos_total_supera_modos | BIGINT NOT NULL CHECK(segmentos_total_supera_modos>=0) | Número de filas con flag TOTAL superior a suma modos; las flags pueden solaparse. |
| segmentos_modos_incompletos | BIGINT NOT NULL CHECK(segmentos_modos_incompletos>=0) | Filas de grupos con niveles faltantes o repetidos. |
| segmentos_genero_no_documentado | BIGINT NOT NULL CHECK(segmentos_genero_no_documentado>=0) | Filas de género no documentado X u otros no nulos. |
| fecha_proceso_max | VARCHAR(8) NOT NULL | Última fecha de ingesta entre filas, YYYYMMDD. |

## Vistas complementarias DM

### vw_demanda_vs_tarjetas_diaria
Comparación diaria de usos y tarjetas-día segmentadas al único grano común fecha/modo/AMBA. Mantiene ausencias como NULL, excluye TOTAL y no calcula tasa no validada.

| Campo | Significado |
|---|---|
| fecha_transporte | Fecha común del reporte. |
| tipo_transporte | Modo de transporte, excluye TOTAL. |
| amba | Indicador geográfico AMBA informado. |
| tipo_dia_general | Clasificación general del calendario. |
| cantidad_usos | Usos informados; NULL si no existe fila de usos. |
| tarjetas_dia_segmentadas | Suma de segmentos de tarjetas publicada; NULL si no existe fila de tarjetas. |
| pct_usos_preliminares | Porcentaje de usos preliminares; NULL si no hay cantidad positiva. |
| cantidad_usos_revision | Transacciones de filas con incidencia de clasificación. |
| tarjetas_dia_preliminares | Suma de segmentos preliminares. |
| segmentos_total_supera_modos | Filas de tarjetas en grupos con TOTAL superior a medios. |
| segmentos_modos_incompletos | Filas de grupos de tarjetas incompletos. |
| segmentos_genero_no_documentado | Filas de segmentos con género no documentado. |
| estado_cobertura | AMBAS, SOLO_USOS o SOLO_TARJETAS; ausencia no equivale a un cero observado. |

### vw_usos_variacion_diaria
Variación de usos respecto del día inmediatamente anterior del mismo modo y AMBA. Si falta el día previo o su cantidad es cero, el porcentaje es NULL.

| Campo | Significado |
|---|---|
| fecha_transporte | Fecha de negocio. |
| tipo_transporte | Modo homologado. |
| amba | Indicador AMBA. |
| tipo_dia_general | Clasificación general de calendario. |
| cantidad_usos | Cantidad de usos observada. |
| fecha_anterior_observada | Fecha de observación anterior del grupo; puede no ser consecutiva. |
| cantidad_usos_anterior | Cantidad previa solo si la fecha es el día inmediatamente anterior. |
| variacion_usos | Diferencia absoluta respecto del día inmediatamente anterior, NULL si ausente. |
| variacion_pct | Diferencia relativa porcentual, NULL si día previo ausente o cantidad cero. |
| pct_usos_preliminares | Proporción de usos preliminares del día. |
| cantidad_usos_revision | Cantidad de usos en revisión del día. |

## Reproducibilidad y operación

1. [SELECT previos y controles](../sql/validaciones/07_validacion_4con_dm.sql): primer bloque de CON antes de DDL; bloque DM después de crear CON y antes de crear/cargar DM.
2. [DDL vistas CON](../sql/011_de_sube_4con.sql) y [DDL DM](../sql/012_de_sube_datamart.sql), migraciones iniciales como propietario solo en DESA.
3. [Carga semilla](../sql/013_carga_de_sube_datamart.sql) transaccional; no modifica ni borra filas preexistentes, aborta si las diferencias no son cero. Replay probado. No usar como refresco incremental de datos modificados. Después de validar segunda versión real de REF, diseñar refresco DM transaccional por grupos afectados y reconciliar antes de publicar a producción.
4. Ejecutar controles y verificar roles. Dashboard futuro: Streamlit Community Cloud con conexión de lectura a DM; sin credenciales en repositorio. No hay app desplegada ni automatización activa aún.
