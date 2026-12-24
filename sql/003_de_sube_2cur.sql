-- DESARROLLO | 2CUR | DDL y comentarios
BEGIN;

CREATE SCHEMA IF NOT EXISTS de_sube_2cur;

COMMENT ON SCHEMA de_sube_2cur IS 'Capa curada de SUBE en desarrollo: normalización, tipificación y trazabilidad por lote.';

CREATE TABLE IF NOT EXISTS de_sube_2cur.transporte_sube_usos (
    fecha_transporte date NOT NULL,
    nombre_empresa varchar(128) NOT NULL,
    linea varchar(64) NOT NULL,
    amba boolean NOT NULL,
    tipo_transporte varchar(16) NOT NULL CHECK (tipo_transporte IN ('COLECTIVO','TREN','SUBTE','LANCHAS')),
    jurisdiccion varchar(16),
    provincia varchar(32),
    municipio varchar(64),
    cantidad bigint NOT NULL CHECK (cantidad>=0),
    dato_preliminar boolean NOT NULL,
    fecha_proceso varchar(8) NOT NULL CHECK (fecha_proceso ~ '^[0-9]{8}$'),
    id_lote uuid NOT NULL,
    nro_fila bigint NOT NULL CHECK (nro_fila>0),
    id_servicio varchar(64) NOT NULL CHECK (id_servicio ~ '^[0-9a-f]{64}$'),
    flag_revision boolean NOT NULL,
    motivo_revision varchar(64),
    PRIMARY KEY (id_lote,nro_fila),
    CHECK (flag_revision = (motivo_revision IS NOT NULL))
);

COMMENT ON TABLE de_sube_2cur.transporte_sube_usos IS 'Usos diarios SUBE tipificados y normalizados, una fila por registro de origen y lote; conserva preliminares, definitivos y casos en revisión.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.fecha_transporte IS 'Fecha de negocio del campo dia_transporte de 1RAW, convertida a DATE.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.nombre_empresa IS 'Empresa informada, normalizada NFC, espacios y mayúsculas; no identifica por sí sola una entidad legal.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.linea IS 'Línea o servicio informado; texto normalizado, sin convertir a número para conservar códigos.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.amba IS 'TRUE si corresponde al AMBA según el indicador SI de origen; FALSE si NO.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.tipo_transporte IS 'Modo de transporte normalizado: COLECTIVO, TREN, SUBTE o LANCHAS.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.jurisdiccion IS 'Jurisdicción informada; vacío de origen se conserva como NULL. No inferir geografía.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.provincia IS 'Provincia o código de jurisdicción original normalizado; JN no representa provincia y vacío se convierte a NULL.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.municipio IS 'Municipio o código de origen; SD y SN no son municipios reales, vacío se convierte a NULL.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.cantidad IS 'Cantidad de transacciones de uso netas informadas, BIGINT no negativo; cero válido.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.dato_preliminar IS 'TRUE para SI preliminar; FALSE para NO definitivo, según indicador de origen.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.fecha_proceso IS 'Fecha de ingesta del lote en formato YYYYMMDD, no fecha de viaje.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.id_lote IS 'UUID del lote de prelanding y 1RAW; parte de clave física y trazabilidad.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.nro_fila IS 'Ordinal de fila dentro del lote RAW; BIGINT, parte de clave física y trazabilidad.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.id_servicio IS 'SHA-256 hexadecimal del arreglo JSONB canónico de empresa, línea, AMBA, tipo, jurisdicción, provincia y municipio normalizados; no es un ID oficial.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.flag_revision IS 'TRUE si en el lote la fecha, empresa y línea agrupa preliminares y definitivos en jurisdicciones distintas; no implica duplicado confirmado.';

COMMENT ON COLUMN de_sube_2cur.transporte_sube_usos.motivo_revision IS 'Código de incidencia si flag_revision es TRUE, NULL en caso contrario; no ordena descartar registros.';

GRANT USAGE ON SCHEMA de_sube_2cur TO sube_etl;

GRANT SELECT,INSERT ON TABLE de_sube_2cur.transporte_sube_usos TO sube_etl;

COMMIT;
