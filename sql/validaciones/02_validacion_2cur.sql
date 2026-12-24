-- DESARROLLO | Controles autónomos. Ejecutar por separado.
-- 1. Prevalidar formatos y tamaños
WITH normalizado AS (
    SELECT dia_transporte, upper(btrim(regexp_replace(replace(normalize(nombre_empresa, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS nombre_empresa,
        upper(btrim(regexp_replace(replace(normalize(linea, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS linea,
        upper(btrim(regexp_replace(replace(normalize(amba, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS amba,
        upper(btrim(regexp_replace(replace(normalize(tipo_transporte, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS tipo_transporte,
        upper(btrim(regexp_replace(replace(normalize(jurisdiccion, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS jurisdiccion,
        upper(btrim(regexp_replace(replace(normalize(provincia, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS provincia,
        upper(btrim(regexp_replace(replace(normalize(municipio, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS municipio,
        upper(btrim(regexp_replace(replace(normalize(dato_preliminar, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS dato_preliminar,
        cantidad, fecha_proceso,id_lote,nro_fila
    FROM de_sube_1raw.transporte_sube_usos
    WHERE id_lote = '9ac94814-5599-4e93-9666-f0c84afab8c1'
)
SELECT count(*) AS filas,
  count(*) FILTER (WHERE NOT pg_input_is_valid(dia_transporte,'date') OR dia_transporte !~ '^\d{4}-\d{2}-\d{2}$') AS fecha_invalida,
  count(*) FILTER (WHERE NOT pg_input_is_valid(cantidad,'bigint') OR cantidad !~ '^[0-9]+$') AS cantidad_invalida,
  count(*) FILTER (WHERE amba NOT IN ('SI','NO') OR dato_preliminar NOT IN ('SI','NO')) AS flags_invalidos,
  count(*) FILTER (WHERE nombre_empresa='' OR linea='' OR tipo_transporte NOT IN ('COLECTIVO','TREN','SUBTE','LANCHAS')) AS dominio_invalido,
  count(*) FILTER (WHERE length(nombre_empresa)>128 OR length(linea)>64 OR length(tipo_transporte)>16 OR length(jurisdiccion)>16 OR length(provincia)>32 OR length(municipio)>64) AS exceso_longitud,
  count(*) FILTER (WHERE fecha_proceso !~ '^[0-9]{8}$' OR NOT pg_input_is_valid(substr(fecha_proceso,1,4)||'-'||substr(fecha_proceso,5,2)||'-'||substr(fecha_proceso,7,2),'date') OR NOT pg_input_is_valid(id_lote,'uuid') OR NOT pg_input_is_valid(nro_fila,'bigint') OR nro_fila !~ '^[0-9]+$') AS metadatos_invalidos
FROM normalizado;

-- 2. Verificar el mismo SELECT de carga sin escrituras
SELECT count(*) AS filas, sum(cantidad) AS usos, count(*) FILTER (WHERE flag_revision) AS revision, count(*) FILTER (WHERE jurisdiccion IS NULL AND provincia IS NULL AND municipio IS NULL) AS sin_geo, count(*) FILTER (WHERE dato_preliminar) AS preliminares, count(DISTINCT (fecha_transporte,id_servicio)) AS clave_unica, count(DISTINCT (id_lote,nro_fila)) AS trazabilidad_unica, min(fecha_transporte) AS desde,max(fecha_transporte) AS hasta FROM (WITH normalizado AS (
    SELECT dia_transporte, upper(btrim(regexp_replace(replace(normalize(nombre_empresa, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS nombre_empresa,
        upper(btrim(regexp_replace(replace(normalize(linea, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS linea,
        upper(btrim(regexp_replace(replace(normalize(amba, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS amba,
        upper(btrim(regexp_replace(replace(normalize(tipo_transporte, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS tipo_transporte,
        upper(btrim(regexp_replace(replace(normalize(jurisdiccion, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS jurisdiccion,
        upper(btrim(regexp_replace(replace(normalize(provincia, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS provincia,
        upper(btrim(regexp_replace(replace(normalize(municipio, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS municipio,
        upper(btrim(regexp_replace(replace(normalize(dato_preliminar, NFC), chr(160),' '), '[[:space:]]+', ' ', 'g'))) AS dato_preliminar,
        cantidad, fecha_proceso,id_lote,nro_fila
    FROM de_sube_1raw.transporte_sube_usos
    WHERE id_lote = '9ac94814-5599-4e93-9666-f0c84afab8c1'
), tipificado AS (
    SELECT dia_transporte::date AS fecha_transporte, nombre_empresa,linea,
           amba='SI' AS amba, tipo_transporte,
           nullif(jurisdiccion,'') AS jurisdiccion,
           nullif(provincia,'') AS provincia,
           nullif(municipio,'') AS municipio,
           cantidad::bigint AS cantidad,
           dato_preliminar='SI' AS dato_preliminar,
           fecha_proceso,id_lote::uuid AS id_lote,nro_fila::bigint AS nro_fila
    FROM normalizado
), revision AS (
    SELECT fecha_transporte,nombre_empresa,linea
    FROM tipificado
    GROUP BY fecha_transporte,nombre_empresa,linea
    HAVING bool_or(dato_preliminar) AND NOT bool_and(dato_preliminar)
           AND count(DISTINCT coalesce(jurisdiccion,'<SIN JURISDICCION>'))>1
)
SELECT t.fecha_transporte,t.nombre_empresa,t.linea,t.amba,t.tipo_transporte,
       t.jurisdiccion,t.provincia,t.municipio,t.cantidad,t.dato_preliminar,
       t.fecha_proceso,t.id_lote,t.nro_fila,
       encode(sha256(convert_to(jsonb_build_array(t.nombre_empresa,t.linea,t.amba,
                t.tipo_transporte,t.jurisdiccion,t.provincia,t.municipio)::text,'UTF8')),'hex') AS id_servicio,
       r.fecha_transporte IS NOT NULL AS flag_revision,
       CASE WHEN r.fecha_transporte IS NOT NULL THEN 'PRELIMINAR_DEFINITIVO_JURISDICCION' END AS motivo_revision
FROM tipificado t
LEFT JOIN revision r
  ON t.fecha_transporte=r.fecha_transporte AND t.nombre_empresa=r.nombre_empresa AND t.linea=r.linea) q;

-- 3. Conciliar cantidades y trazabilidad postcarga
WITH raw_control AS (
 SELECT count(*) AS filas,sum(cantidad::bigint) AS usos
 FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1'
), cur_control AS (
 SELECT count(*) AS filas,sum(cantidad) AS usos,
 count(*) FILTER (WHERE flag_revision) AS en_revision,
 count(*) FILTER (WHERE jurisdiccion IS NULL AND provincia IS NULL AND municipio IS NULL) AS sin_geo,
 count(*) FILTER (WHERE dato_preliminar) AS preliminares,
 count(DISTINCT (fecha_transporte,id_servicio)) AS clave_negocio,
 count(DISTINCT (id_lote,nro_fila)) AS pk,
 min(fecha_transporte) AS fecha_min,max(fecha_transporte) AS fecha_max
 FROM de_sube_2cur.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1'::uuid
)
SELECT raw_control.filas AS raw_filas,cur_control.filas AS cur_filas,
 raw_control.usos AS raw_usos,cur_control.usos AS cur_usos,
 cur_control.en_revision,cur_control.sin_geo,cur_control.preliminares,
 cur_control.clave_negocio,cur_control.pk,cur_control.fecha_min,cur_control.fecha_max,
 pg_size_pretty(pg_total_relation_size('de_sube_2cur.transporte_sube_usos')) AS tamano,
 pg_size_pretty(pg_database_size(current_database())) AS base
FROM raw_control CROSS JOIN cur_control;

-- 4. Comparar fila a fila los campos de control
SELECT count(*) FILTER (WHERE r.id_lote IS NULL) AS sin_raw,
 count(*) FILTER (WHERE c.id_lote IS NULL) AS sin_cur,
 count(*) FILTER (WHERE r.id_lote IS NOT NULL AND c.id_lote IS NOT NULL AND (r.cantidad::bigint<>c.cantidad OR r.dia_transporte::date<>c.fecha_transporte OR r.fecha_proceso<>c.fecha_proceso)) AS diferencias
FROM (SELECT id_lote,nro_fila,cantidad,dia_transporte,fecha_proceso FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1') r
FULL JOIN (SELECT id_lote,nro_fila,cantidad,fecha_transporte,fecha_proceso FROM de_sube_2cur.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1'::uuid) c
ON r.id_lote::uuid=c.id_lote AND r.nro_fila::bigint=c.nro_fila;

-- 5. Verificar comentarios
SELECT count(*) AS columnas,
 count(*) FILTER (WHERE col_description(attrelid,attnum) IS NOT NULL) AS documentadas,
 obj_description('de_sube_2cur.transporte_sube_usos'::regclass) IS NOT NULL AS tabla_documentada
FROM pg_attribute WHERE attrelid='de_sube_2cur.transporte_sube_usos'::regclass AND attnum>0 AND NOT attisdropped;

-- 6. Revisar las incidencias de jurisdicción
SELECT fecha_transporte,nombre_empresa,linea,tipo_transporte,jurisdiccion,cantidad,dato_preliminar,flag_revision,motivo_revision FROM de_sube_2cur.transporte_sube_usos WHERE flag_revision ORDER BY fecha_transporte,nombre_empresa,linea,jurisdiccion;
