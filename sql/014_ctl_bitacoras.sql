-- DESA: auditoría operativa de ejecuciones y de cambios lógicos, independiente del dashboard.
CREATE TABLE IF NOT EXISTS ctl.sube_bitacora_ejecuciones (
 id_ejecucion uuid PRIMARY KEY,
 fecha_proceso date NOT NULL DEFAULT (clock_timestamp() AT TIME ZONE 'America/Argentina/Buenos_Aires')::date,
 tipo_ejecucion text NOT NULL CHECK(tipo_ejecucion IN ('CARGA','DESCARGA','BASELINE')),
 estado text NOT NULL CHECK(estado IN ('INICIADA','OK','SIN_CAMBIOS','ERROR','FUENTE_NO_DISPONIBLE','BASELINE')),
 ts_inicio timestamptz NOT NULL DEFAULT clock_timestamp(),
 ts_fin timestamptz,
 ts_sql_inicio timestamptz,
 fecha_desde date,
 fecha_hasta date,
 alcance text NOT NULL DEFAULT 'ANUAL',
 fuentes jsonb NOT NULL DEFAULT '[]'::jsonb,
 filas_origen bigint,
 filas_raw_evaluadas bigint,
 filas_delta bigint,
 filas_vencidas bigint,
 bytes_csv bigint,
 bytes_prelanding_antes bigint,
 bytes_prelanding_despues bigint,
 duracion_lectura_db_ms bigint,
 bytes_pg_antes bigint,
 bytes_pg_despues bigint,
 duracion_perfil_ms bigint,
 cpu_perfil_ms bigint,
 rss_pico_kib bigint,
 duracion_sql_ms bigint,
 duracion_total_ms bigint,
 inserciones_bd bigint,
 actualizaciones_bd bigint,
 eliminaciones_bd bigint,
 etapa_error text,
 codigo_error text,
 detalle_error text,
 CHECK(fecha_desde IS NULL OR fecha_hasta IS NULL OR fecha_desde <= fecha_hasta),
 CHECK((estado='INICIADA')=(ts_fin IS NULL))
);
COMMENT ON TABLE ctl.sube_bitacora_ejecuciones IS 'Una fila por intento de descarga, carga o línea base. Registra éxitos, ausencia de cambios, errores y recursos observados; conservar durante el análisis de rendimiento.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.id_ejecucion IS 'UUID del intento; vincula el detalle diario.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.fecha_proceso IS 'Fecha local Argentina de ejecución, independiente del día de transporte.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.tipo_ejecucion IS 'CARGA, DESCARGA o BASELINE inicial.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.estado IS 'Resultado del intento. INICIADA permite detectar interrupciones; ERROR nunca implica publicación.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.ts_inicio IS 'Instante de inicio del intento registrado; no necesariamente inicio de transferencia.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.ts_fin IS 'Instante de finalización o constatación del fallo.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.ts_sql_inicio IS 'Inicio del tramo de base de datos.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.fecha_desde IS 'Inicio inclusivo de la ventana de comparación/retención de la carga.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.fecha_hasta IS 'Último día común disponible en las dos fuentes.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.alcance IS 'ANUAL por ahora; no achicar sin evidencia y revisión.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.fuentes IS 'Lista de archivos con tipo, año, nombre, SHA y bytes; sin credenciales.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.filas_origen IS 'Filas de todos los CSV comparados, incluso fuera de la ventana.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.filas_raw_evaluadas IS 'Filas RAW representadas por las huellas de destino leídas; no mide lecturas físicas.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.filas_delta IS 'Filas de días seleccionados para reconstrucción; no equivale a modificaciones lógicas.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.filas_vencidas IS 'Filas RAW fuera de la ventana detectadas antes de la carga.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.bytes_csv IS 'Tamaño total de los CSV originales analizados.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.bytes_prelanding_antes IS 'Bytes físicos de objetos PRELANDING antes del intento cuando se mide; NULL si no disponible.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.bytes_prelanding_despues IS 'Bytes físicos de objetos PRELANDING después del intento cuando se mide; NULL si no disponible.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.duracion_lectura_db_ms IS 'Tiempo de pared de la consulta de huellas del destino cuando se mide.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.bytes_pg_antes IS 'Tamaño de base al inicio en bytes; incluye todas las relaciones.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.bytes_pg_despues IS 'Tamaño de base observado al cierre; puede incluir espacio reutilizable y cambios concurrentes.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.duracion_perfil_ms IS 'Tiempo de pared del perfilado local y la preparación del plan cuando se mide.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.cpu_perfil_ms IS 'Tiempo CPU del proceso local de perfilado cuando se mide; no es CU de Neon.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.rss_pico_kib IS 'Memoria residente máxima acumulada del proceso local Linux, KiB; NULL si no disponible.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.duracion_sql_ms IS 'Tiempo observado del tramo transaccional, excluye perfilado previo.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.duracion_total_ms IS 'Tiempo de pared entre alta y cierre de esta ejecución; no incluye trabajo anterior al alta.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.inserciones_bd IS 'Inserciones físicas reportadas por pg_stat_xact_user_tables en capas de SUBE; incluye reconstrucciones.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.actualizaciones_bd IS 'Updates físicos reportados por pg_stat_xact_user_tables; no confundir con cambios lógicos.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.eliminaciones_bd IS 'Deletes físicos en capas de SUBE en la transacción; incluye días reconstruidos y expirados.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.etapa_error IS 'Fase en que falló la ejecución, si se conoce.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.codigo_error IS 'Código HTTP, TLS, SQLSTATE u otro código saneado, si se conoce.';
COMMENT ON COLUMN ctl.sube_bitacora_ejecuciones.detalle_error IS 'Resumen de error sin secretos, rutas sensibles ni datos de credenciales.';
CREATE TABLE IF NOT EXISTS ctl.sube_bitacora_cambios_diarios (
 id_ejecucion uuid NOT NULL REFERENCES ctl.sube_bitacora_ejecuciones(id_ejecucion),
 fuente text NOT NULL CHECK(fuente IN ('usos','tarjetas')),
 fecha_transporte date NOT NULL,
 clase text NOT NULL CHECK(clase IN ('NUEVO','REVISION','ALTA_TARDIA','VENCIDO')),
 antiguedad_dias integer NOT NULL CHECK(antiguedad_dias>=0),
 filas_anteriores bigint NOT NULL CHECK(filas_anteriores>=0),
 filas_nuevas bigint NOT NULL CHECK(filas_nuevas>=0),
 altas bigint NOT NULL CHECK(altas>=0),
 modificaciones bigint NOT NULL CHECK(modificaciones>=0),
 sin_cambio bigint NOT NULL CHECK(sin_cambio>=0),
 vencimientos bigint NOT NULL CHECK(vencimientos>=0),
 PRIMARY KEY(id_ejecucion,fuente,fecha_transporte),
 CHECK(filas_nuevas=altas+modificaciones+sin_cambio),
 CHECK(filas_anteriores=modificaciones+sin_cambio+vencimientos)
);
COMMENT ON TABLE ctl.sube_bitacora_cambios_diarios IS 'Detalles por día de negocio y fuente de cargas confirmadas. Compara la clave de negocio y el hash REF antes de reconstruir el día; no cuenta cambios de linaje como modificaciones.';
COMMENT ON COLUMN ctl.sube_bitacora_cambios_diarios.id_ejecucion IS 'Ejecución asociada a la medición.';
COMMENT ON COLUMN ctl.sube_bitacora_cambios_diarios.fuente IS 'Usos o tarjetas; nunca mezclar sus métricas de negocio.';
COMMENT ON COLUMN ctl.sube_bitacora_cambios_diarios.fecha_transporte IS 'Día del registro afectado, no fecha de carga.';
COMMENT ON COLUMN ctl.sube_bitacora_cambios_diarios.clase IS 'NUEVO posterior al máximo previo, REVISION de día existente, ALTA_TARDIA en día histórico ausente, VENCIDO por retención.';
COMMENT ON COLUMN ctl.sube_bitacora_cambios_diarios.antiguedad_dias IS 'Diferencia entre último día común de origen y fecha de transporte; mide profundidad de la revisión.';
COMMENT ON COLUMN ctl.sube_bitacora_cambios_diarios.filas_anteriores IS 'Cantidad de hechos anteriores en el día.';
COMMENT ON COLUMN ctl.sube_bitacora_cambios_diarios.filas_nuevas IS 'Cantidad de hechos en la foto nueva del día, cero si vence.';
COMMENT ON COLUMN ctl.sube_bitacora_cambios_diarios.altas IS 'Claves nuevas respecto a la foto del día anterior al procesamiento.';
COMMENT ON COLUMN ctl.sube_bitacora_cambios_diarios.modificaciones IS 'Claves existentes cuyo hash de contenido cambió.';
COMMENT ON COLUMN ctl.sube_bitacora_cambios_diarios.sin_cambio IS 'Claves existentes con igual hash aunque se reconstruya el día.';
COMMENT ON COLUMN ctl.sube_bitacora_cambios_diarios.vencimientos IS 'Claves retiradas exclusivamente por retención anual; una baja del origen dentro de la ventana aborta.';
CREATE OR REPLACE VIEW ctl.vw_sube_patron_correcciones AS
SELECT c.fuente, CASE WHEN c.antiguedad_dias<=7 THEN '00-07'
 WHEN c.antiguedad_dias<=30 THEN '08-30' WHEN c.antiguedad_dias<=90 THEN '31-90'
 WHEN c.antiguedad_dias<=180 THEN '91-180' ELSE '181+' END AS rango_antiguedad,
 count(*) AS dias_fuente_con_novedades,
 sum(c.modificaciones) AS modificaciones,
 sum(c.altas) FILTER (WHERE c.clase IN ('REVISION','ALTA_TARDIA')) AS altas_historicas,
 max(c.antiguedad_dias) AS antiguedad_maxima
FROM ctl.sube_bitacora_cambios_diarios c
JOIN ctl.sube_bitacora_ejecuciones e ON e.id_ejecucion=c.id_ejecucion AND e.estado='OK'
WHERE c.modificaciones>0 OR (c.altas>0 AND c.clase IN ('REVISION','ALTA_TARDIA'))
GROUP BY c.fuente,rango_antiguedad;
COMMENT ON VIEW ctl.vw_sube_patron_correcciones IS 'Distribución de revisiones lógicas y altas históricas, excluye altas del día corriente y vencimientos.';
COMMENT ON COLUMN ctl.vw_sube_patron_correcciones.fuente IS 'Origen lógico: usos o tarjetas.';
COMMENT ON COLUMN ctl.vw_sube_patron_correcciones.rango_antiguedad IS 'Rango en días respecto al último día común de cada versión.';
COMMENT ON COLUMN ctl.vw_sube_patron_correcciones.dias_fuente_con_novedades IS 'Cantidad de observaciones de días con cambios históricos.';
COMMENT ON COLUMN ctl.vw_sube_patron_correcciones.modificaciones IS 'Suma de claves existentes que cambiaron.';
COMMENT ON COLUMN ctl.vw_sube_patron_correcciones.altas_historicas IS 'Suma de claves agregadas a fechas históricas, NULL si ninguna.';
COMMENT ON COLUMN ctl.vw_sube_patron_correcciones.antiguedad_maxima IS 'Mayor antigüedad observada en el rango.';
GRANT SELECT,INSERT,UPDATE ON ctl.sube_bitacora_ejecuciones TO sube_etl;
GRANT SELECT,INSERT ON ctl.sube_bitacora_cambios_diarios TO sube_etl;
GRANT SELECT ON ctl.vw_sube_patron_correcciones TO sube_etl;
