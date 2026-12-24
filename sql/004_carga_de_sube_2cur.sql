-- DESARROLLO | Carga de un lote RAW a CUR. Ejecutar la transacción completa.
-- Lote validado: 9ac94814-5599-4e93-9666-f0c84afab8c1
BEGIN;

DO $$
DECLARE calidad record;
BEGIN
    SELECT v.* INTO calidad FROM (WITH normalizado AS (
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
FROM normalizado) v;
    IF calidad.filas = 0 OR calidad.fecha_invalida + calidad.cantidad_invalida
        + calidad.flags_invalidos + calidad.dominio_invalido + calidad.exceso_longitud
        + calidad.metadatos_invalidos > 0 THEN
        RAISE EXCEPTION 'Lote RAW vacío o inválido: %', row_to_json(calidad);
    END IF;
END $$;

WITH insertados AS (
INSERT INTO de_sube_2cur.transporte_sube_usos (fecha_transporte, nombre_empresa, linea, amba, tipo_transporte, jurisdiccion, provincia, municipio, cantidad, dato_preliminar, fecha_proceso, id_lote, nro_fila, id_servicio, flag_revision, motivo_revision)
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
  ON t.fecha_transporte=r.fecha_transporte AND t.nombre_empresa=r.nombre_empresa AND t.linea=r.linea
ON CONFLICT (id_lote,nro_fila) DO NOTHING
RETURNING 1
)
SELECT count(*) AS filas_insertadas FROM insertados;

COMMIT;
