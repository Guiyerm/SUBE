-- DESA | Transformación y carga de las dos fuentes por lote
BEGIN;

DO $$ DECLARE calidad record; BEGIN SELECT filas,invalidos INTO calidad FROM (SELECT count(*) AS filas,count(*) FILTER (WHERE NOT pg_input_is_valid(dia_transporte,'date') OR dia_transporte !~ '^\d{4}-\d{2}-\d{2}$' OR NOT pg_input_is_valid(cant_trj,'bigint') OR cant_trj !~ '^[0-9]+$'
 OR amba NOT IN ('SI','NO') OR dato_preliminar NOT IN ('SI','NO') OR tipo_transporte NOT IN ('COLECTIVO','LANCHA','TREN','SUBTE','TOTAL')
 OR length(motivo_atsf)>64 OR length(genero)>1 OR fecha_proceso !~ '^[0-9]{8}$'
 OR NOT pg_input_is_valid(id_lote,'uuid') OR NOT pg_input_is_valid(nro_fila,'bigint') OR nro_fila !~ '^[0-9]+$') AS invalidos
FROM de_sube_1raw.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb') control; IF calidad.filas=0 OR calidad.invalidos<>0 THEN RAISE EXCEPTION 'Lote vacío o inválido: %',row_to_json(calidad); END IF; END $$;

WITH insertados AS (INSERT INTO de_sube_2cur.transporte_sube_tarjetas (fecha_transporte,amba,motivo_atsf,genero,tipo_transporte,cant_trj,dato_preliminar,fecha_proceso,id_lote,nro_fila,es_total,flag_total_supera_modos,flag_modos_incompletos,flag_genero_no_documentado) WITH tipificado AS (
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
FROM control ON CONFLICT (id_lote,nro_fila) DO NOTHING RETURNING 1) SELECT count(*) AS filas_insertadas FROM insertados;

DO $$ DECLARE calidad record; BEGIN SELECT filas,invalidos INTO calidad FROM (SELECT count(*) AS filas,
count(*) FILTER (WHERE NOT pg_input_is_valid(fecha_evento,'date') OR fecha_evento !~ '^\d{4}-\d{2}-\d{2}$'
 OR NOT pg_input_is_valid(fecha_actualizacion_fuente,'timestamptz') OR NOT pg_input_is_valid(anio_fuente,'smallint')
 OR anio_fuente !~ '^[0-9]{4}$' OR NOT pg_input_is_valid(json_evento,'jsonb')
 OR tipo_evento NOT IN ('inamovible','trasladable','no_laborable','turistico','especial') OR nombre_evento=''
 OR length(nombre_evento)>256 OR length(descripcion_evento)>128 OR length(ubicacion_nombre)>64 OR length(ubicacion_tipo)>32
 OR fecha_proceso !~ '^[0-9]{8}$' OR NOT pg_input_is_valid(id_lote,'uuid') OR NOT pg_input_is_valid(nro_fila,'bigint') OR nro_fila !~ '^[0-9]+$') AS invalidos,
 max(length(nombre_evento)) AS nombre_max,max(length(descripcion_evento)) AS descripcion_max,
 max(length(ubicacion_nombre)) AS lugar_max,max(length(ubicacion_tipo)) AS tipo_lugar_max
FROM de_sube_1raw.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3') control; IF calidad.filas=0 OR calidad.invalidos<>0 THEN RAISE EXCEPTION 'Lote vacío o inválido: %',row_to_json(calidad); END IF; END $$;

WITH insertados AS (INSERT INTO de_sube_2cur.calendario_feriados (fecha_evento,nombre_evento,descripcion_evento,tipo_evento,ubicacion_nombre,ubicacion_tipo,fecha_actualizacion_fuente,anio_fuente,json_evento,fecha_proceso,id_lote,nro_fila,alcance,jurisdicciones_aplica,flag_fuera_anio) WITH tipificado AS (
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
FROM tipificado ON CONFLICT (id_lote,nro_fila) DO NOTHING RETURNING 1) SELECT count(*) AS filas_insertadas FROM insertados;

COMMIT;
