-- DESA | Validaciones autónomas, ejecutar por separado

-- Control 1
SELECT count(*) AS filas,count(DISTINCT (dia_transporte,amba,motivo_atsf,genero,tipo_transporte)) AS pk_candidata,min(dia_transporte) AS desde,max(dia_transporte) AS hasta,count(DISTINCT dia_transporte) AS dias,
 count(*) FILTER (WHERE genero='X') AS genero_x,count(*) FILTER (WHERE genero='') AS genero_vacio,count(*) FILTER (WHERE motivo_atsf='') AS atsf_vacio,count(*) FILTER (WHERE cant_trj='0') AS ceros,
 count(*) FILTER (WHERE dato_preliminar='SI') AS preliminares,count(*) FILTER (WHERE NOT pg_input_is_valid(cant_trj,'bigint') OR cant_trj !~ '^[0-9]+$') AS cantidades_invalidas
FROM de_sube_1raw.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb';

-- Control 2
WITH grupos AS (
 SELECT dia_transporte,amba,motivo_atsf,genero,count(*) AS filas,
       count(DISTINCT tipo_transporte) AS modos,
       sum(cant_trj::bigint) FILTER (WHERE tipo_transporte='TOTAL') AS total,
       sum(cant_trj::bigint) FILTER (WHERE tipo_transporte<>'TOTAL') AS suma_modos,
       max(cant_trj::bigint) FILTER (WHERE tipo_transporte<>'TOTAL') AS max_modo,
       count(DISTINCT dato_preliminar) AS flags
 FROM de_sube_1raw.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb'
 GROUP BY dia_transporte,amba,motivo_atsf,genero
)
SELECT count(*) AS grupos,count(*) FILTER (WHERE modos<>5 OR filas<>5) AS modos_incompletos,
count(*) FILTER (WHERE total>suma_modos) AS total_supera_suma,
count(*) FILTER (WHERE total<suma_modos) AS suma_supera_total,
count(*) FILTER (WHERE total<max_modo) AS total_menor_modo,
count(*) FILTER (WHERE flags<>1) AS flags_inconsistentes,
sum(total-suma_modos) FILTER (WHERE total>suma_modos) AS diferencia_positiva,
max(total-suma_modos) AS diferencia_max
FROM grupos;

-- Control 3
SELECT count(*) AS eventos,count(DISTINCT fecha_evento) AS fechas_distintas,count(*) FILTER (WHERE fecha_evento >= '2026-01-01' AND fecha_evento<'2027-01-01') AS eventos_2026,
count(*) FILTER (WHERE tipo_evento='inamovible' OR tipo_evento='trasladable') AS feriados_nacionales_incl_2027,
count(*) FILTER (WHERE fecha_evento<'2027-01-01' AND tipo_evento IN ('inamovible','trasladable')) AS feriados_nacionales_2026,
count(*) FILTER (WHERE tipo_evento='especial') AS eventos_locales,
count(*) FILTER (WHERE descripcion_evento='') AS sin_descripcion,
count(*) FILTER (WHERE fecha_evento>='2027-01-01') AS fuera_anio
FROM de_sube_1raw.calendario_feriados WHERE id_lote='874311d7-ceeb-4d9e-8286-e648aad357e3';

-- Control 4
SELECT campo,min(length(valor)) AS min_car,max(length(valor)) AS max_car,max(octet_length(valor)) AS max_bytes,count(*) FILTER (WHERE valor='') AS vacios
FROM de_sube_1raw.transporte_sube_tarjetas r
CROSS JOIN LATERAL (VALUES ('dia_transporte',r.dia_transporte),('amba',r.amba),('motivo_atsf',r.motivo_atsf),('genero',r.genero),('tipo_transporte',r.tipo_transporte),('cant_trj',r.cant_trj),('dato_preliminar',r.dato_preliminar),('fecha_proceso',r.fecha_proceso),('id_lote',r.id_lote),('nro_fila',r.nro_fila)) x(campo,valor)
WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb' GROUP BY campo ORDER BY campo;

-- Control 5
SELECT attrelid::regclass::text AS tabla,count(*) AS columnas,count(*) FILTER (WHERE col_description(attrelid,attnum) IS NOT NULL) AS comentadas
FROM pg_attribute WHERE attrelid IN ('de_sube_1raw.transporte_sube_tarjetas'::regclass,'de_sube_1raw.calendario_feriados'::regclass,'ctl.control_archivos_calendario'::regclass) AND attnum>0 AND NOT attisdropped GROUP BY attrelid ORDER BY tabla;

-- Control 6
SELECT tipo_transporte,count(*) AS filas,sum(cant_trj::bigint) AS tarjetas_dia_acumuladas FROM de_sube_1raw.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb' GROUP BY tipo_transporte ORDER BY tipo_transporte;

-- Control 7
SELECT pg_size_pretty(pg_database_size(current_database())) AS base;

-- Control 8
SELECT dia_transporte,amba,motivo_atsf,genero,total,suma_modos,total-suma_modos AS diferencia FROM (SELECT dia_transporte,amba,motivo_atsf,genero,sum(cant_trj::bigint) FILTER (WHERE tipo_transporte='TOTAL') AS total,sum(cant_trj::bigint) FILTER (WHERE tipo_transporte<>'TOTAL') AS suma_modos FROM de_sube_1raw.transporte_sube_tarjetas WHERE id_lote='cfdc4426-ecb6-436f-bcf9-531008b3d3fb' GROUP BY dia_transporte,amba,motivo_atsf,genero HAVING sum(cant_trj::bigint) FILTER (WHERE tipo_transporte='TOTAL')>sum(cant_trj::bigint) FILTER (WHERE tipo_transporte<>'TOTAL')) g ORDER BY diferencia DESC LIMIT 5;
