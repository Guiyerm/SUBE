-- DESA | DM materializado y vistas complementarias. Primera migración como propietario.
BEGIN;

CREATE SCHEMA IF NOT EXISTS de_sube_datamart;

COMMENT ON SCHEMA de_sube_datamart IS 'Data Mart SUBE de desarrollo: indicadores materializados y vistas de comparación para visualización.';

CREATE TABLE IF NOT EXISTS de_sube_datamart.usos_diarios_modo_amba (
 fecha_transporte DATE NOT NULL,
 tipo_transporte VARCHAR(16) NOT NULL,
 amba BOOLEAN NOT NULL,
 tipo_dia_general VARCHAR(24) NOT NULL,
 flag_feriado_nacional BOOLEAN NOT NULL,
 flag_turistico BOOLEAN NOT NULL,
 flag_no_laborable_general BOOLEAN NOT NULL,
 cantidad_usos BIGINT NOT NULL CHECK(cantidad_usos>=0),
 cantidad_usos_preliminares BIGINT NOT NULL CHECK(cantidad_usos_preliminares>=0),
 cantidad_usos_revision BIGINT NOT NULL CHECK(cantidad_usos_revision>=0),
 cantidad_registros BIGINT NOT NULL CHECK(cantidad_registros>0),
 pct_usos_preliminares NUMERIC(7,2) CHECK(pct_usos_preliminares BETWEEN 0 AND 100),
 fecha_proceso_max VARCHAR(8) NOT NULL ,
 PRIMARY KEY(fecha_transporte,tipo_transporte,amba)
);

COMMENT ON TABLE de_sube_datamart.usos_diarios_modo_amba IS 'Indicadores diarios de usos por modo y AMBA; segmentación calendario general sin multiplicar registros.';

COMMENT ON COLUMN de_sube_datamart.usos_diarios_modo_amba.fecha_transporte IS 'Fecha de negocio.';

COMMENT ON COLUMN de_sube_datamart.usos_diarios_modo_amba.tipo_transporte IS 'Modo de transporte homologado.';

COMMENT ON COLUMN de_sube_datamart.usos_diarios_modo_amba.amba IS 'Indicador AMBA informado.';

COMMENT ON COLUMN de_sube_datamart.usos_diarios_modo_amba.tipo_dia_general IS 'Tipo de día general calculado en 4CON; no infiere condición laboral individual.';

COMMENT ON COLUMN de_sube_datamart.usos_diarios_modo_amba.flag_feriado_nacional IS 'Marca feriado nacional publicado.';

COMMENT ON COLUMN de_sube_datamart.usos_diarios_modo_amba.flag_turistico IS 'Marca turístico nacional.';

COMMENT ON COLUMN de_sube_datamart.usos_diarios_modo_amba.flag_no_laborable_general IS 'Marca no laborable general aunque coincida con feriado.';

COMMENT ON COLUMN de_sube_datamart.usos_diarios_modo_amba.cantidad_usos IS 'Suma de transacciones netas publicadas; no pasajeros.';

COMMENT ON COLUMN de_sube_datamart.usos_diarios_modo_amba.cantidad_usos_preliminares IS 'Suma de cantidad donde dato_preliminar es TRUE.';

COMMENT ON COLUMN de_sube_datamart.usos_diarios_modo_amba.cantidad_usos_revision IS 'Suma de cantidad de filas con flag_revision de potencial reclasificación.';

COMMENT ON COLUMN de_sube_datamart.usos_diarios_modo_amba.cantidad_registros IS 'Filas de hecho que aportan al agregado.';

COMMENT ON COLUMN de_sube_datamart.usos_diarios_modo_amba.pct_usos_preliminares IS 'Porcentaje sobre cantidad_usos, NULL cuando denominador cero.';

COMMENT ON COLUMN de_sube_datamart.usos_diarios_modo_amba.fecha_proceso_max IS 'Mayor fecha de ingesta de origen entre registros contribuyentes, YYYYMMDD.';

CREATE TABLE IF NOT EXISTS de_sube_datamart.usos_mensuales_servicio (
 mes_inicio DATE NOT NULL,
 id_servicio VARCHAR(64) NOT NULL,
 nombre_empresa VARCHAR(128) NOT NULL,
 linea VARCHAR(64) NOT NULL,
 tipo_transporte VARCHAR(16) NOT NULL,
 amba BOOLEAN NOT NULL,
 jurisdiccion VARCHAR(16),
 provincia_geografica VARCHAR(32),
 cantidad_usos BIGINT NOT NULL CHECK(cantidad_usos>=0),
 cantidad_usos_preliminares BIGINT NOT NULL CHECK(cantidad_usos_preliminares>=0),
 cantidad_usos_revision BIGINT NOT NULL CHECK(cantidad_usos_revision>=0),
 cantidad_registros BIGINT NOT NULL CHECK(cantidad_registros>0),
 pct_usos_preliminares NUMERIC(7,2) CHECK(pct_usos_preliminares BETWEEN 0 AND 100),
 fecha_proceso_max VARCHAR(8) NOT NULL,
 dias_con_datos INTEGER NOT NULL CHECK(dias_con_datos>0),
 promedio_usos_dia NUMERIC(20,2) NOT NULL ,
 PRIMARY KEY(mes_inicio,id_servicio)
);

COMMENT ON TABLE de_sube_datamart.usos_mensuales_servicio IS 'Indicadores de usos por mes y servicio, conserva empresa, línea, modo y geografía declarada. Ranking debe separar datos preliminares y en revisión.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.mes_inicio IS 'Primer día del mes de negocio.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.id_servicio IS 'Identificador estable de servicio de REF.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.nombre_empresa IS 'Empresa informada.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.linea IS 'Línea informada.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.tipo_transporte IS 'Modo homologado.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.amba IS 'Indicador AMBA.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.jurisdiccion IS 'Jurisdicción informada, puede ser NULL.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.provincia_geografica IS 'Provincia informada homologada; NULL desconocida.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.cantidad_usos IS 'Suma de transacciones netas publicadas; no pasajeros.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.cantidad_usos_preliminares IS 'Suma de cantidad donde dato_preliminar es TRUE.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.cantidad_usos_revision IS 'Suma de cantidad de filas con flag_revision de potencial reclasificación.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.cantidad_registros IS 'Filas de hecho que aportan al agregado.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.pct_usos_preliminares IS 'Porcentaje sobre cantidad_usos, NULL cuando denominador cero.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.fecha_proceso_max IS 'Mayor fecha de ingesta de origen entre registros contribuyentes, YYYYMMDD.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.dias_con_datos IS 'Cantidad de fechas observadas para el grupo, no días calendario totales.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_servicio.promedio_usos_dia IS 'Usos acumulados divididos por días con datos; no imputa ausencias como cero.';

CREATE TABLE IF NOT EXISTS de_sube_datamart.usos_mensuales_jurisdiccion (
 mes_inicio DATE NOT NULL,
 id_geografia VARCHAR(64) NOT NULL,
 jurisdiccion VARCHAR(16),
 provincia_geografica VARCHAR(32),
 tipo_transporte VARCHAR(16) NOT NULL,
 amba BOOLEAN NOT NULL,
 cantidad_usos BIGINT NOT NULL CHECK(cantidad_usos>=0),
 cantidad_usos_preliminares BIGINT NOT NULL CHECK(cantidad_usos_preliminares>=0),
 cantidad_usos_revision BIGINT NOT NULL CHECK(cantidad_usos_revision>=0),
 cantidad_registros BIGINT NOT NULL CHECK(cantidad_registros>0),
 pct_usos_preliminares NUMERIC(7,2) CHECK(pct_usos_preliminares BETWEEN 0 AND 100),
 fecha_proceso_max VARCHAR(8) NOT NULL,
 dias_con_datos INTEGER NOT NULL CHECK(dias_con_datos>0),
 promedio_usos_dia NUMERIC(20,2) NOT NULL ,
 PRIMARY KEY(mes_inicio,id_geografia,tipo_transporte,amba)
);

COMMENT ON TABLE de_sube_datamart.usos_mensuales_jurisdiccion IS 'Indicadores por mes, modo, AMBA y geografía informada. Identificador de grupo preserva NULL y no atribuye JN a provincia.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_jurisdiccion.mes_inicio IS 'Primer día del mes de negocio.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_jurisdiccion.id_geografia IS 'SHA-256 de jurisdicción y provincia geográfica, con NULL canónico.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_jurisdiccion.jurisdiccion IS 'Jurisdicción informada.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_jurisdiccion.provincia_geografica IS 'Provincia informada; NULL para geografía no determinada.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_jurisdiccion.tipo_transporte IS 'Modo homologado.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_jurisdiccion.amba IS 'Indicador AMBA.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_jurisdiccion.cantidad_usos IS 'Suma de transacciones netas publicadas; no pasajeros.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_jurisdiccion.cantidad_usos_preliminares IS 'Suma de cantidad donde dato_preliminar es TRUE.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_jurisdiccion.cantidad_usos_revision IS 'Suma de cantidad de filas con flag_revision de potencial reclasificación.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_jurisdiccion.cantidad_registros IS 'Filas de hecho que aportan al agregado.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_jurisdiccion.pct_usos_preliminares IS 'Porcentaje sobre cantidad_usos, NULL cuando denominador cero.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_jurisdiccion.fecha_proceso_max IS 'Mayor fecha de ingesta de origen entre registros contribuyentes, YYYYMMDD.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_jurisdiccion.dias_con_datos IS 'Cantidad de fechas observadas para el grupo, no días calendario totales.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_jurisdiccion.promedio_usos_dia IS 'Usos acumulados divididos por días con datos; no imputa ausencias como cero.';

CREATE TABLE IF NOT EXISTS de_sube_datamart.usos_mensuales_tipo_dia (
 mes_inicio DATE NOT NULL,
 tipo_transporte VARCHAR(16) NOT NULL,
 amba BOOLEAN NOT NULL,
 tipo_dia_general VARCHAR(24) NOT NULL,
 cantidad_usos BIGINT NOT NULL CHECK(cantidad_usos>=0),
 cantidad_usos_preliminares BIGINT NOT NULL CHECK(cantidad_usos_preliminares>=0),
 cantidad_usos_revision BIGINT NOT NULL CHECK(cantidad_usos_revision>=0),
 cantidad_registros BIGINT NOT NULL CHECK(cantidad_registros>0),
 pct_usos_preliminares NUMERIC(7,2) CHECK(pct_usos_preliminares BETWEEN 0 AND 100),
 fecha_proceso_max VARCHAR(8) NOT NULL,
 dias_con_datos INTEGER NOT NULL CHECK(dias_con_datos>0),
 promedio_usos_dia NUMERIC(20,2) NOT NULL ,
 PRIMARY KEY(mes_inicio,tipo_transporte,amba,tipo_dia_general)
);

COMMENT ON TABLE de_sube_datamart.usos_mensuales_tipo_dia IS 'Indicadores mensuales por modo, AMBA y tipo de día general, con promedio por días efectivamente observados.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_tipo_dia.mes_inicio IS 'Primer día del mes de negocio.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_tipo_dia.tipo_transporte IS 'Modo homologado.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_tipo_dia.amba IS 'Indicador AMBA.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_tipo_dia.tipo_dia_general IS 'Tipo de día general calculado en 4CON; no infiere condición laboral individual.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_tipo_dia.cantidad_usos IS 'Suma de transacciones netas publicadas; no pasajeros.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_tipo_dia.cantidad_usos_preliminares IS 'Suma de cantidad donde dato_preliminar es TRUE.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_tipo_dia.cantidad_usos_revision IS 'Suma de cantidad de filas con flag_revision de potencial reclasificación.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_tipo_dia.cantidad_registros IS 'Filas de hecho que aportan al agregado.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_tipo_dia.pct_usos_preliminares IS 'Porcentaje sobre cantidad_usos, NULL cuando denominador cero.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_tipo_dia.fecha_proceso_max IS 'Mayor fecha de ingesta de origen entre registros contribuyentes, YYYYMMDD.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_tipo_dia.dias_con_datos IS 'Cantidad de fechas observadas para el grupo, no días calendario totales.';

COMMENT ON COLUMN de_sube_datamart.usos_mensuales_tipo_dia.promedio_usos_dia IS 'Usos acumulados divididos por días con datos; no imputa ausencias como cero.';

CREATE TABLE IF NOT EXISTS de_sube_datamart.tarjetas_diarias_modo_amba (
 fecha_transporte DATE NOT NULL,
 tipo_transporte VARCHAR(16) NOT NULL,
 amba BOOLEAN NOT NULL,
 es_total BOOLEAN NOT NULL CHECK(es_total=(tipo_transporte='TOTAL')),
 tipo_dia_general VARCHAR(24) NOT NULL,
 tarjetas_dia_segmentadas BIGINT NOT NULL CHECK(tarjetas_dia_segmentadas>=0),
 tarjetas_dia_preliminares BIGINT NOT NULL CHECK(tarjetas_dia_preliminares>=0),
 cantidad_segmentos BIGINT NOT NULL CHECK(cantidad_segmentos>0),
 segmentos_total_supera_modos BIGINT NOT NULL CHECK(segmentos_total_supera_modos>=0),
 segmentos_modos_incompletos BIGINT NOT NULL CHECK(segmentos_modos_incompletos>=0),
 segmentos_genero_no_documentado BIGINT NOT NULL CHECK(segmentos_genero_no_documentado>=0),
 fecha_proceso_max VARCHAR(8) NOT NULL ,
 PRIMARY KEY(fecha_transporte,tipo_transporte,amba)
);

COMMENT ON TABLE de_sube_datamart.tarjetas_diarias_modo_amba IS 'Suma de tarjetas diarias por modo, AMBA y nivel TOTAL separado. Suma de segmentos publicados; no personas ni tarjetas únicas anuales. No usar como denominador hasta validar exclusividad.';

COMMENT ON COLUMN de_sube_datamart.tarjetas_diarias_modo_amba.fecha_transporte IS 'Fecha de negocio.';

COMMENT ON COLUMN de_sube_datamart.tarjetas_diarias_modo_amba.tipo_transporte IS 'Modo de transporte homologado.';

COMMENT ON COLUMN de_sube_datamart.tarjetas_diarias_modo_amba.amba IS 'Indicador AMBA informado.';

COMMENT ON COLUMN de_sube_datamart.tarjetas_diarias_modo_amba.es_total IS 'TRUE para TOTAL publicado por fuente, no se suma con los modos.';

COMMENT ON COLUMN de_sube_datamart.tarjetas_diarias_modo_amba.tipo_dia_general IS 'Tipo de día general calculado en 4CON; no infiere condición laboral individual.';

COMMENT ON COLUMN de_sube_datamart.tarjetas_diarias_modo_amba.tarjetas_dia_segmentadas IS 'Suma de cantidades de segmentos motivo/género del grupo y día. No equivale a personas.';

COMMENT ON COLUMN de_sube_datamart.tarjetas_diarias_modo_amba.tarjetas_dia_preliminares IS 'Suma de tarjetas-día segmentadas en filas preliminares.';

COMMENT ON COLUMN de_sube_datamart.tarjetas_diarias_modo_amba.cantidad_segmentos IS 'Cantidad de filas/segmentos publicados del grupo.';

COMMENT ON COLUMN de_sube_datamart.tarjetas_diarias_modo_amba.segmentos_total_supera_modos IS 'Número de filas con flag TOTAL superior a suma modos; las flags pueden solaparse.';

COMMENT ON COLUMN de_sube_datamart.tarjetas_diarias_modo_amba.segmentos_modos_incompletos IS 'Filas de grupos con niveles faltantes o repetidos.';

COMMENT ON COLUMN de_sube_datamart.tarjetas_diarias_modo_amba.segmentos_genero_no_documentado IS 'Filas de género no documentado X u otros no nulos.';

COMMENT ON COLUMN de_sube_datamart.tarjetas_diarias_modo_amba.fecha_proceso_max IS 'Última fecha de ingesta entre filas, YYYYMMDD.';

CREATE VIEW de_sube_datamart.vw_demanda_vs_tarjetas_diaria AS
SELECT coalesce(u.fecha_transporte,t.fecha_transporte) fecha_transporte,coalesce(u.tipo_transporte,t.tipo_transporte) tipo_transporte,coalesce(u.amba,t.amba) amba,coalesce(u.tipo_dia_general,t.tipo_dia_general) tipo_dia_general,u.cantidad_usos,t.tarjetas_dia_segmentadas,u.pct_usos_preliminares,u.cantidad_usos_revision,t.tarjetas_dia_preliminares,t.segmentos_total_supera_modos,t.segmentos_modos_incompletos,t.segmentos_genero_no_documentado,CASE WHEN u.fecha_transporte IS NULL THEN 'SOLO_TARJETAS' WHEN t.fecha_transporte IS NULL THEN 'SOLO_USOS' ELSE 'AMBAS' END estado_cobertura FROM de_sube_datamart.usos_diarios_modo_amba u FULL JOIN (SELECT fecha_transporte,tipo_transporte,amba,tipo_dia_general,tarjetas_dia_segmentadas,tarjetas_dia_preliminares,segmentos_total_supera_modos,segmentos_modos_incompletos,segmentos_genero_no_documentado FROM de_sube_datamart.tarjetas_diarias_modo_amba WHERE NOT es_total) t ON u.fecha_transporte=t.fecha_transporte AND u.tipo_transporte=t.tipo_transporte AND u.amba=t.amba;

COMMENT ON VIEW de_sube_datamart.vw_demanda_vs_tarjetas_diaria IS 'Comparación diaria de usos y tarjetas-día segmentadas al único grano común fecha/modo/AMBA. Mantiene ausencias como NULL, excluye TOTAL y no calcula tasa no validada.';

COMMENT ON COLUMN de_sube_datamart.vw_demanda_vs_tarjetas_diaria.fecha_transporte IS 'Fecha común del reporte.';

COMMENT ON COLUMN de_sube_datamart.vw_demanda_vs_tarjetas_diaria.tipo_transporte IS 'Modo de transporte, excluye TOTAL.';

COMMENT ON COLUMN de_sube_datamart.vw_demanda_vs_tarjetas_diaria.amba IS 'Indicador geográfico AMBA informado.';

COMMENT ON COLUMN de_sube_datamart.vw_demanda_vs_tarjetas_diaria.tipo_dia_general IS 'Clasificación general del calendario.';

COMMENT ON COLUMN de_sube_datamart.vw_demanda_vs_tarjetas_diaria.cantidad_usos IS 'Usos informados; NULL si no existe fila de usos.';

COMMENT ON COLUMN de_sube_datamart.vw_demanda_vs_tarjetas_diaria.tarjetas_dia_segmentadas IS 'Suma de segmentos de tarjetas publicada; NULL si no existe fila de tarjetas.';

COMMENT ON COLUMN de_sube_datamart.vw_demanda_vs_tarjetas_diaria.pct_usos_preliminares IS 'Porcentaje de usos preliminares; NULL si no hay cantidad positiva.';

COMMENT ON COLUMN de_sube_datamart.vw_demanda_vs_tarjetas_diaria.cantidad_usos_revision IS 'Transacciones de filas con incidencia de clasificación.';

COMMENT ON COLUMN de_sube_datamart.vw_demanda_vs_tarjetas_diaria.tarjetas_dia_preliminares IS 'Suma de segmentos preliminares.';

COMMENT ON COLUMN de_sube_datamart.vw_demanda_vs_tarjetas_diaria.segmentos_total_supera_modos IS 'Filas de tarjetas en grupos con TOTAL superior a medios.';

COMMENT ON COLUMN de_sube_datamart.vw_demanda_vs_tarjetas_diaria.segmentos_modos_incompletos IS 'Filas de grupos de tarjetas incompletos.';

COMMENT ON COLUMN de_sube_datamart.vw_demanda_vs_tarjetas_diaria.segmentos_genero_no_documentado IS 'Filas de segmentos con género no documentado.';

COMMENT ON COLUMN de_sube_datamart.vw_demanda_vs_tarjetas_diaria.estado_cobertura IS 'AMBAS, SOLO_USOS o SOLO_TARJETAS; ausencia no equivale a un cero observado.';

CREATE VIEW de_sube_datamart.vw_usos_variacion_diaria AS
WITH dias AS (SELECT fecha_transporte,tipo_transporte,amba,tipo_dia_general,cantidad_usos,pct_usos_preliminares,cantidad_usos_revision,lag(fecha_transporte) OVER(PARTITION BY tipo_transporte,amba ORDER BY fecha_transporte) fecha_anterior_observada,lag(cantidad_usos) OVER(PARTITION BY tipo_transporte,amba ORDER BY fecha_transporte) cantidad_anterior FROM de_sube_datamart.usos_diarios_modo_amba)
SELECT fecha_transporte,tipo_transporte,amba,tipo_dia_general,cantidad_usos,fecha_anterior_observada,CASE WHEN fecha_anterior_observada=fecha_transporte-1 THEN cantidad_anterior END cantidad_usos_anterior,CASE WHEN fecha_anterior_observada=fecha_transporte-1 THEN cantidad_usos-cantidad_anterior END variacion_usos,CASE WHEN fecha_anterior_observada=fecha_transporte-1 THEN round(100.0*(cantidad_usos-cantidad_anterior)/nullif(cantidad_anterior,0),2) END variacion_pct,pct_usos_preliminares,cantidad_usos_revision FROM dias;

COMMENT ON VIEW de_sube_datamart.vw_usos_variacion_diaria IS 'Variación de usos respecto del día inmediatamente anterior del mismo modo y AMBA. Si falta el día previo o su cantidad es cero, el porcentaje es NULL.';

COMMENT ON COLUMN de_sube_datamart.vw_usos_variacion_diaria.fecha_transporte IS 'Fecha de negocio.';

COMMENT ON COLUMN de_sube_datamart.vw_usos_variacion_diaria.tipo_transporte IS 'Modo homologado.';

COMMENT ON COLUMN de_sube_datamart.vw_usos_variacion_diaria.amba IS 'Indicador AMBA.';

COMMENT ON COLUMN de_sube_datamart.vw_usos_variacion_diaria.tipo_dia_general IS 'Clasificación general de calendario.';

COMMENT ON COLUMN de_sube_datamart.vw_usos_variacion_diaria.cantidad_usos IS 'Cantidad de usos observada.';

COMMENT ON COLUMN de_sube_datamart.vw_usos_variacion_diaria.fecha_anterior_observada IS 'Fecha de observación anterior del grupo; puede no ser consecutiva.';

COMMENT ON COLUMN de_sube_datamart.vw_usos_variacion_diaria.cantidad_usos_anterior IS 'Cantidad previa solo si la fecha es el día inmediatamente anterior.';

COMMENT ON COLUMN de_sube_datamart.vw_usos_variacion_diaria.variacion_usos IS 'Diferencia absoluta respecto del día inmediatamente anterior, NULL si ausente.';

COMMENT ON COLUMN de_sube_datamart.vw_usos_variacion_diaria.variacion_pct IS 'Diferencia relativa porcentual, NULL si día previo ausente o cantidad cero.';

COMMENT ON COLUMN de_sube_datamart.vw_usos_variacion_diaria.pct_usos_preliminares IS 'Proporción de usos preliminares del día.';

COMMENT ON COLUMN de_sube_datamart.vw_usos_variacion_diaria.cantidad_usos_revision IS 'Cantidad de usos en revisión del día.';

GRANT USAGE ON SCHEMA de_sube_datamart TO sube_etl,sube_dashboard;

GRANT SELECT,INSERT ON de_sube_datamart.usos_diarios_modo_amba,de_sube_datamart.usos_mensuales_servicio,de_sube_datamart.usos_mensuales_jurisdiccion,de_sube_datamart.usos_mensuales_tipo_dia,de_sube_datamart.tarjetas_diarias_modo_amba TO sube_etl;

GRANT SELECT ON ALL TABLES IN SCHEMA de_sube_datamart TO sube_dashboard;

GRANT SELECT ON de_sube_datamart.vw_demanda_vs_tarjetas_diaria,de_sube_datamart.vw_usos_variacion_diaria TO sube_etl;

COMMIT;
