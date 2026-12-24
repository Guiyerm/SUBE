-- DESA | Consultas autónomas, ejecutar antes y después de la carga

-- Control 1
SELECT count(*) AS filas,count(*) FILTER (WHERE NOT pg_input_is_valid(dia_transporte,'date') OR dia_transporte !~ '^\d{4}-\d{2}-\d{2}$' OR NOT pg_input_is_valid(cant_trj,'bigint') OR cant_trj !~ '^[0-9]+$'
 OR amba NOT IN ('SI','NO') OR dato_preliminar NOT IN ('SI','NO') OR tipo_transporte NOT IN ('COLECTIVO','LANCHA','TREN','SUBTE','TOTAL')
 OR length(motivo_atsf)>64 OR length(genero)>1 OR fecha_proceso !~ '^[0-9]{8}$'
 OR NOT pg_input_is_valid(id_lote,'uuid') OR NOT pg_input_is_valid(nro_fila,'bigint') OR nro_fila !~ '^[0-9]+$') AS invalidos
FROM de_sube_1raw.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb';

-- Control 2
SELECT count(*) AS filas,
count(*) FILTER (WHERE NOT pg_input_is_valid(fecha_evento,'date') OR fecha_evento !~ '^\d{4}-\d{2}-\d{2}$'
 OR NOT pg_input_is_valid(fecha_actualizacion_fuente,'timestamptz') OR NOT pg_input_is_valid(anio_fuente,'smallint')
 OR anio_fuente !~ '^[0-9]{4}$' OR NOT pg_input_is_valid(json_evento,'jsonb')
 OR tipo_evento NOT IN ('inamovible','trasladable','no_laborable','turistico','especial') OR nombre_evento=''
 OR length(nombre_evento)>256 OR length(descripcion_evento)>128 OR length(ubicacion_nombre)>64 OR length(ubicacion_tipo)>32
 OR fecha_proceso !~ '^[0-9]{8}$' OR NOT pg_input_is_valid(id_lote,'uuid') OR NOT pg_input_is_valid(nro_fila,'bigint') OR nro_fila !~ '^[0-9]+$') AS invalidos,
 max(length(nombre_evento)) AS nombre_max,max(length(descripcion_evento)) AS descripcion_max,
 max(length(ubicacion_nombre)) AS lugar_max,max(length(ubicacion_tipo)) AS tipo_lugar_max
FROM de_sube_1raw.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3';

-- Control 3
SELECT count(*) AS filas,count(DISTINCT (fecha_transporte,amba,motivo_atsf,genero,tipo_transporte)) AS pk_candidata,
sum(cant_trj) FILTER (WHERE es_total) AS total_tarjetas_dia,
count(*) FILTER (WHERE es_total) AS filas_total,count(*) FILTER (WHERE flag_total_supera_modos) AS filas_revision_total,
count(*) FILTER (WHERE flag_total_supera_modos AND es_total) AS grupos_revision_total,
count(*) FILTER (WHERE flag_modos_incompletos) AS filas_modos_incompletos,
count(*) FILTER (WHERE flag_genero_no_documentado) AS genero_revision,
count(*) FILTER (WHERE dato_preliminar) AS preliminares,
count(*) FILTER (WHERE genero IS NULL) AS genero_nulo,count(*) FILTER (WHERE motivo_atsf IS NULL) AS motivo_nulo
FROM (WITH tipificado AS (
 SELECT dia_transporte::date AS fecha_transporte,amba='SI' AS amba,
 nullif(upper(btrim(normalize(motivo_atsf,NFC))),'') AS motivo_atsf,
 nullif(upper(btrim(genero)),'') AS genero,
 CASE tipo_transporte WHEN 'LANCHA' THEN 'LANCHAS' ELSE tipo_transporte END AS tipo_transporte,
 cant_trj::bigint AS cant_trj,dato_preliminar='SI' AS dato_preliminar,
 fecha_proceso,id_lote::uuid AS id_lote,nro_fila::bigint AS nro_fila
 FROM de_sube_1raw.transporte_sube_tarjetas
 WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb'
), control AS (
 SELECT t.*,
    sum(cant_trj) FILTER (WHERE tipo_transporte='TOTAL') OVER agrupacion AS total_publicado,
    sum(cant_trj) FILTER (WHERE tipo_transporte<>'TOTAL') OVER agrupacion AS suma_modos,
    count(*) FILTER (WHERE tipo_transporte='TOTAL') OVER agrupacion = 1
      AND count(*) FILTER (WHERE tipo_transporte='COLECTIVO') OVER agrupacion = 1
      AND count(*) FILTER (WHERE tipo_transporte='LANCHAS') OVER agrupacion = 1
      AND count(*) FILTER (WHERE tipo_transporte='SUBTE') OVER agrupacion = 1
      AND count(*) FILTER (WHERE tipo_transporte='TREN') OVER agrupacion = 1 AS modos_completos
 FROM tipificado t
 WINDOW agrupacion AS (PARTITION BY fecha_transporte,amba,motivo_atsf,genero)
)
SELECT fecha_transporte,amba,motivo_atsf,genero,tipo_transporte,cant_trj,dato_preliminar,
 fecha_proceso,id_lote,nro_fila,
 tipo_transporte='TOTAL' AS es_total,
 coalesce(modos_completos AND total_publicado>suma_modos,false) AS flag_total_supera_modos,
 NOT modos_completos AS flag_modos_incompletos,
 coalesce(genero NOT IN ('F','M'),false) AS flag_genero_no_documentado
FROM control) t;

-- Control 4
SELECT count(*) AS eventos,count(DISTINCT fecha_evento) AS fechas_distintas,
count(*) FILTER (WHERE flag_fuera_anio) AS fuera_anio,
count(*) FILTER (WHERE alcance='LOCAL') AS locales,
sum(cardinality(jurisdicciones_aplica)) AS jurisdicciones_locales,
count(*) FILTER (WHERE alcance='REVISAR') AS revisar,
count(*) FILTER (WHERE alcance='ESPECIFICO') AS especificos,
count(*) FILTER (WHERE alcance='GENERAL') AS general_no_laborable,
count(*) FILTER (WHERE alcance='NACIONAL' AND tipo_evento IN ('INAMOVIBLE','TRASLADABLE') AND NOT flag_fuera_anio) AS feriados_nacionales_2026
FROM (WITH tipificado AS (
 SELECT fecha_evento::date AS fecha_evento,btrim(regexp_replace(normalize(nombre_evento,NFC),'[[:space:]]+',' ','g')) AS nombre_evento,
 nullif(btrim(descripcion_evento),'') AS descripcion_evento,upper(tipo_evento) AS tipo_evento,
 ubicacion_nombre,ubicacion_tipo,fecha_actualizacion_fuente::timestamptz AS fecha_actualizacion_fuente,anio_fuente::smallint AS anio_fuente,
 json_evento::jsonb AS json_evento,fecha_proceso,id_lote::uuid AS id_lote,nro_fila::bigint AS nro_fila
 FROM de_sube_1raw.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3'
)
SELECT fecha_evento,nombre_evento,descripcion_evento,tipo_evento,ubicacion_nombre,ubicacion_tipo,
 fecha_actualizacion_fuente,anio_fuente,json_evento,fecha_proceso,id_lote,nro_fila,
 CASE WHEN tipo_evento IN ('INAMOVIBLE','TRASLADABLE','TURISTICO') THEN 'NACIONAL'
      WHEN tipo_evento='NO_LABORABLE' AND nombre_evento='Jueves Santo Festividad Cristiana' THEN 'GENERAL'
      WHEN tipo_evento='NO_LABORABLE' AND nombre_evento ~ '\([abc]\)$' THEN 'ESPECIFICO'
      WHEN tipo_evento='ESPECIAL' AND fecha_evento IN (DATE '2026-11-10',DATE '2026-11-11') AND nombre_evento LIKE 'Visita de Su Santidad el Papa León XIV feriado en%' THEN 'LOCAL'
      ELSE 'REVISAR' END AS alcance,
 CASE WHEN tipo_evento='ESPECIAL' AND fecha_evento=DATE '2026-11-10' AND nombre_evento LIKE 'Visita de Su Santidad el Papa León XIV feriado en%' THEN ARRAY['CORDOBA','CABA']
      WHEN tipo_evento='ESPECIAL' AND fecha_evento=DATE '2026-11-11' AND nombre_evento LIKE 'Visita de Su Santidad el Papa León XIV feriado en%' THEN ARRAY['BUENOS AIRES']
      ELSE NULL::text[] END AS jurisdicciones_aplica,
 extract(year FROM fecha_evento)<>anio_fuente AS flag_fuera_anio
FROM tipificado) t;

-- Control 5
WITH esperado AS (WITH tipificado AS (
 SELECT dia_transporte::date AS fecha_transporte,amba='SI' AS amba,
 nullif(upper(btrim(normalize(motivo_atsf,NFC))),'') AS motivo_atsf,
 nullif(upper(btrim(genero)),'') AS genero,
 CASE tipo_transporte WHEN 'LANCHA' THEN 'LANCHAS' ELSE tipo_transporte END AS tipo_transporte,
 cant_trj::bigint AS cant_trj,dato_preliminar='SI' AS dato_preliminar,
 fecha_proceso,id_lote::uuid AS id_lote,nro_fila::bigint AS nro_fila
 FROM de_sube_1raw.transporte_sube_tarjetas
 WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb'
), control AS (
 SELECT t.*,
    sum(cant_trj) FILTER (WHERE tipo_transporte='TOTAL') OVER agrupacion AS total_publicado,
    sum(cant_trj) FILTER (WHERE tipo_transporte<>'TOTAL') OVER agrupacion AS suma_modos,
    count(*) FILTER (WHERE tipo_transporte='TOTAL') OVER agrupacion = 1
      AND count(*) FILTER (WHERE tipo_transporte='COLECTIVO') OVER agrupacion = 1
      AND count(*) FILTER (WHERE tipo_transporte='LANCHAS') OVER agrupacion = 1
      AND count(*) FILTER (WHERE tipo_transporte='SUBTE') OVER agrupacion = 1
      AND count(*) FILTER (WHERE tipo_transporte='TREN') OVER agrupacion = 1 AS modos_completos
 FROM tipificado t
 WINDOW agrupacion AS (PARTITION BY fecha_transporte,amba,motivo_atsf,genero)
)
SELECT fecha_transporte,amba,motivo_atsf,genero,tipo_transporte,cant_trj,dato_preliminar,
 fecha_proceso,id_lote,nro_fila,
 tipo_transporte='TOTAL' AS es_total,
 coalesce(modos_completos AND total_publicado>suma_modos,false) AS flag_total_supera_modos,
 NOT modos_completos AS flag_modos_incompletos,
 coalesce(genero NOT IN ('F','M'),false) AS flag_genero_no_documentado
FROM control), cargado AS (SELECT fecha_transporte,amba,motivo_atsf,genero,tipo_transporte,cant_trj,dato_preliminar,fecha_proceso,id_lote,nro_fila,es_total,flag_total_supera_modos,flag_modos_incompletos,flag_genero_no_documentado FROM de_sube_2cur.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb'::uuid)
SELECT count(*) FILTER (WHERE e.id_lote IS NULL) AS sin_raw,
count(*) FILTER (WHERE c.id_lote IS NULL) AS sin_cur,
count(*) FILTER (WHERE e.id_lote IS NOT NULL AND c.id_lote IS NOT NULL AND ROW(e.fecha_transporte,e.amba,e.motivo_atsf,e.genero,e.tipo_transporte,e.cant_trj,e.dato_preliminar,e.fecha_proceso,e.id_lote,e.nro_fila,e.es_total,e.flag_total_supera_modos,e.flag_modos_incompletos,e.flag_genero_no_documentado) IS DISTINCT FROM ROW(c.fecha_transporte,c.amba,c.motivo_atsf,c.genero,c.tipo_transporte,c.cant_trj,c.dato_preliminar,c.fecha_proceso,c.id_lote,c.nro_fila,c.es_total,c.flag_total_supera_modos,c.flag_modos_incompletos,c.flag_genero_no_documentado)) AS diferencias
FROM esperado e FULL JOIN cargado c ON e.id_lote=c.id_lote AND e.nro_fila=c.nro_fila;

-- Control 6
WITH esperado AS (WITH tipificado AS (
 SELECT fecha_evento::date AS fecha_evento,btrim(regexp_replace(normalize(nombre_evento,NFC),'[[:space:]]+',' ','g')) AS nombre_evento,
 nullif(btrim(descripcion_evento),'') AS descripcion_evento,upper(tipo_evento) AS tipo_evento,
 ubicacion_nombre,ubicacion_tipo,fecha_actualizacion_fuente::timestamptz AS fecha_actualizacion_fuente,anio_fuente::smallint AS anio_fuente,
 json_evento::jsonb AS json_evento,fecha_proceso,id_lote::uuid AS id_lote,nro_fila::bigint AS nro_fila
 FROM de_sube_1raw.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3'
)
SELECT fecha_evento,nombre_evento,descripcion_evento,tipo_evento,ubicacion_nombre,ubicacion_tipo,
 fecha_actualizacion_fuente,anio_fuente,json_evento,fecha_proceso,id_lote,nro_fila,
 CASE WHEN tipo_evento IN ('INAMOVIBLE','TRASLADABLE','TURISTICO') THEN 'NACIONAL'
      WHEN tipo_evento='NO_LABORABLE' AND nombre_evento='Jueves Santo Festividad Cristiana' THEN 'GENERAL'
      WHEN tipo_evento='NO_LABORABLE' AND nombre_evento ~ '\([abc]\)$' THEN 'ESPECIFICO'
      WHEN tipo_evento='ESPECIAL' AND fecha_evento IN (DATE '2026-11-10',DATE '2026-11-11') AND nombre_evento LIKE 'Visita de Su Santidad el Papa León XIV feriado en%' THEN 'LOCAL'
      ELSE 'REVISAR' END AS alcance,
 CASE WHEN tipo_evento='ESPECIAL' AND fecha_evento=DATE '2026-11-10' AND nombre_evento LIKE 'Visita de Su Santidad el Papa León XIV feriado en%' THEN ARRAY['CORDOBA','CABA']
      WHEN tipo_evento='ESPECIAL' AND fecha_evento=DATE '2026-11-11' AND nombre_evento LIKE 'Visita de Su Santidad el Papa León XIV feriado en%' THEN ARRAY['BUENOS AIRES']
      ELSE NULL::text[] END AS jurisdicciones_aplica,
 extract(year FROM fecha_evento)<>anio_fuente AS flag_fuera_anio
FROM tipificado), cargado AS (SELECT fecha_evento,nombre_evento,descripcion_evento,tipo_evento,ubicacion_nombre,ubicacion_tipo,fecha_actualizacion_fuente,anio_fuente,json_evento,fecha_proceso,id_lote,nro_fila,alcance,jurisdicciones_aplica,flag_fuera_anio FROM de_sube_2cur.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3'::uuid)
SELECT count(*) FILTER (WHERE e.id_lote IS NULL) AS sin_raw,
count(*) FILTER (WHERE c.id_lote IS NULL) AS sin_cur,
count(*) FILTER (WHERE e.id_lote IS NOT NULL AND c.id_lote IS NOT NULL AND ROW(e.fecha_evento,e.nombre_evento,e.descripcion_evento,e.tipo_evento,e.ubicacion_nombre,e.ubicacion_tipo,e.fecha_actualizacion_fuente,e.anio_fuente,e.json_evento,e.fecha_proceso,e.id_lote,e.nro_fila,e.alcance,e.jurisdicciones_aplica,e.flag_fuera_anio) IS DISTINCT FROM ROW(c.fecha_evento,c.nombre_evento,c.descripcion_evento,c.tipo_evento,c.ubicacion_nombre,c.ubicacion_tipo,c.fecha_actualizacion_fuente,c.anio_fuente,c.json_evento,c.fecha_proceso,c.id_lote,c.nro_fila,c.alcance,c.jurisdicciones_aplica,c.flag_fuera_anio)) AS diferencias
FROM esperado e FULL JOIN cargado c ON e.id_lote=c.id_lote AND e.nro_fila=c.nro_fila;

-- Control 7
SELECT count(*) AS filas,count(*) FILTER (WHERE es_total) AS filas_total,sum(cant_trj) FILTER (WHERE es_total) AS total_tarjetas_dia,
count(*) FILTER (WHERE flag_total_supera_modos) AS revision_total,count(*) FILTER (WHERE flag_total_supera_modos AND es_total) AS grupos_en_revision,
count(*) FILTER (WHERE flag_modos_incompletos) AS modos_incompletos,count(*) FILTER (WHERE flag_genero_no_documentado) AS genero_no_documentado,count(*) FILTER (WHERE dato_preliminar) AS preliminares
FROM de_sube_2cur.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb'::uuid;

-- Control 8
SELECT count(*) AS eventos,count(*) FILTER (WHERE flag_fuera_anio) AS fuera_anio,count(*) FILTER (WHERE alcance='LOCAL') AS locales,count(*) FILTER (WHERE alcance='ESPECIFICO') AS especificos,
count(*) FILTER (WHERE alcance='REVISAR') AS revisar,count(*) FILTER (WHERE alcance='NACIONAL' AND tipo_evento IN ('INAMOVIBLE','TRASLADABLE') AND NOT flag_fuera_anio) AS feriados_nacionales_2026
FROM de_sube_2cur.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3'::uuid;

-- Control 9
SELECT attrelid::regclass::text AS tabla,count(*) AS columnas,count(*) FILTER (WHERE col_description(attrelid,attnum) IS NOT NULL) AS documentadas FROM pg_attribute WHERE attrelid IN ('de_sube_2cur.transporte_sube_tarjetas'::regclass,'de_sube_2cur.calendario_feriados'::regclass) AND attnum>0 AND NOT attisdropped GROUP BY attrelid ORDER BY tabla;

-- Control 10
SELECT pg_size_pretty(pg_database_size(current_database())) AS base,pg_size_pretty(pg_total_relation_size('de_sube_2cur.transporte_sube_tarjetas')) AS tarjetas_cur,pg_size_pretty(pg_total_relation_size('de_sube_2cur.calendario_feriados')) AS calendario_cur;
