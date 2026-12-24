-- DESA: ejecutar como propietario. No realizar este DDL en PROD.
BEGIN;
CREATE SCHEMA IF NOT EXISTS de_sube_1raw AUTHORIZATION sube_owner;

CREATE TABLE IF NOT EXISTS de_sube_1raw.transporte_sube_usos (
 dia_transporte TEXT NOT NULL,
 nombre_empresa TEXT NOT NULL,
 linea TEXT NOT NULL,
 amba TEXT NOT NULL,
 tipo_transporte TEXT NOT NULL,
 jurisdiccion TEXT NOT NULL,
 provincia TEXT NOT NULL,
 municipio TEXT NOT NULL,
 cantidad TEXT NOT NULL,
 dato_preliminar TEXT NOT NULL,
 fecha_proceso TEXT NOT NULL,
 id_lote TEXT NOT NULL,
 nro_fila TEXT NOT NULL,
 PRIMARY KEY (id_lote,nro_fila),
 CHECK (fecha_proceso ~ '^[0-9]{8}$'),
 CHECK (nro_fila ~ '^[0-9]{9}$')
);

COMMENT ON TABLE de_sube_1raw.transporte_sube_usos IS 'Capa 1RAW DESA: una fila por registro del CSV oficial, vinculada al lote verificado. Todos los campos se almacenan como TEXT, sin cast ni limpieza de los valores fuente. La copia original vive en PRELANDING.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_usos.dia_transporte IS 'Fecha de transporte recibida en DIA_TRANSPORTE, sin conversión: YYYY-MM-DD como texto.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_usos.nombre_empresa IS 'Nombre de empresa de transporte recibido en NOMBRE_EMPRESA. Se preservan espacios, acentos y mayúsculas.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_usos.linea IS 'Código o descripción de LINEA original, incluidos ceros y espacios.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_usos.amba IS 'Indicador AMBA original SI/NO, sin convertir.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_usos.tipo_transporte IS 'Tipo de transporte original del CSV.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_usos.jurisdiccion IS 'Jurisdicción original; el campo vacío se mantiene como cadena vacía.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_usos.provincia IS 'Provincia o código especial original, incluyendo JN y cadena vacía.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_usos.municipio IS 'Municipio o código original SD/SN, incluyendo cadena vacía.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_usos.cantidad IS 'Cantidad de operaciones/sube netas del origen, como texto sin casteo.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_usos.dato_preliminar IS 'Marca original SI/NO sobre dato preliminar.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_usos.fecha_proceso IS 'Fecha de incorporación del lote en Argentina, texto YYYYMMDD. No es fecha de negocio.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_usos.id_lote IS 'Identificador del lote verificado en ctl.control_archivos, representado como texto.';

COMMENT ON COLUMN de_sube_1raw.transporte_sube_usos.nro_fila IS 'Posición ordinal de registro CSV, sin encabezado, representada como texto de nueve dígitos.';

GRANT USAGE ON SCHEMA de_sube_1raw TO sube_etl;

GRANT SELECT, INSERT ON TABLE de_sube_1raw.transporte_sube_usos TO sube_etl;

ALTER DEFAULT PRIVILEGES FOR ROLE sube_owner IN SCHEMA de_sube_1raw GRANT SELECT, INSERT ON TABLES TO sube_etl;

COMMENT ON TABLE ctl.control_archivos IS 'Manifiesto de PRELANDING de SUBE: una fila por contenido CSV original verificado, identificado por SHA-256. Permite conciliar, trazar revisiones y evitar reprocesos duplicados.';
COMMENT ON COLUMN ctl.control_archivos.object_key IS 'Clave S3 inmutable de la versión original en PRELANDING; incluye año de origen y SHA-256.';
COMMENT ON COLUMN ctl.control_archivos.fecha_proceso IS 'Fecha local de Argentina en que se incorpora por primera vez la versión a PRELANDING; no identifica la fecha de negocio.';
COMMENT ON COLUMN ctl.control_archivos.ts_actualizacion IS 'Instante TIMESTAMPTZ de la última actualización del manifiesto, almacenado en UTC.';
COMMIT;
