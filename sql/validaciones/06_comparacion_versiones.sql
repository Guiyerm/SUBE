-- Validar ambos lotes antes de interpretar diferencias; debe devolver dos filas con estado VERIFICADO, filas=manifiesto.
WITH parametros AS (SELECT '9ac94814-5599-4e93-9666-f0c84afab8c1'::uuid lote_anterior,'9ac94814-5599-4e93-9666-f0c84afab8c1'::uuid lote_nuevo), lotes AS (SELECT 'ANTERIOR' version,lote_anterior id_lote FROM parametros UNION ALL SELECT 'NUEVO',lote_nuevo FROM parametros)
SELECT l.version,l.id_lote,m.estado,m.cantidad_registros, (SELECT count(*) FROM de_sube_2cur.transporte_sube_usos s WHERE s.id_lote=l.id_lote) filas_cur FROM lotes l LEFT JOIN ctl.control_archivos m ON m.id_lote=l.id_lote AND m.nombre_archivo='dat-ab-usos-2026.csv' ORDER BY l.version;
-- DESA | Comparación no destructiva de dos versiones de usos.
-- Los UUID se refieren a lotes VERIFICADO. La ejecución inicial usa el mismo lote
-- en ambos lados como prueba de identidad, NO como evidencia de actualización.
-- Cuando exista un nuevo archivo con SHA distinto y CUR validada, fijar los dos UUID
-- en una sola fila de parámetros y comparar, incluyendo fechas históricas.
WITH parametros AS (
 SELECT '9ac94814-5599-4e93-9666-f0c84afab8c1'::uuid lote_anterior,'9ac94814-5599-4e93-9666-f0c84afab8c1'::uuid lote_nuevo
), anterior AS (
 SELECT s.fecha_transporte,s.id_servicio,s.nombre_empresa,s.linea,s.jurisdiccion,s.cantidad,s.dato_preliminar,s.flag_revision,s.motivo_revision
 FROM de_sube_2cur.transporte_sube_usos s CROSS JOIN parametros p
 INNER JOIN ctl.control_archivos m ON m.id_lote=p.lote_anterior AND m.estado='VERIFICADO'
 WHERE s.id_lote=p.lote_anterior
), nuevo AS (
 SELECT s.fecha_transporte,s.id_servicio,s.nombre_empresa,s.linea,s.jurisdiccion,s.cantidad,s.dato_preliminar,s.flag_revision,s.motivo_revision
 FROM de_sube_2cur.transporte_sube_usos s CROSS JOIN parametros p
 INNER JOIN ctl.control_archivos m ON m.id_lote=p.lote_nuevo AND m.estado='VERIFICADO'
 WHERE s.id_lote=p.lote_nuevo
), comparacion AS (
 SELECT coalesce(a.fecha_transporte,n.fecha_transporte) fecha_transporte,
 coalesce(a.id_servicio,n.id_servicio) id_servicio,
 CASE WHEN a.id_servicio IS NULL THEN 'NUEVO'
      WHEN n.id_servicio IS NULL THEN 'AUSENTE_REVISAR'
      WHEN (a.cantidad,a.dato_preliminar,a.flag_revision,a.motivo_revision) IS DISTINCT FROM (n.cantidad,n.dato_preliminar,n.flag_revision,n.motivo_revision) THEN 'MODIFICADO'
      ELSE 'SIN_CAMBIO' END estado,
 coalesce(a.cantidad,0) cantidad_anterior,coalesce(n.cantidad,0) cantidad_nueva
 FROM anterior a FULL JOIN nuevo n ON a.fecha_transporte=n.fecha_transporte AND a.id_servicio=n.id_servicio
)
SELECT estado,count(*) filas,sum(cantidad_anterior) cantidad_anterior,sum(cantidad_nueva) cantidad_nueva FROM comparacion GROUP BY estado ORDER BY estado;

-- Validar ambos lotes antes de interpretar diferencias; debe devolver dos filas con estado VERIFICADO, filas=manifiesto.
WITH parametros AS (SELECT 'cfdc4426-ecb6-436f-bcf9-531008b3d3fb'::uuid lote_anterior,'cfdc4426-ecb6-436f-bcf9-531008b3d3fb'::uuid lote_nuevo), lotes AS (SELECT 'ANTERIOR' version,lote_anterior id_lote FROM parametros UNION ALL SELECT 'NUEVO',lote_nuevo FROM parametros)
SELECT l.version,l.id_lote,m.estado,m.cantidad_registros, (SELECT count(*) FROM de_sube_2cur.transporte_sube_tarjetas s WHERE s.id_lote=l.id_lote) filas_cur FROM lotes l LEFT JOIN ctl.control_archivos m ON m.id_lote=l.id_lote AND m.nombre_archivo='dat-ab-usuarios-2026.csv' ORDER BY l.version;
-- DESA | Comparar dos lotes de tarjetas sin mezclar con usos.
WITH parametros AS (
 SELECT 'cfdc4426-ecb6-436f-bcf9-531008b3d3fb'::uuid lote_anterior,'cfdc4426-ecb6-436f-bcf9-531008b3d3fb'::uuid lote_nuevo
), anterior AS (
 SELECT s.fecha_transporte,s.amba,s.motivo_atsf,s.genero,s.tipo_transporte,s.cant_trj,s.dato_preliminar,s.flag_total_supera_modos,s.flag_modos_incompletos,s.flag_genero_no_documentado
 FROM de_sube_2cur.transporte_sube_tarjetas s CROSS JOIN parametros p
 INNER JOIN ctl.control_archivos m ON m.id_lote=p.lote_anterior AND m.estado='VERIFICADO'
 WHERE s.id_lote=p.lote_anterior
), nuevo AS (
 SELECT s.fecha_transporte,s.amba,s.motivo_atsf,s.genero,s.tipo_transporte,s.cant_trj,s.dato_preliminar,s.flag_total_supera_modos,s.flag_modos_incompletos,s.flag_genero_no_documentado
 FROM de_sube_2cur.transporte_sube_tarjetas s CROSS JOIN parametros p
 INNER JOIN ctl.control_archivos m ON m.id_lote=p.lote_nuevo AND m.estado='VERIFICADO'
 WHERE s.id_lote=p.lote_nuevo
), comparacion AS (
 SELECT coalesce(a.tipo_transporte,n.tipo_transporte) tipo_transporte,
 CASE WHEN a.fecha_transporte IS NULL THEN 'NUEVO' WHEN n.fecha_transporte IS NULL THEN 'AUSENTE_REVISAR'
 WHEN (a.cant_trj,a.dato_preliminar,a.flag_total_supera_modos,a.flag_modos_incompletos,a.flag_genero_no_documentado) IS DISTINCT FROM (n.cant_trj,n.dato_preliminar,n.flag_total_supera_modos,n.flag_modos_incompletos,n.flag_genero_no_documentado) THEN 'MODIFICADO' ELSE 'SIN_CAMBIO' END estado,
 coalesce(a.cant_trj,0) tarjetas_anterior,coalesce(n.cant_trj,0) tarjetas_nueva
 FROM anterior a FULL JOIN nuevo n ON a.fecha_transporte=n.fecha_transporte AND a.amba=n.amba AND a.tipo_transporte=n.tipo_transporte
 AND a.motivo_atsf IS NOT DISTINCT FROM n.motivo_atsf AND a.genero IS NOT DISTINCT FROM n.genero
)
SELECT tipo_transporte,estado,count(*) filas,sum(tarjetas_anterior) tarjetas_anterior,sum(tarjetas_nueva) tarjetas_nueva FROM comparacion GROUP BY tipo_transporte,estado ORDER BY tipo_transporte,estado;
