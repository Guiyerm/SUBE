-- SUBE | Perfilado de 1RAW, DESA; solo SELECT.
-- Corte perfilado: 24/12/2026, lote 9ac94814-5599-4e93-9666-f0c84afab8c1.
-- Ejecutar en desa-sube, las consultas son completas e independientes.
-- Cada control se acota al lote, para no mezclar revisiones del archivo.

-- 01 — Conciliación del lote con PRELANDING y ordinales
SELECT r.id_lote, COUNT(*) AS registros_raw, MAX(c.cantidad_registros) AS registros_prelanding, COUNT(*)-MAX(c.cantidad_registros) AS diferencia, MIN(r.nro_fila) AS primera_fila, MAX(r.nro_fila) AS ultima_fila, COUNT(DISTINCT r.nro_fila) AS ordinales_unicos FROM de_sube_1raw.transporte_sube_usos r INNER JOIN ctl.control_archivos c ON r.id_lote=c.id_lote::text WHERE r.id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' GROUP BY r.id_lote;

-- 02 — Tipos físicos y comentarios
SELECT column_name, data_type, is_nullable, character_maximum_length, col_description('de_sube_1raw.transporte_sube_usos'::regclass,ordinal_position) AS comentario FROM information_schema.columns WHERE table_schema='de_sube_1raw' AND table_name='transporte_sube_usos' ORDER BY ordinal_position;

-- 03 — Longitudes, nulos y vacíos por columna
WITH perfil AS (SELECT jsonb_build_object('campo','dia_transporte','nulos',COUNT(*) FILTER(WHERE dia_transporte IS NULL),'vacios',COUNT(*) FILTER(WHERE btrim(replace(dia_transporte,chr(160),' '))=''),'min_caracteres',MIN(length(dia_transporte)),'max_caracteres',MAX(length(dia_transporte)),'max_bytes',MAX(octet_length(dia_transporte))) AS dia_transporte,
jsonb_build_object('campo','nombre_empresa','nulos',COUNT(*) FILTER(WHERE nombre_empresa IS NULL),'vacios',COUNT(*) FILTER(WHERE btrim(replace(nombre_empresa,chr(160),' '))=''),'min_caracteres',MIN(length(nombre_empresa)),'max_caracteres',MAX(length(nombre_empresa)),'max_bytes',MAX(octet_length(nombre_empresa))) AS nombre_empresa,
jsonb_build_object('campo','linea','nulos',COUNT(*) FILTER(WHERE linea IS NULL),'vacios',COUNT(*) FILTER(WHERE btrim(replace(linea,chr(160),' '))=''),'min_caracteres',MIN(length(linea)),'max_caracteres',MAX(length(linea)),'max_bytes',MAX(octet_length(linea))) AS linea,
jsonb_build_object('campo','amba','nulos',COUNT(*) FILTER(WHERE amba IS NULL),'vacios',COUNT(*) FILTER(WHERE btrim(replace(amba,chr(160),' '))=''),'min_caracteres',MIN(length(amba)),'max_caracteres',MAX(length(amba)),'max_bytes',MAX(octet_length(amba))) AS amba,
jsonb_build_object('campo','tipo_transporte','nulos',COUNT(*) FILTER(WHERE tipo_transporte IS NULL),'vacios',COUNT(*) FILTER(WHERE btrim(replace(tipo_transporte,chr(160),' '))=''),'min_caracteres',MIN(length(tipo_transporte)),'max_caracteres',MAX(length(tipo_transporte)),'max_bytes',MAX(octet_length(tipo_transporte))) AS tipo_transporte,
jsonb_build_object('campo','jurisdiccion','nulos',COUNT(*) FILTER(WHERE jurisdiccion IS NULL),'vacios',COUNT(*) FILTER(WHERE btrim(replace(jurisdiccion,chr(160),' '))=''),'min_caracteres',MIN(length(jurisdiccion)),'max_caracteres',MAX(length(jurisdiccion)),'max_bytes',MAX(octet_length(jurisdiccion))) AS jurisdiccion,
jsonb_build_object('campo','provincia','nulos',COUNT(*) FILTER(WHERE provincia IS NULL),'vacios',COUNT(*) FILTER(WHERE btrim(replace(provincia,chr(160),' '))=''),'min_caracteres',MIN(length(provincia)),'max_caracteres',MAX(length(provincia)),'max_bytes',MAX(octet_length(provincia))) AS provincia,
jsonb_build_object('campo','municipio','nulos',COUNT(*) FILTER(WHERE municipio IS NULL),'vacios',COUNT(*) FILTER(WHERE btrim(replace(municipio,chr(160),' '))=''),'min_caracteres',MIN(length(municipio)),'max_caracteres',MAX(length(municipio)),'max_bytes',MAX(octet_length(municipio))) AS municipio,
jsonb_build_object('campo','cantidad','nulos',COUNT(*) FILTER(WHERE cantidad IS NULL),'vacios',COUNT(*) FILTER(WHERE btrim(replace(cantidad,chr(160),' '))=''),'min_caracteres',MIN(length(cantidad)),'max_caracteres',MAX(length(cantidad)),'max_bytes',MAX(octet_length(cantidad))) AS cantidad,
jsonb_build_object('campo','dato_preliminar','nulos',COUNT(*) FILTER(WHERE dato_preliminar IS NULL),'vacios',COUNT(*) FILTER(WHERE btrim(replace(dato_preliminar,chr(160),' '))=''),'min_caracteres',MIN(length(dato_preliminar)),'max_caracteres',MAX(length(dato_preliminar)),'max_bytes',MAX(octet_length(dato_preliminar))) AS dato_preliminar,
jsonb_build_object('campo','fecha_proceso','nulos',COUNT(*) FILTER(WHERE fecha_proceso IS NULL),'vacios',COUNT(*) FILTER(WHERE btrim(replace(fecha_proceso,chr(160),' '))=''),'min_caracteres',MIN(length(fecha_proceso)),'max_caracteres',MAX(length(fecha_proceso)),'max_bytes',MAX(octet_length(fecha_proceso))) AS fecha_proceso,
jsonb_build_object('campo','id_lote','nulos',COUNT(*) FILTER(WHERE id_lote IS NULL),'vacios',COUNT(*) FILTER(WHERE btrim(replace(id_lote,chr(160),' '))=''),'min_caracteres',MIN(length(id_lote)),'max_caracteres',MAX(length(id_lote)),'max_bytes',MAX(octet_length(id_lote))) AS id_lote,
jsonb_build_object('campo','nro_fila','nulos',COUNT(*) FILTER(WHERE nro_fila IS NULL),'vacios',COUNT(*) FILTER(WHERE btrim(replace(nro_fila,chr(160),' '))=''),'min_caracteres',MIN(length(nro_fila)),'max_caracteres',MAX(length(nro_fila)),'max_bytes',MAX(octet_length(nro_fila))) AS nro_fila FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1') SELECT valor->>'campo' AS campo,(valor->>'nulos')::bigint AS nulos,(valor->>'vacios')::bigint AS vacios,(valor->>'min_caracteres')::int AS min_caracteres,(valor->>'max_caracteres')::int AS max_caracteres,(valor->>'max_bytes')::int AS max_bytes FROM perfil CROSS JOIN LATERAL unnest(ARRAY[dia_transporte,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio,cantidad,dato_preliminar,fecha_proceso,id_lote,nro_fila]) AS valor;

-- 04 — Validación de formatos y cantidades
SELECT COUNT(*) AS filas, COUNT(*) FILTER (WHERE dia_transporte !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' OR NOT pg_input_is_valid(dia_transporte,'date')) AS fecha_invalida, COUNT(*) FILTER (WHERE fecha_proceso !~ '^[0-9]{8}$' OR NOT pg_input_is_valid(substr(fecha_proceso,1,4)||'-'||substr(fecha_proceso,5,2)||'-'||substr(fecha_proceso,7,2),'date')) AS proceso_invalido, COUNT(*) FILTER (WHERE cantidad !~ '^[+-]?[0-9]+$' OR NOT pg_input_is_valid(cantidad,'bigint')) AS cantidad_invalida, COUNT(*) FILTER (WHERE CASE WHEN pg_input_is_valid(cantidad,'bigint') THEN cantidad::bigint<0 ELSE FALSE END) AS negativas, COUNT(*) FILTER (WHERE CASE WHEN pg_input_is_valid(cantidad,'bigint') THEN cantidad::bigint=0 ELSE FALSE END) AS ceros, COUNT(*) FILTER (WHERE amba NOT IN ('SI','NO')) AS amba_invalido, COUNT(*) FILTER (WHERE dato_preliminar NOT IN ('SI','NO')) AS preliminar_invalido, COUNT(*) FILTER (WHERE tipo_transporte NOT IN ('COLECTIVO','TREN','SUBTE','LANCHAS')) AS tipo_invalido, COUNT(*) FILTER (WHERE NOT pg_input_is_valid(id_lote,'uuid')) AS lote_invalido, COUNT(*) FILTER (WHERE nro_fila !~ '^[0-9]{9}$') AS nro_fila_invalido, MIN(CASE WHEN pg_input_is_valid(cantidad,'bigint') THEN cantidad::bigint END) AS cantidad_min, MAX(CASE WHEN pg_input_is_valid(cantidad,'bigint') THEN cantidad::bigint END) AS cantidad_max, SUM(CASE WHEN pg_input_is_valid(cantidad,'bigint') THEN cantidad::bigint END) AS total_usos FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1';

-- 05 — Cardinalidades
SELECT COUNT(DISTINCT nombre_empresa) AS empresas, COUNT(DISTINCT linea) AS lineas, COUNT(DISTINCT provincia) AS provincias_codigos, COUNT(DISTINCT municipio) AS municipios_codigos, COUNT(DISTINCT dia_transporte) AS dias, MIN(dia_transporte) AS fecha_min, MAX(dia_transporte) AS fecha_max, COUNT(DISTINCT id_lote) AS lotes, COUNT(DISTINCT nro_fila) AS ordinales FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1';

-- 06 — Dominios observados
SELECT 'amba' AS campo, amba AS valor, COUNT(*) AS filas FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' GROUP BY amba UNION ALL SELECT 'tipo_transporte', tipo_transporte, COUNT(*) FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' GROUP BY tipo_transporte UNION ALL SELECT 'jurisdiccion', jurisdiccion, COUNT(*) FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' GROUP BY jurisdiccion UNION ALL SELECT 'dato_preliminar', dato_preliminar, COUNT(*) FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' GROUP BY dato_preliminar ORDER BY campo,filas DESC;

-- 07 — Códigos y vacíos de geografía
SELECT tipo_transporte, jurisdiccion, provincia, municipio, COUNT(*) AS filas FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' AND (jurisdiccion='' OR provincia='' OR municipio='' OR provincia='JN' OR municipio IN ('SD','SN')) GROUP BY tipo_transporte, jurisdiccion, provincia, municipio ORDER BY tipo_transporte,jurisdiccion,provincia,municipio;

-- 08 — Reglas geográficas
SELECT COUNT(*) FILTER (WHERE tipo_transporte<>'SUBTE' AND (jurisdiccion='' OR provincia='' OR municipio='')) AS vacios_fuera_subte, COUNT(*) FILTER (WHERE tipo_transporte='SUBTE' AND NOT (jurisdiccion='' AND provincia='' AND municipio='')) AS subte_geo_inesperada, COUNT(*) FILTER (WHERE jurisdiccion='NACIONAL' AND (provincia<>'JN' OR municipio<>'SD')) AS nacional_inconsistente, COUNT(*) FILTER (WHERE jurisdiccion='PROVINCIAL' AND (provincia IN ('','JN') OR municipio<>'SN')) AS provincial_inconsistente, COUNT(*) FILTER (WHERE jurisdiccion='MUNICIPAL' AND (provincia IN ('','JN') OR municipio IN ('','SN','SD'))) AS municipal_inconsistente, COUNT(*) FILTER (WHERE jurisdiccion='C.A.B.A' AND (provincia<>'C.A.B.A' OR municipio<>'SD')) AS caba_inconsistente FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1';

-- 09 — Duplicados exactos de los 10 campos fuente
SELECT COUNT(*) AS grupos_duplicados, COALESCE(SUM(n-1),0) AS duplicados_excedentes FROM (SELECT COUNT(*) n FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' GROUP BY dia_transporte,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio,cantidad,dato_preliminar HAVING COUNT(*)>1) d;

-- 10 — Claves candidatas después de normalizar texto
WITH normalizada AS MATERIALIZED (SELECT dia_transporte, UPPER(BTRIM(REGEXP_REPLACE(REPLACE(NORMALIZE(nombre_empresa, NFC),CHR(160),' '),'[[:space:]]+',' ','g'))) AS nombre_empresa,UPPER(BTRIM(REGEXP_REPLACE(REPLACE(NORMALIZE(linea, NFC),CHR(160),' '),'[[:space:]]+',' ','g'))) AS linea,UPPER(BTRIM(REGEXP_REPLACE(REPLACE(NORMALIZE(amba, NFC),CHR(160),' '),'[[:space:]]+',' ','g'))) AS amba,UPPER(BTRIM(REGEXP_REPLACE(REPLACE(NORMALIZE(tipo_transporte, NFC),CHR(160),' '),'[[:space:]]+',' ','g'))) AS tipo_transporte,UPPER(BTRIM(REGEXP_REPLACE(REPLACE(NORMALIZE(jurisdiccion, NFC),CHR(160),' '),'[[:space:]]+',' ','g'))) AS jurisdiccion,UPPER(BTRIM(REGEXP_REPLACE(REPLACE(NORMALIZE(provincia, NFC),CHR(160),' '),'[[:space:]]+',' ','g'))) AS provincia,UPPER(BTRIM(REGEXP_REPLACE(REPLACE(NORMALIZE(municipio, NFC),CHR(160),' '),'[[:space:]]+',' ','g'))) AS municipio FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1')
SELECT 'fecha + línea' AS clave, COUNT(*) AS grupos_duplicados, COALESCE(SUM(n-1),0) AS excedentes, COALESCE(SUM(n),0) AS filas_afectadas FROM (SELECT COUNT(*) AS n FROM normalizada GROUP BY dia_transporte,linea HAVING COUNT(*)>1) d
UNION ALL
SELECT 'fecha + empresa + línea' AS clave, COUNT(*) AS grupos_duplicados, COALESCE(SUM(n-1),0) AS excedentes, COALESCE(SUM(n),0) AS filas_afectadas FROM (SELECT COUNT(*) AS n FROM normalizada GROUP BY dia_transporte,nombre_empresa,linea HAVING COUNT(*)>1) d
UNION ALL
SELECT 'fecha + empresa + línea + tipo' AS clave, COUNT(*) AS grupos_duplicados, COALESCE(SUM(n-1),0) AS excedentes, COALESCE(SUM(n),0) AS filas_afectadas FROM (SELECT COUNT(*) AS n FROM normalizada GROUP BY dia_transporte,nombre_empresa,linea,tipo_transporte HAVING COUNT(*)>1) d
UNION ALL
SELECT 'fecha + empresa + línea + jurisdicción' AS clave, COUNT(*) AS grupos_duplicados, COALESCE(SUM(n-1),0) AS excedentes, COALESCE(SUM(n),0) AS filas_afectadas FROM (SELECT COUNT(*) AS n FROM normalizada GROUP BY dia_transporte,nombre_empresa,linea,jurisdiccion HAVING COUNT(*)>1) d
UNION ALL
SELECT 'fecha + empresa + línea + provincia' AS clave, COUNT(*) AS grupos_duplicados, COALESCE(SUM(n-1),0) AS excedentes, COALESCE(SUM(n),0) AS filas_afectadas FROM (SELECT COUNT(*) AS n FROM normalizada GROUP BY dia_transporte,nombre_empresa,linea,provincia HAVING COUNT(*)>1) d
UNION ALL
SELECT 'fecha + empresa + línea + municipio' AS clave, COUNT(*) AS grupos_duplicados, COALESCE(SUM(n-1),0) AS excedentes, COALESCE(SUM(n),0) AS filas_afectadas FROM (SELECT COUNT(*) AS n FROM normalizada GROUP BY dia_transporte,nombre_empresa,linea,municipio HAVING COUNT(*)>1) d
UNION ALL
SELECT 'clave completa' AS clave, COUNT(*) AS grupos_duplicados, COALESCE(SUM(n-1),0) AS excedentes, COALESCE(SUM(n),0) AS filas_afectadas FROM (SELECT COUNT(*) AS n FROM normalizada GROUP BY dia_transporte,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio HAVING COUNT(*)>1) d;

-- 11 — Ejemplos de colisiones fecha/empresa/línea
WITH duplicados AS (SELECT dia_transporte,nombre_empresa,linea,COUNT(*) AS n FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' GROUP BY dia_transporte,nombre_empresa,linea HAVING COUNT(*)>1 ORDER BY dia_transporte,nombre_empresa,linea LIMIT 5) SELECT r.dia_transporte,r.nombre_empresa,r.linea,r.amba,r.tipo_transporte,r.jurisdiccion,r.provincia,r.municipio,r.cantidad,r.dato_preliminar FROM de_sube_1raw.transporte_sube_usos r INNER JOIN duplicados d ON r.dia_transporte=d.dia_transporte AND r.nombre_empresa=d.nombre_empresa AND r.linea=d.linea WHERE r.id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' ORDER BY r.dia_transporte,r.nombre_empresa,r.linea,r.provincia,r.municipio;

-- 12 — Patrones de colisiones por empresa, línea, jurisdicción y preliminar
WITH colisiones AS (
SELECT dia_transporte,nombre_empresa,linea,COUNT(*) AS n,
       STRING_AGG(jurisdiccion,' | ' ORDER BY jurisdiccion) AS jurisdicciones,
       STRING_AGG(dato_preliminar,' | ' ORDER BY jurisdiccion) AS preliminares,
       SUM(cantidad::bigint) FILTER (WHERE dato_preliminar='SI') AS usos_preliminares,
       SUM(cantidad::bigint) FILTER (WHERE dato_preliminar='NO') AS usos_definitivos
FROM de_sube_1raw.transporte_sube_usos
WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1'
GROUP BY dia_transporte,nombre_empresa,linea
HAVING COUNT(*)>1
)
SELECT nombre_empresa,linea,jurisdicciones,preliminares,COUNT(*) AS dias,
       MIN(dia_transporte) AS desde,MAX(dia_transporte) AS hasta,
       SUM(usos_preliminares) AS usos_preliminares,SUM(usos_definitivos) AS usos_definitivos
FROM colisiones
GROUP BY nombre_empresa,linea,jurisdicciones,preliminares
ORDER BY dias DESC,nombre_empresa,linea;

-- 13 — Textos susceptibles de limpieza y caracteres anómalos
SELECT COUNT(*) FILTER (WHERE nombre_empresa<>UPPER(BTRIM(REGEXP_REPLACE(REPLACE(NORMALIZE(nombre_empresa, NFC),CHR(160),' '),'[[:space:]]+',' ','g')))) AS empresa_normalizable, COUNT(*) FILTER (WHERE linea<>UPPER(BTRIM(REGEXP_REPLACE(REPLACE(NORMALIZE(linea, NFC),CHR(160),' '),'[[:space:]]+',' ','g')))) AS linea_normalizable, COUNT(*) FILTER (WHERE strpos(nombre_empresa,chr(160))>0) AS empresa_nbsp, COUNT(*) FILTER (WHERE strpos(linea,chr(160))>0) AS linea_nbsp, COUNT(*) FILTER (WHERE nombre_empresa ~ '[[:cntrl:]]' OR linea ~ '[[:cntrl:]]' OR provincia ~ '[[:cntrl:]]' OR municipio ~ '[[:cntrl:]]') AS textos_control, COUNT(*) FILTER (WHERE strpos(nombre_empresa,'�')>0 OR strpos(linea,'�')>0 OR strpos(provincia,'�')>0 OR strpos(municipio,'�')>0) AS reemplazo_utf8, COUNT(*) FILTER (WHERE UPPER(BTRIM(nombre_empresa)) IN ('NULL','N/A','NA','NAN','SIN DATO') OR UPPER(BTRIM(linea)) IN ('NULL','N/A','NA','NAN','SIN DATO')) AS codigos_sospechosos FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1';

-- 14 — Conteo mensual y estado preliminar
SELECT LEFT(dia_transporte,7) AS mes, COUNT(*) AS filas, SUM(cantidad::bigint) AS usos, COUNT(*) FILTER(WHERE dato_preliminar='SI') AS preliminares, SUM(cantidad::bigint) FILTER(WHERE dato_preliminar='SI') AS usos_preliminares FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' GROUP BY LEFT(dia_transporte,7) ORDER BY mes;

-- 15 — Cobertura diaria (ejecutar después de validar fechas)
WITH limites AS (SELECT MIN(dia_transporte::date) AS desde, MAX(dia_transporte::date) AS hasta FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1'), fechas AS (SELECT dia::date AS dia FROM limites CROSS JOIN LATERAL generate_series(desde,hasta,interval '1 day') AS dia), presentes AS (SELECT dia_transporte::date AS dia, COUNT(*) AS filas FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' GROUP BY dia_transporte) SELECT COUNT(*) AS dias_esperados, COUNT(*) FILTER (WHERE p.dia IS NULL) AS dias_faltantes, MIN(p.filas) AS menos_filas_dia,MAX(p.filas) AS mas_filas_dia FROM fechas f LEFT JOIN presentes p ON f.dia=p.dia;

-- 16 — Cantidades cero y líneas numéricas
SELECT COUNT(*) FILTER (WHERE linea ~ '^[0-9]+$') AS lineas_solo_digitos, COUNT(*) FILTER (WHERE linea ~ '^0[0-9]+$') AS registros_linea_cero_inicial, COUNT(*) FILTER (WHERE cantidad='0' AND tipo_transporte='TREN') AS ceros_tren, COUNT(*) FILTER (WHERE cantidad='0' AND tipo_transporte<>'TREN') AS ceros_otro FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1';

-- 17 — Ejemplos de registros de cantidad cero
SELECT DIA_TRANSPORTE, NOMBRE_EMPRESA, LINEA, CANTIDAD, DATO_PRELIMINAR FROM de_sube_1raw.transporte_sube_usos WHERE id_lote='9ac94814-5599-4e93-9666-f0c84afab8c1' AND cantidad='0' ORDER BY dia_transporte,linea LIMIT 8;
