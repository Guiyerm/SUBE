-- Ejecutar como propietario únicamente en la rama de desarrollo.
BEGIN;
CREATE TABLE IF NOT EXISTS ctl.control_archivos (
 id_lote UUID PRIMARY KEY,
 sha256 CHAR(64) NOT NULL UNIQUE CHECK (sha256 ~ '^[0-9a-f]{64}$'),
 anio_origen SMALLINT NOT NULL CHECK (anio_origen BETWEEN 2020 AND 2100),
 nombre_archivo TEXT NOT NULL,
 url_origen TEXT NOT NULL,
 fecha_proceso DATE NOT NULL,
 ts_actualizacion TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
 tamano_bytes BIGINT NOT NULL CHECK (tamano_bytes > 0),
 cantidad_registros BIGINT NOT NULL CHECK (cantidad_registros > 0),
 fecha_transporte_desde DATE NOT NULL,
 fecha_transporte_hasta DATE NOT NULL,
 bucket TEXT NOT NULL,
 object_key TEXT NOT NULL,
 estado TEXT NOT NULL CHECK (estado = 'VERIFICADO'),
 UNIQUE (bucket, object_key),
 CHECK (fecha_transporte_desde <= fecha_transporte_hasta),
 CHECK (EXTRACT(YEAR FROM fecha_transporte_desde) = anio_origen AND EXTRACT(YEAR FROM fecha_transporte_hasta) = anio_origen)
);

COMMENT ON TABLE ctl.control_archivos IS 'Manifiesto RAW de SUBE: una fila por contenido CSV original verificado, identificado por SHA-256. Permite conciliar, trazar revisiones y evitar reprocesos duplicados.';

COMMENT ON COLUMN ctl.control_archivos.id_lote IS 'Identificador UUID del lote recibido y verificado; enlaza el archivo con controles y futuras capas.';

COMMENT ON COLUMN ctl.control_archivos.sha256 IS 'Digest SHA-256 hexadecimal del contenido original completo; unicidad e identidad de la versión.';

COMMENT ON COLUMN ctl.control_archivos.anio_origen IS 'Año calendario del recurso SUBE informado en las fechas de transporte.';

COMMENT ON COLUMN ctl.control_archivos.nombre_archivo IS 'Nombre original del archivo recibido del publicador.';

COMMENT ON COLUMN ctl.control_archivos.url_origen IS 'URL oficial del recurso CSV SUBE que identifica la procedencia; el contenido puede cambiar.';

COMMENT ON COLUMN ctl.control_archivos.fecha_proceso IS 'Fecha local de Argentina en la que se verificó e incorporó por primera vez esta versión a RAW; no identifica la fecha de negocio.';

COMMENT ON COLUMN ctl.control_archivos.ts_actualizacion IS 'Instante UTC representado como TIMESTAMPTZ de la inserción verificada del manifiesto.';

COMMENT ON COLUMN ctl.control_archivos.tamano_bytes IS 'Cantidad exacta de bytes del objeto CSV original.';

COMMENT ON COLUMN ctl.control_archivos.cantidad_registros IS 'Cantidad de registros CSV, excluyendo el encabezado.';

COMMENT ON COLUMN ctl.control_archivos.fecha_transporte_desde IS 'Mínima fecha de negocio DIA_TRANSPORTE observada en este archivo.';

COMMENT ON COLUMN ctl.control_archivos.fecha_transporte_hasta IS 'Máxima fecha de negocio DIA_TRANSPORTE observada en este archivo.';

COMMENT ON COLUMN ctl.control_archivos.bucket IS 'Nombre del bucket privado que almacena la versión original.';

COMMENT ON COLUMN ctl.control_archivos.object_key IS 'Clave S3 inmutable de la versión, incluye año de origen y SHA-256.';

COMMENT ON COLUMN ctl.control_archivos.estado IS 'VERIFICADO indica que tamaño y SHA-256 del objeto recuperado coincidieron con el archivo original; los fallos no se registran como carga exitosa.';
COMMIT;
