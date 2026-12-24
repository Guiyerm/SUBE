-- DESA | Carga inicial exacta (tres lotes verificados). No usar como actualización de versiones.
-- No elimina datos ni sobrescribe versiones. Si hay diferencias, revierte toda la transacción.
BEGIN;

DO $$
DECLARE n bigint;
BEGIN
 IF current_database() <> 'sube' THEN RAISE EXCEPTION 'Base incorrecta'; END IF;
 IF NOT EXISTS (SELECT 1 FROM ctl.control_archivos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' AND estado='VERIFICADO' AND nombre_archivo='dat-ab-usos-2026.csv' AND cantidad_registros=592401) 
 OR NOT EXISTS (SELECT 1 FROM ctl.control_archivos WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb' AND estado='VERIFICADO' AND nombre_archivo='dat-ab-usuarios-2026.csv' AND cantidad_registros=84120)
 OR NOT EXISTS (SELECT 1 FROM ctl.control_archivos_calendario WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3' AND estado='VERIFICADO' AND cantidad_registros=35) THEN RAISE EXCEPTION 'Lotes semilla no verificados'; END IF;
 SELECT count(*) INTO n FROM (WITH fechas AS (SELECT fecha::date AS fecha FROM generate_series(TIMESTAMP '2026-01-01',TIMESTAMP '2027-01-01',interval '1 day') fecha), eventos AS (
SELECT fecha_evento, count(*)::integer cantidad_eventos, bool_or(alcance='NACIONAL' AND tipo_evento IN ('INAMOVIBLE','TRASLADABLE')) flag_feriado_nacional, bool_or(alcance='NACIONAL' AND tipo_evento='TURISTICO') flag_turistico, bool_or(alcance='GENERAL') flag_no_laborable_general, bool_or(alcance='LOCAL') flag_evento_local, bool_or(alcance='ESPECIFICO') flag_evento_especifico
FROM de_sube_2cur.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3' GROUP BY fecha_evento)
SELECT f.fecha,extract(year FROM f.fecha)::smallint anio,extract(month FROM f.fecha)::smallint mes,extract(day FROM f.fecha)::smallint dia,extract(isodow FROM f.fecha)::smallint dia_semana, extract(isodow FROM f.fecha) IN (6,7) flag_fin_semana,coalesce(e.flag_feriado_nacional,false) flag_feriado_nacional,coalesce(e.flag_turistico,false) flag_turistico,coalesce(e.flag_no_laborable_general,false) flag_no_laborable_general,coalesce(e.flag_evento_local,false) flag_evento_local,coalesce(e.flag_evento_especifico,false) flag_evento_especifico,coalesce(e.cantidad_eventos,0) cantidad_eventos,'874311d7-ceeb-4d9e-8286-e648aad357e3'::uuid id_lote_calendario
FROM fechas f LEFT JOIN eventos e ON f.fecha=e.fecha_evento) e;
 IF n <> 366 THEN RAISE EXCEPTION 'Conteo inesperado dim_fecha: %',n; END IF;
 IF EXISTS (SELECT 1 FROM (WITH fechas AS (SELECT fecha::date AS fecha FROM generate_series(TIMESTAMP '2026-01-01',TIMESTAMP '2027-01-01',interval '1 day') fecha), eventos AS (
SELECT fecha_evento, count(*)::integer cantidad_eventos, bool_or(alcance='NACIONAL' AND tipo_evento IN ('INAMOVIBLE','TRASLADABLE')) flag_feriado_nacional, bool_or(alcance='NACIONAL' AND tipo_evento='TURISTICO') flag_turistico, bool_or(alcance='GENERAL') flag_no_laborable_general, bool_or(alcance='LOCAL') flag_evento_local, bool_or(alcance='ESPECIFICO') flag_evento_especifico
FROM de_sube_2cur.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3' GROUP BY fecha_evento)
SELECT f.fecha,extract(year FROM f.fecha)::smallint anio,extract(month FROM f.fecha)::smallint mes,extract(day FROM f.fecha)::smallint dia,extract(isodow FROM f.fecha)::smallint dia_semana, extract(isodow FROM f.fecha) IN (6,7) flag_fin_semana,coalesce(e.flag_feriado_nacional,false) flag_feriado_nacional,coalesce(e.flag_turistico,false) flag_turistico,coalesce(e.flag_no_laborable_general,false) flag_no_laborable_general,coalesce(e.flag_evento_local,false) flag_evento_local,coalesce(e.flag_evento_especifico,false) flag_evento_especifico,coalesce(e.cantidad_eventos,0) cantidad_eventos,'874311d7-ceeb-4d9e-8286-e648aad357e3'::uuid id_lote_calendario
FROM fechas f LEFT JOIN eventos e ON f.fecha=e.fecha_evento) e GROUP BY fecha HAVING count(*)>1) THEN RAISE EXCEPTION 'Clave duplicada dim_fecha'; END IF;
 SELECT count(*) INTO n FROM (SELECT id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio,min(fecha_transporte) AS fecha_primera_observacion FROM de_sube_2cur.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' GROUP BY id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio) e;
 IF n <> 2492 THEN RAISE EXCEPTION 'Conteo inesperado dim_servicio: %',n; END IF;
 IF EXISTS (SELECT 1 FROM (SELECT id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio,min(fecha_transporte) AS fecha_primera_observacion FROM de_sube_2cur.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' GROUP BY id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio) e GROUP BY id_servicio HAVING count(*)>1) THEN RAISE EXCEPTION 'Clave duplicada dim_servicio'; END IF;
 SELECT count(*) INTO n FROM (SELECT encode(sha256(convert_to(jsonb_build_array(amba,motivo_atsf,genero,tipo_transporte)::text,'UTF8')),'hex') id_segmento,amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado FROM de_sube_2cur.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb' GROUP BY amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado) e;
 IF n <> 250 THEN RAISE EXCEPTION 'Conteo inesperado dim_segmento_tarjeta: %',n; END IF;
 IF EXISTS (SELECT 1 FROM (SELECT encode(sha256(convert_to(jsonb_build_array(amba,motivo_atsf,genero,tipo_transporte)::text,'UTF8')),'hex') id_segmento,amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado FROM de_sube_2cur.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb' GROUP BY amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado) e GROUP BY id_segmento HAVING count(*)>1) THEN RAISE EXCEPTION 'Clave duplicada dim_segmento_tarjeta'; END IF;
 SELECT count(*) INTO n FROM (SELECT id_lote,nro_fila,fecha_evento,nombre_evento,tipo_evento,alcance,jurisdicciones_aplica,fecha_actualizacion_fuente,fecha_proceso,flag_fuera_anio FROM de_sube_2cur.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3') e;
 IF n <> 35 THEN RAISE EXCEPTION 'Conteo inesperado calendario_eventos: %',n; END IF;
 IF EXISTS (SELECT 1 FROM (SELECT id_lote,nro_fila,fecha_evento,nombre_evento,tipo_evento,alcance,jurisdicciones_aplica,fecha_actualizacion_fuente,fecha_proceso,flag_fuera_anio FROM de_sube_2cur.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3') e GROUP BY id_lote,nro_fila HAVING count(*)>1) THEN RAISE EXCEPTION 'Clave duplicada calendario_eventos'; END IF;
 SELECT count(*) INTO n FROM (SELECT c.id_lote,c.nro_fila,j.jurisdiccion_aplica FROM de_sube_2cur.calendario_feriados c CROSS JOIN LATERAL unnest(c.jurisdicciones_aplica) j(jurisdiccion_aplica) WHERE c.id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3' AND c.alcance='LOCAL') e;
 IF n <> 3 THEN RAISE EXCEPTION 'Conteo inesperado calendario_eventos_locales: %',n; END IF;
 IF EXISTS (SELECT 1 FROM (SELECT c.id_lote,c.nro_fila,j.jurisdiccion_aplica FROM de_sube_2cur.calendario_feriados c CROSS JOIN LATERAL unnest(c.jurisdicciones_aplica) j(jurisdiccion_aplica) WHERE c.id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3' AND c.alcance='LOCAL') e GROUP BY id_lote,nro_fila,jurisdiccion_aplica HAVING count(*)>1) THEN RAISE EXCEPTION 'Clave duplicada calendario_eventos_locales'; END IF;
 SELECT count(*) INTO n FROM (SELECT fecha_transporte,id_servicio,cantidad,dato_preliminar,flag_revision,motivo_revision,fecha_proceso,id_lote,nro_fila,encode(sha256(convert_to(jsonb_build_array(cantidad,dato_preliminar,flag_revision,motivo_revision)::text,'UTF8')),'hex') hash_registro FROM de_sube_2cur.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1') e;
 IF n <> 592401 THEN RAISE EXCEPTION 'Conteo inesperado fct_usos_diarios: %',n; END IF;
 IF EXISTS (SELECT 1 FROM (SELECT fecha_transporte,id_servicio,cantidad,dato_preliminar,flag_revision,motivo_revision,fecha_proceso,id_lote,nro_fila,encode(sha256(convert_to(jsonb_build_array(cantidad,dato_preliminar,flag_revision,motivo_revision)::text,'UTF8')),'hex') hash_registro FROM de_sube_2cur.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1') e GROUP BY fecha_transporte,id_servicio HAVING count(*)>1) THEN RAISE EXCEPTION 'Clave duplicada fct_usos_diarios'; END IF;
 SELECT count(*) INTO n FROM (SELECT fecha_transporte,encode(sha256(convert_to(jsonb_build_array(amba,motivo_atsf,genero,tipo_transporte)::text,'UTF8')),'hex') id_segmento,cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos,fecha_proceso,id_lote,nro_fila,encode(sha256(convert_to(jsonb_build_array(cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos)::text,'UTF8')),'hex') hash_registro FROM de_sube_2cur.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb') e;
 IF n <> 84120 THEN RAISE EXCEPTION 'Conteo inesperado fct_tarjetas_diarias: %',n; END IF;
 IF EXISTS (SELECT 1 FROM (SELECT fecha_transporte,encode(sha256(convert_to(jsonb_build_array(amba,motivo_atsf,genero,tipo_transporte)::text,'UTF8')),'hex') id_segmento,cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos,fecha_proceso,id_lote,nro_fila,encode(sha256(convert_to(jsonb_build_array(cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos)::text,'UTF8')),'hex') hash_registro FROM de_sube_2cur.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb') e GROUP BY fecha_transporte,id_segmento HAVING count(*)>1) THEN RAISE EXCEPTION 'Clave duplicada fct_tarjetas_diarias'; END IF;
END $$;

WITH insertados AS (
INSERT INTO de_sube_3ref.dim_fecha (fecha,anio,mes,dia,dia_semana,flag_fin_semana,flag_feriado_nacional,flag_turistico,flag_no_laborable_general,flag_evento_local,flag_evento_especifico,cantidad_eventos,id_lote_calendario)
WITH fechas AS (SELECT fecha::date AS fecha FROM generate_series(TIMESTAMP '2026-01-01',TIMESTAMP '2027-01-01',interval '1 day') fecha), eventos AS (
SELECT fecha_evento, count(*)::integer cantidad_eventos, bool_or(alcance='NACIONAL' AND tipo_evento IN ('INAMOVIBLE','TRASLADABLE')) flag_feriado_nacional, bool_or(alcance='NACIONAL' AND tipo_evento='TURISTICO') flag_turistico, bool_or(alcance='GENERAL') flag_no_laborable_general, bool_or(alcance='LOCAL') flag_evento_local, bool_or(alcance='ESPECIFICO') flag_evento_especifico
FROM de_sube_2cur.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3' GROUP BY fecha_evento)
SELECT f.fecha,extract(year FROM f.fecha)::smallint anio,extract(month FROM f.fecha)::smallint mes,extract(day FROM f.fecha)::smallint dia,extract(isodow FROM f.fecha)::smallint dia_semana, extract(isodow FROM f.fecha) IN (6,7) flag_fin_semana,coalesce(e.flag_feriado_nacional,false) flag_feriado_nacional,coalesce(e.flag_turistico,false) flag_turistico,coalesce(e.flag_no_laborable_general,false) flag_no_laborable_general,coalesce(e.flag_evento_local,false) flag_evento_local,coalesce(e.flag_evento_especifico,false) flag_evento_especifico,coalesce(e.cantidad_eventos,0) cantidad_eventos,'874311d7-ceeb-4d9e-8286-e648aad357e3'::uuid id_lote_calendario
FROM fechas f LEFT JOIN eventos e ON f.fecha=e.fecha_evento
ON CONFLICT (fecha) DO NOTHING
RETURNING 1)
SELECT 'dim_fecha' tabla, count(*) filas_insertadas FROM insertados;

WITH insertados AS (
INSERT INTO de_sube_3ref.dim_servicio (id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio,fecha_primera_observacion)
SELECT id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio,min(fecha_transporte) AS fecha_primera_observacion FROM de_sube_2cur.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' GROUP BY id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio
ON CONFLICT (id_servicio) DO NOTHING
RETURNING 1)
SELECT 'dim_servicio' tabla, count(*) filas_insertadas FROM insertados;

WITH insertados AS (
INSERT INTO de_sube_3ref.dim_segmento_tarjeta (id_segmento,amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado)
SELECT encode(sha256(convert_to(jsonb_build_array(amba,motivo_atsf,genero,tipo_transporte)::text,'UTF8')),'hex') id_segmento,amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado FROM de_sube_2cur.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb' GROUP BY amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado
ON CONFLICT (id_segmento) DO NOTHING
RETURNING 1)
SELECT 'dim_segmento_tarjeta' tabla, count(*) filas_insertadas FROM insertados;

WITH insertados AS (
INSERT INTO de_sube_3ref.calendario_eventos (id_lote,nro_fila,fecha_evento,nombre_evento,tipo_evento,alcance,jurisdicciones_aplica,fecha_actualizacion_fuente,fecha_proceso,flag_fuera_anio)
SELECT id_lote,nro_fila,fecha_evento,nombre_evento,tipo_evento,alcance,jurisdicciones_aplica,fecha_actualizacion_fuente,fecha_proceso,flag_fuera_anio FROM de_sube_2cur.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3'
ON CONFLICT (id_lote,nro_fila) DO NOTHING
RETURNING 1)
SELECT 'calendario_eventos' tabla, count(*) filas_insertadas FROM insertados;

WITH insertados AS (
INSERT INTO de_sube_3ref.calendario_eventos_locales (id_lote,nro_fila,jurisdiccion_aplica)
SELECT c.id_lote,c.nro_fila,j.jurisdiccion_aplica FROM de_sube_2cur.calendario_feriados c CROSS JOIN LATERAL unnest(c.jurisdicciones_aplica) j(jurisdiccion_aplica) WHERE c.id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3' AND c.alcance='LOCAL'
ON CONFLICT (id_lote,nro_fila,jurisdiccion_aplica) DO NOTHING
RETURNING 1)
SELECT 'calendario_eventos_locales' tabla, count(*) filas_insertadas FROM insertados;

WITH insertados AS (
INSERT INTO de_sube_3ref.fct_usos_diarios (fecha_transporte,id_servicio,cantidad,dato_preliminar,flag_revision,motivo_revision,fecha_proceso,id_lote,nro_fila,hash_registro)
SELECT fecha_transporte,id_servicio,cantidad,dato_preliminar,flag_revision,motivo_revision,fecha_proceso,id_lote,nro_fila,encode(sha256(convert_to(jsonb_build_array(cantidad,dato_preliminar,flag_revision,motivo_revision)::text,'UTF8')),'hex') hash_registro FROM de_sube_2cur.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1'
ON CONFLICT (fecha_transporte,id_servicio) DO NOTHING
RETURNING 1)
SELECT 'fct_usos_diarios' tabla, count(*) filas_insertadas FROM insertados;

WITH insertados AS (
INSERT INTO de_sube_3ref.fct_tarjetas_diarias (fecha_transporte,id_segmento,cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos,fecha_proceso,id_lote,nro_fila,hash_registro)
SELECT fecha_transporte,encode(sha256(convert_to(jsonb_build_array(amba,motivo_atsf,genero,tipo_transporte)::text,'UTF8')),'hex') id_segmento,cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos,fecha_proceso,id_lote,nro_fila,encode(sha256(convert_to(jsonb_build_array(cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos)::text,'UTF8')),'hex') hash_registro FROM de_sube_2cur.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb'
ON CONFLICT (fecha_transporte,id_segmento) DO NOTHING
RETURNING 1)
SELECT 'fct_tarjetas_diarias' tabla, count(*) filas_insertadas FROM insertados;

DO $$
BEGIN
 IF EXISTS (SELECT 1 FROM (SELECT 'dim_fecha' tabla, count(*) diferencias FROM (
 (SELECT fecha,anio,mes,dia,dia_semana,flag_fin_semana,flag_feriado_nacional,flag_turistico,flag_no_laborable_general,flag_evento_local,flag_evento_especifico,cantidad_eventos,id_lote_calendario FROM (WITH fechas AS (SELECT fecha::date AS fecha FROM generate_series(TIMESTAMP '2026-01-01',TIMESTAMP '2027-01-01',interval '1 day') fecha), eventos AS (
SELECT fecha_evento, count(*)::integer cantidad_eventos, bool_or(alcance='NACIONAL' AND tipo_evento IN ('INAMOVIBLE','TRASLADABLE')) flag_feriado_nacional, bool_or(alcance='NACIONAL' AND tipo_evento='TURISTICO') flag_turistico, bool_or(alcance='GENERAL') flag_no_laborable_general, bool_or(alcance='LOCAL') flag_evento_local, bool_or(alcance='ESPECIFICO') flag_evento_especifico
FROM de_sube_2cur.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3' GROUP BY fecha_evento)
SELECT f.fecha,extract(year FROM f.fecha)::smallint anio,extract(month FROM f.fecha)::smallint mes,extract(day FROM f.fecha)::smallint dia,extract(isodow FROM f.fecha)::smallint dia_semana, extract(isodow FROM f.fecha) IN (6,7) flag_fin_semana,coalesce(e.flag_feriado_nacional,false) flag_feriado_nacional,coalesce(e.flag_turistico,false) flag_turistico,coalesce(e.flag_no_laborable_general,false) flag_no_laborable_general,coalesce(e.flag_evento_local,false) flag_evento_local,coalesce(e.flag_evento_especifico,false) flag_evento_especifico,coalesce(e.cantidad_eventos,0) cantidad_eventos,'874311d7-ceeb-4d9e-8286-e648aad357e3'::uuid id_lote_calendario
FROM fechas f LEFT JOIN eventos e ON f.fecha=e.fecha_evento) esperado EXCEPT SELECT fecha,anio,mes,dia,dia_semana,flag_fin_semana,flag_feriado_nacional,flag_turistico,flag_no_laborable_general,flag_evento_local,flag_evento_especifico,cantidad_eventos,id_lote_calendario FROM de_sube_3ref.dim_fecha)
 UNION ALL
 (SELECT fecha,anio,mes,dia,dia_semana,flag_fin_semana,flag_feriado_nacional,flag_turistico,flag_no_laborable_general,flag_evento_local,flag_evento_especifico,cantidad_eventos,id_lote_calendario FROM de_sube_3ref.dim_fecha EXCEPT SELECT fecha,anio,mes,dia,dia_semana,flag_fin_semana,flag_feriado_nacional,flag_turistico,flag_no_laborable_general,flag_evento_local,flag_evento_especifico,cantidad_eventos,id_lote_calendario FROM (WITH fechas AS (SELECT fecha::date AS fecha FROM generate_series(TIMESTAMP '2026-01-01',TIMESTAMP '2027-01-01',interval '1 day') fecha), eventos AS (
SELECT fecha_evento, count(*)::integer cantidad_eventos, bool_or(alcance='NACIONAL' AND tipo_evento IN ('INAMOVIBLE','TRASLADABLE')) flag_feriado_nacional, bool_or(alcance='NACIONAL' AND tipo_evento='TURISTICO') flag_turistico, bool_or(alcance='GENERAL') flag_no_laborable_general, bool_or(alcance='LOCAL') flag_evento_local, bool_or(alcance='ESPECIFICO') flag_evento_especifico
FROM de_sube_2cur.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3' GROUP BY fecha_evento)
SELECT f.fecha,extract(year FROM f.fecha)::smallint anio,extract(month FROM f.fecha)::smallint mes,extract(day FROM f.fecha)::smallint dia,extract(isodow FROM f.fecha)::smallint dia_semana, extract(isodow FROM f.fecha) IN (6,7) flag_fin_semana,coalesce(e.flag_feriado_nacional,false) flag_feriado_nacional,coalesce(e.flag_turistico,false) flag_turistico,coalesce(e.flag_no_laborable_general,false) flag_no_laborable_general,coalesce(e.flag_evento_local,false) flag_evento_local,coalesce(e.flag_evento_especifico,false) flag_evento_especifico,coalesce(e.cantidad_eventos,0) cantidad_eventos,'874311d7-ceeb-4d9e-8286-e648aad357e3'::uuid id_lote_calendario
FROM fechas f LEFT JOIN eventos e ON f.fecha=e.fecha_evento) esperado)
) d) v WHERE diferencias<>0) THEN RAISE EXCEPTION 'Conciliación no exacta: dim_fecha'; END IF;
 IF EXISTS (SELECT 1 FROM (SELECT 'dim_servicio' tabla, count(*) diferencias FROM (
 (SELECT id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio,fecha_primera_observacion FROM (SELECT id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio,min(fecha_transporte) AS fecha_primera_observacion FROM de_sube_2cur.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' GROUP BY id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio) esperado EXCEPT SELECT id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio,fecha_primera_observacion FROM de_sube_3ref.dim_servicio)
 UNION ALL
 (SELECT id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio,fecha_primera_observacion FROM de_sube_3ref.dim_servicio EXCEPT SELECT id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio,fecha_primera_observacion FROM (SELECT id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio,min(fecha_transporte) AS fecha_primera_observacion FROM de_sube_2cur.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' GROUP BY id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio) esperado)
) d) v WHERE diferencias<>0) THEN RAISE EXCEPTION 'Conciliación no exacta: dim_servicio'; END IF;
 IF EXISTS (SELECT 1 FROM (SELECT 'dim_segmento_tarjeta' tabla, count(*) diferencias FROM (
 (SELECT id_segmento,amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado FROM (SELECT encode(sha256(convert_to(jsonb_build_array(amba,motivo_atsf,genero,tipo_transporte)::text,'UTF8')),'hex') id_segmento,amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado FROM de_sube_2cur.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb' GROUP BY amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado) esperado EXCEPT SELECT id_segmento,amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado FROM de_sube_3ref.dim_segmento_tarjeta)
 UNION ALL
 (SELECT id_segmento,amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado FROM de_sube_3ref.dim_segmento_tarjeta EXCEPT SELECT id_segmento,amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado FROM (SELECT encode(sha256(convert_to(jsonb_build_array(amba,motivo_atsf,genero,tipo_transporte)::text,'UTF8')),'hex') id_segmento,amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado FROM de_sube_2cur.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb' GROUP BY amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado) esperado)
) d) v WHERE diferencias<>0) THEN RAISE EXCEPTION 'Conciliación no exacta: dim_segmento_tarjeta'; END IF;
 IF EXISTS (SELECT 1 FROM (SELECT 'calendario_eventos' tabla, count(*) diferencias FROM (
 (SELECT id_lote,nro_fila,fecha_evento,nombre_evento,tipo_evento,alcance,jurisdicciones_aplica,fecha_actualizacion_fuente,fecha_proceso,flag_fuera_anio FROM (SELECT id_lote,nro_fila,fecha_evento,nombre_evento,tipo_evento,alcance,jurisdicciones_aplica,fecha_actualizacion_fuente,fecha_proceso,flag_fuera_anio FROM de_sube_2cur.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3') esperado EXCEPT SELECT id_lote,nro_fila,fecha_evento,nombre_evento,tipo_evento,alcance,jurisdicciones_aplica,fecha_actualizacion_fuente,fecha_proceso,flag_fuera_anio FROM de_sube_3ref.calendario_eventos)
 UNION ALL
 (SELECT id_lote,nro_fila,fecha_evento,nombre_evento,tipo_evento,alcance,jurisdicciones_aplica,fecha_actualizacion_fuente,fecha_proceso,flag_fuera_anio FROM de_sube_3ref.calendario_eventos EXCEPT SELECT id_lote,nro_fila,fecha_evento,nombre_evento,tipo_evento,alcance,jurisdicciones_aplica,fecha_actualizacion_fuente,fecha_proceso,flag_fuera_anio FROM (SELECT id_lote,nro_fila,fecha_evento,nombre_evento,tipo_evento,alcance,jurisdicciones_aplica,fecha_actualizacion_fuente,fecha_proceso,flag_fuera_anio FROM de_sube_2cur.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3') esperado)
) d) v WHERE diferencias<>0) THEN RAISE EXCEPTION 'Conciliación no exacta: calendario_eventos'; END IF;
 IF EXISTS (SELECT 1 FROM (SELECT 'calendario_eventos_locales' tabla, count(*) diferencias FROM (
 (SELECT id_lote,nro_fila,jurisdiccion_aplica FROM (SELECT c.id_lote,c.nro_fila,j.jurisdiccion_aplica FROM de_sube_2cur.calendario_feriados c CROSS JOIN LATERAL unnest(c.jurisdicciones_aplica) j(jurisdiccion_aplica) WHERE c.id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3' AND c.alcance='LOCAL') esperado EXCEPT SELECT id_lote,nro_fila,jurisdiccion_aplica FROM de_sube_3ref.calendario_eventos_locales)
 UNION ALL
 (SELECT id_lote,nro_fila,jurisdiccion_aplica FROM de_sube_3ref.calendario_eventos_locales EXCEPT SELECT id_lote,nro_fila,jurisdiccion_aplica FROM (SELECT c.id_lote,c.nro_fila,j.jurisdiccion_aplica FROM de_sube_2cur.calendario_feriados c CROSS JOIN LATERAL unnest(c.jurisdicciones_aplica) j(jurisdiccion_aplica) WHERE c.id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3' AND c.alcance='LOCAL') esperado)
) d) v WHERE diferencias<>0) THEN RAISE EXCEPTION 'Conciliación no exacta: calendario_eventos_locales'; END IF;
 IF EXISTS (SELECT 1 FROM (SELECT 'fct_usos_diarios' tabla, count(*) diferencias FROM (
 (SELECT fecha_transporte,id_servicio,cantidad,dato_preliminar,flag_revision,motivo_revision,fecha_proceso,id_lote,nro_fila,hash_registro FROM (SELECT fecha_transporte,id_servicio,cantidad,dato_preliminar,flag_revision,motivo_revision,fecha_proceso,id_lote,nro_fila,encode(sha256(convert_to(jsonb_build_array(cantidad,dato_preliminar,flag_revision,motivo_revision)::text,'UTF8')),'hex') hash_registro FROM de_sube_2cur.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1') esperado EXCEPT SELECT fecha_transporte,id_servicio,cantidad,dato_preliminar,flag_revision,motivo_revision,fecha_proceso,id_lote,nro_fila,hash_registro FROM de_sube_3ref.fct_usos_diarios)
 UNION ALL
 (SELECT fecha_transporte,id_servicio,cantidad,dato_preliminar,flag_revision,motivo_revision,fecha_proceso,id_lote,nro_fila,hash_registro FROM de_sube_3ref.fct_usos_diarios EXCEPT SELECT fecha_transporte,id_servicio,cantidad,dato_preliminar,flag_revision,motivo_revision,fecha_proceso,id_lote,nro_fila,hash_registro FROM (SELECT fecha_transporte,id_servicio,cantidad,dato_preliminar,flag_revision,motivo_revision,fecha_proceso,id_lote,nro_fila,encode(sha256(convert_to(jsonb_build_array(cantidad,dato_preliminar,flag_revision,motivo_revision)::text,'UTF8')),'hex') hash_registro FROM de_sube_2cur.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1') esperado)
) d) v WHERE diferencias<>0) THEN RAISE EXCEPTION 'Conciliación no exacta: fct_usos_diarios'; END IF;
 IF EXISTS (SELECT 1 FROM (SELECT 'fct_tarjetas_diarias' tabla, count(*) diferencias FROM (
 (SELECT fecha_transporte,id_segmento,cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos,fecha_proceso,id_lote,nro_fila,hash_registro FROM (SELECT fecha_transporte,encode(sha256(convert_to(jsonb_build_array(amba,motivo_atsf,genero,tipo_transporte)::text,'UTF8')),'hex') id_segmento,cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos,fecha_proceso,id_lote,nro_fila,encode(sha256(convert_to(jsonb_build_array(cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos)::text,'UTF8')),'hex') hash_registro FROM de_sube_2cur.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb') esperado EXCEPT SELECT fecha_transporte,id_segmento,cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos,fecha_proceso,id_lote,nro_fila,hash_registro FROM de_sube_3ref.fct_tarjetas_diarias)
 UNION ALL
 (SELECT fecha_transporte,id_segmento,cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos,fecha_proceso,id_lote,nro_fila,hash_registro FROM de_sube_3ref.fct_tarjetas_diarias EXCEPT SELECT fecha_transporte,id_segmento,cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos,fecha_proceso,id_lote,nro_fila,hash_registro FROM (SELECT fecha_transporte,encode(sha256(convert_to(jsonb_build_array(amba,motivo_atsf,genero,tipo_transporte)::text,'UTF8')),'hex') id_segmento,cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos,fecha_proceso,id_lote,nro_fila,encode(sha256(convert_to(jsonb_build_array(cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos)::text,'UTF8')),'hex') hash_registro FROM de_sube_2cur.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb') esperado)
) d) v WHERE diferencias<>0) THEN RAISE EXCEPTION 'Conciliación no exacta: fct_tarjetas_diarias'; END IF;
END $$;

COMMIT;
