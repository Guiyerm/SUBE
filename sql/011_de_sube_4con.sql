-- DESA | Vistas de consumo, primera migración. Ejecutar una sola vez como propietario.
BEGIN;

CREATE SCHEMA IF NOT EXISTS de_sube_4con;

COMMENT ON SCHEMA de_sube_4con IS 'Capa de consumo en desarrollo: vistas enriquecidas sobre hechos refinados, sin duplicación física.';

CREATE VIEW de_sube_4con.vw_usos_diarios AS
SELECT f.fecha_transporte,f.id_servicio,s.nombre_empresa,s.linea,s.amba,s.tipo_transporte,s.jurisdiccion,s.provincia,s.municipio,CASE WHEN s.provincia IS NULL OR s.provincia='JN' THEN NULL WHEN s.provincia='C.A.B.A' THEN 'CABA' ELSE s.provincia END AS provincia_geografica,
 d.anio,d.mes,d.dia_semana,d.flag_fin_semana,d.flag_feriado_nacional,d.flag_turistico,d.flag_no_laborable_general,d.flag_evento_local,d.flag_evento_especifico,CASE WHEN d.flag_feriado_nacional THEN 'FERIADO_NACIONAL' WHEN d.flag_turistico THEN 'TURISTICO' WHEN d.flag_no_laborable_general THEN 'NO_LABORABLE_GENERAL' WHEN d.flag_fin_semana THEN 'FIN_SEMANA' ELSE 'DIA_SEMANA' END AS tipo_dia_general,
 CASE WHEN NOT d.flag_evento_local THEN FALSE WHEN (CASE WHEN s.provincia IS NULL OR s.provincia='JN' THEN NULL WHEN s.provincia='C.A.B.A' THEN 'CABA' ELSE s.provincia END) IS NULL THEN NULL ELSE EXISTS (
 SELECT 1 FROM de_sube_3ref.calendario_eventos e INNER JOIN de_sube_3ref.calendario_eventos_locales l ON e.id_lote=l.id_lote AND e.nro_fila=l.nro_fila
 WHERE e.fecha_evento=f.fecha_transporte AND l.jurisdiccion_aplica=(CASE WHEN s.provincia IS NULL OR s.provincia='JN' THEN NULL WHEN s.provincia='C.A.B.A' THEN 'CABA' ELSE s.provincia END)) END AS flag_evento_local_aplica,
 f.cantidad,f.dato_preliminar,f.flag_revision,f.motivo_revision,f.fecha_proceso,f.id_lote,f.nro_fila,f.hash_registro,f.ts_actualizacion
FROM de_sube_3ref.fct_usos_diarios f INNER JOIN de_sube_3ref.dim_servicio s ON f.id_servicio=s.id_servicio INNER JOIN de_sube_3ref.dim_fecha d ON f.fecha_transporte=d.fecha;

COMMENT ON VIEW de_sube_4con.vw_usos_diarios IS 'Hecho de usos refinado con dimensiones y calendario; una fila por fecha y servicio. No duplica físicamente datos ni multiplica eventos.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.fecha_transporte IS 'Fecha de negocio del uso según CUR.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.id_servicio IS 'Identificador canónico del servicio, FK dimensión.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.nombre_empresa IS 'Nombre normalizado de la empresa según 2CUR.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.linea IS 'Código de línea informado, conserva texto.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.amba IS 'Indicador AMBA del origen.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.tipo_transporte IS 'Modo homologado en 2CUR.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.jurisdiccion IS 'Jurisdicción informada, NULL cuando no consta.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.provincia IS 'Código informado, JN no representa provincia.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.municipio IS 'Código informado, SD/SN no equivalen a municipios.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.provincia_geografica IS 'Provincia informada homologada C.A.B.A a CABA; JN y NULL son desconocidos. No implica recorrido geográfico real.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.anio IS 'Año calendario de la fecha de negocio.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.mes IS 'Mes calendario 1-12.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.dia_semana IS 'Día ISO de semana (lunes=1).';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.flag_fin_semana IS 'Indicador sábado/domingo.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.flag_feriado_nacional IS 'Feriado nacional, excluye turísticos.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.flag_turistico IS 'Día turístico nacional.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.flag_no_laborable_general IS 'Día no laborable general.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.flag_evento_local IS 'Existe evento local en la fecha, no es feriado universal.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.flag_evento_especifico IS 'Existe evento no laborable específico, no es feriado universal.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.tipo_dia_general IS 'Clasificación excluyente con prioridad feriado, turístico, no laborable general, fin de semana y día de semana. No presume que toda persona trabaje.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.flag_evento_local_aplica IS 'TRUE si provincia informada coincide con una jurisdicción local del día, FALSE si no hay coincidencia o evento, NULL si hay evento local y provincia desconocida.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.cantidad IS 'Cantidad de usos/transacciones netas, no pasajeros.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.dato_preliminar IS 'Indicador preliminar publicado.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.flag_revision IS 'Caso de potencial reclasificación de jurisdicción; no implica baja.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.motivo_revision IS 'Motivo de revisión CUR o NULL.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.fecha_proceso IS 'Fecha de ingesta de la versión fuente YYYYMMDD.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.id_lote IS 'Lote de la versión observada; manifiesto y prelanding.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.nro_fila IS 'Ordinal de fila CUR/RAW, junto a id_lote.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.hash_registro IS 'SHA-256 canónico de cantidad, preliminar y flags/motivo; excluye metadatos de carga y PK.';

COMMENT ON COLUMN de_sube_4con.vw_usos_diarios.ts_actualizacion IS 'Instante de inserción o modificación efectiva del hecho en REF.';

CREATE VIEW de_sube_4con.vw_tarjetas_diarias AS
SELECT f.fecha_transporte,f.id_segmento,s.amba,s.motivo_atsf,s.genero,s.tipo_transporte,s.es_total,s.flag_genero_no_documentado,
 d.anio,d.mes,d.dia_semana,d.flag_fin_semana,d.flag_feriado_nacional,d.flag_turistico,d.flag_no_laborable_general,d.flag_evento_local,d.flag_evento_especifico,CASE WHEN d.flag_feriado_nacional THEN 'FERIADO_NACIONAL' WHEN d.flag_turistico THEN 'TURISTICO' WHEN d.flag_no_laborable_general THEN 'NO_LABORABLE_GENERAL' WHEN d.flag_fin_semana THEN 'FIN_SEMANA' ELSE 'DIA_SEMANA' END AS tipo_dia_general,
 f.cant_trj,f.dato_preliminar,f.flag_total_supera_modos,f.flag_modos_incompletos,f.fecha_proceso,f.id_lote,f.nro_fila,f.hash_registro,f.ts_actualizacion
FROM de_sube_3ref.fct_tarjetas_diarias f INNER JOIN de_sube_3ref.dim_segmento_tarjeta s ON f.id_segmento=s.id_segmento INNER JOIN de_sube_3ref.dim_fecha d ON f.fecha_transporte=d.fecha;

COMMENT ON VIEW de_sube_4con.vw_tarjetas_diarias IS 'Hecho de tarjetas por segmento y día enriquecido con calendario general; no atribuye geografía local a AMBA ni combina TOTAL con modos.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.fecha_transporte IS 'Fecha de negocio del reporte.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.id_segmento IS 'FK de segmento canónico.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.amba IS 'Indicador AMBA del origen.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.motivo_atsf IS 'Motivo informado del atributo social federal, nulo desconocido.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.genero IS 'Categoría F/M/X o NULL; X conservado sin interpretar.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.tipo_transporte IS 'Modo homologado, incluye TOTAL como nivel separado.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.es_total IS 'Marca TOTAL publicado; no sumarlo junto con modos.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.flag_genero_no_documentado IS 'Género no nulo fuera de F/M enumerados en diccionario.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.anio IS 'Año calendario de la fecha de negocio.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.mes IS 'Mes calendario 1-12.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.dia_semana IS 'Día ISO de semana (lunes=1).';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.flag_fin_semana IS 'Indicador sábado/domingo.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.flag_feriado_nacional IS 'Feriado nacional, excluye turísticos.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.flag_turistico IS 'Día turístico nacional.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.flag_no_laborable_general IS 'Día no laborable general.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.flag_evento_local IS 'Existe evento local en la fecha, no es feriado universal.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.flag_evento_especifico IS 'Existe evento no laborable específico, no es feriado universal.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.tipo_dia_general IS 'Clasificación excluyente con prioridad feriado, turístico, no laborable general, fin de semana y día de semana. No presume que toda persona trabaje.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.cant_trj IS 'Tarjetas informadas por día y segmento; no pasajeros ni únicos anuales.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.dato_preliminar IS 'Indicador preliminar publicado.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.flag_total_supera_modos IS 'TOTAL publicado supera la suma de medios en grupo; revisar no corregir.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.flag_modos_incompletos IS 'Falta o duplicación de algún nivel del grupo.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.fecha_proceso IS 'Fecha de ingesta de versión YYYYMMDD.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.id_lote IS 'Lote fuente verificado.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.nro_fila IS 'Ordinal CUR/RAW para trazabilidad.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.hash_registro IS 'SHA-256 canónico de cantidad, preliminar y flags; excluye metadatos y PK.';

COMMENT ON COLUMN de_sube_4con.vw_tarjetas_diarias.ts_actualizacion IS 'Instante de inserción o modificación efectiva en REF.';

GRANT USAGE ON SCHEMA de_sube_4con TO sube_etl;

GRANT SELECT ON ALL TABLES IN SCHEMA de_sube_4con TO sube_etl;

COMMIT;
