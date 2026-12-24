-- DESA | nuevas fuentes RAW y manifiesto de calendario
BEGIN;

CREATE TABLE IF NOT EXISTS ctl.control_archivos_calendario (
id_lote UUID PRIMARY KEY,sha256 CHAR(64) NOT NULL UNIQUE CHECK(sha256 ~ '^[0-9a-f]{64}$'),
anio_fuente SMALLINT NOT NULL,nombre_archivo TEXT NOT NULL,url_origen TEXT NOT NULL,
fecha_proceso DATE NOT NULL,ts_actualizacion TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
tamano_bytes BIGINT NOT NULL CHECK(tamano_bytes>0),cantidad_registros BIGINT NOT NULL CHECK(cantidad_registros>0),
fecha_evento_desde DATE NOT NULL,fecha_evento_hasta DATE NOT NULL,bucket TEXT NOT NULL,object_key TEXT NOT NULL,
estado TEXT NOT NULL CHECK(estado='VERIFICADO'),UNIQUE(bucket,object_key),CHECK(fecha_evento_desde<=fecha_evento_hasta)
);

COMMENT ON TABLE ctl.control_archivos_calendario IS 'Manifiesto de catálogos oficiales de calendario; permite eventos fuera del año nominal.';

COMMENT ON COLUMN ctl.control_archivos_calendario.id_lote IS 'UUID de la copia verificada de calendario.';

COMMENT ON COLUMN ctl.control_archivos_calendario.sha256 IS 'SHA-256 del JSON original, identifica la versión.';

COMMENT ON COLUMN ctl.control_archivos_calendario.anio_fuente IS 'Año nominal declarado por temporalCoverage; pueden aparecer eventos de otros años.';

COMMENT ON COLUMN ctl.control_archivos_calendario.nombre_archivo IS 'Nombre de archivo original.';

COMMENT ON COLUMN ctl.control_archivos_calendario.url_origen IS 'URL pública del recurso JSON oficial.';

COMMENT ON COLUMN ctl.control_archivos_calendario.fecha_proceso IS 'Fecha local de verificación e ingesta.';

COMMENT ON COLUMN ctl.control_archivos_calendario.ts_actualizacion IS 'Marca temporal de registro del manifiesto.';

COMMENT ON COLUMN ctl.control_archivos_calendario.tamano_bytes IS 'Cantidad de bytes exacta del archivo original.';

COMMENT ON COLUMN ctl.control_archivos_calendario.cantidad_registros IS 'Cantidad de elementos itemListElement; incluye todos los eventos.';

COMMENT ON COLUMN ctl.control_archivos_calendario.fecha_evento_desde IS 'Mínima fecha startDate observada, no restringida al año nominal.';

COMMENT ON COLUMN ctl.control_archivos_calendario.fecha_evento_hasta IS 'Máxima fecha startDate observada, no restringida al año nominal.';

COMMENT ON COLUMN ctl.control_archivos_calendario.bucket IS 'Bucket privado del original.';

COMMENT ON COLUMN ctl.control_archivos_calendario.object_key IS 'Clave inmutable por año nominal y SHA-256.';

COMMENT ON COLUMN ctl.control_archivos_calendario.estado IS 'VERIFICADO cuando el tamaño y digest coinciden con la copia recuperada.';

CREATE TABLE IF NOT EXISTS de_sube_1raw.transporte_sube_tarjetas (dia_transporte TEXT NOT NULL, amba TEXT NOT NULL, motivo_atsf TEXT NOT NULL, genero TEXT NOT NULL, tipo_transporte TEXT NOT NULL, cant_trj TEXT NOT NULL, dato_preliminar TEXT NOT NULL, fecha_proceso TEXT NOT NULL, id_lote TEXT NOT NULL, nro_fila TEXT NOT NULL, PRIMARY KEY(id_lote,nro_fila));

COMMENT ON TABLE de_sube_1raw.transporte_sube_tarjetas IS 'Tarjetas SUBE por día, AMBA, motivo ATSF, género y modo; fuente CSV sin tipificar, conserva cada fila y TOTAL.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_tarjetas.dia_transporte IS 'Día de transporte informado, sin conversión.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_tarjetas.amba IS 'Indicador AMBA SI/NO original.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_tarjetas.motivo_atsf IS 'Motivo del Atributo Social Federal informado; vacío conservado, no se infiere su significado.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_tarjetas.genero IS 'Género informado; F, M, X o vacío observados. El diccionario no documenta X.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_tarjetas.tipo_transporte IS 'Modo original, incluido TOTAL; TOTAL no es aditivo con los modos.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_tarjetas.cant_trj IS 'Cantidad original de tarjetas únicas por combinación reportada, no cantidad de transacciones.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_tarjetas.dato_preliminar IS 'Indicador original SI/NO de dato preliminar.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_tarjetas.fecha_proceso IS 'Fecha local del proceso de ingesta, YYYYMMDD, como texto.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_tarjetas.id_lote IS 'UUID de la versión verificada de PRELANDING, almacenado como texto.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_tarjetas.nro_fila IS 'Ordinal de registro dentro del archivo, texto de nueve dígitos; parte de PK física.';

GRANT SELECT,INSERT ON de_sube_1raw.transporte_sube_tarjetas TO sube_etl;

CREATE TABLE IF NOT EXISTS de_sube_1raw.calendario_feriados (fecha_evento TEXT NOT NULL, nombre_evento TEXT NOT NULL, descripcion_evento TEXT NOT NULL, tipo_evento TEXT NOT NULL, ubicacion_nombre TEXT NOT NULL, ubicacion_tipo TEXT NOT NULL, fecha_actualizacion_fuente TEXT NOT NULL, anio_fuente TEXT NOT NULL, json_evento TEXT NOT NULL, fecha_proceso TEXT NOT NULL, id_lote TEXT NOT NULL, nro_fila TEXT NOT NULL, PRIMARY KEY(id_lote,nro_fila));

COMMENT ON TABLE de_sube_1raw.calendario_feriados IS 'Eventos del calendario oficial JSON, sin tipificación; una fila por elemento de origen y lote.';

COMMENT ON COLUMN de_sube_1raw.calendario_feriados.fecha_evento IS 'startDate del evento del JSON oficial, como texto.';

COMMENT ON COLUMN de_sube_1raw.calendario_feriados.nombre_evento IS 'name del evento, preservado tal como se extrajo.';

COMMENT ON COLUMN de_sube_1raw.calendario_feriados.descripcion_evento IS 'description del evento; si la propiedad no existe, se guarda texto vacío y json_evento conserva la ausencia.';

COMMENT ON COLUMN de_sube_1raw.calendario_feriados.tipo_evento IS 'additionalProperty.value del evento, como texto.';

COMMENT ON COLUMN de_sube_1raw.calendario_feriados.ubicacion_nombre IS 'location.name literal del evento; puede decir Argentina aun en feriados locales.';

COMMENT ON COLUMN de_sube_1raw.calendario_feriados.ubicacion_tipo IS 'location.@type literal del evento.';

COMMENT ON COLUMN de_sube_1raw.calendario_feriados.fecha_actualizacion_fuente IS 'dateModified del documento oficial, no fecha de carga.';

COMMENT ON COLUMN de_sube_1raw.calendario_feriados.anio_fuente IS 'temporalCoverage del documento, no necesariamente año de cada evento.';

COMMENT ON COLUMN de_sube_1raw.calendario_feriados.json_evento IS 'Representación JSON del itemListElement completo; archivo byte a byte conservado en PRELANDING.';

COMMENT ON COLUMN de_sube_1raw.calendario_feriados.fecha_proceso IS 'Fecha local del proceso de ingesta, YYYYMMDD, como texto.';

COMMENT ON COLUMN de_sube_1raw.calendario_feriados.id_lote IS 'UUID de la versión verificada de PRELANDING, almacenado como texto.';

COMMENT ON COLUMN de_sube_1raw.calendario_feriados.nro_fila IS 'Ordinal de registro dentro del archivo, texto de nueve dígitos; parte de PK física.';

GRANT SELECT,INSERT ON de_sube_1raw.calendario_feriados TO sube_etl;

GRANT SELECT,INSERT ON ctl.control_archivos_calendario TO sube_etl;

COMMIT;
