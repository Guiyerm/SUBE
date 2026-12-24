"""Auditoría de ejecución y novedades lógicas. No abre conexiones ni escribe secretos."""
from __future__ import annotations
import hashlib
import json
from pathlib import Path
from uuid import UUID, uuid4

def lit(x): return "'" + str(x).replace("'","''") + "'"

def numero(x): return "NULL" if x is None else str(int(x))

def meta_carga(plan, origen, actual, archivos, mediciones=None):
    archivos_meta=[]
    for tipo, lista in archivos.items():
        for anio, archivo in lista:
            p=Path(archivo)
            with p.open("rb") as f:
                sha=hashlib.file_digest(f,"sha256").hexdigest()
            archivos_meta.append({"fuente":tipo,"anio":anio,"nombre":p.name,"sha256":sha,"bytes":p.stat().st_size})
    return {"id_ejecucion":str(uuid4()),"tipo_ejecucion":"CARGA",
        "inicio_ventana":str(plan["fecha_desde"]),"fin_ventana":str(plan["fecha_hasta"]),
        "fuentes":archivos_meta,"filas_origen":sum(n for d in origen.values() for n,_ in d.values()),
        "filas_raw_evaluadas":sum(n for d in actual.values() for n,_ in d.values()),
        "filas_delta":sum(v["filas_a_procesar"] for v in plan["fuentes"].values()),
        "filas_vencidas":sum(v["filas_a_vencer"] for v in plan["fuentes"].values()),
        "bytes_csv":sum(a["bytes"] for a in archivos_meta),**(mediciones or {})}

def inicio_sql(m):
    eid=str(UUID(m["id_ejecucion"]))
    tipo=m.get("tipo_ejecucion","CARGA")
    if tipo not in ("CARGA","DESCARGA","BASELINE"):raise ValueError("Tipo inválido")
    campos=["filas_origen","filas_raw_evaluadas","filas_delta","filas_vencidas","bytes_csv","duracion_perfil_ms","cpu_perfil_ms","rss_pico_kib","bytes_prelanding_antes","bytes_prelanding_despues","duracion_lectura_db_ms"]
    valores=",".join(numero(m.get(k)) for k in campos)
    return f"""INSERT INTO ctl.sube_bitacora_ejecuciones
(id_ejecucion,tipo_ejecucion,estado,fecha_desde,fecha_hasta,fuentes,{','.join(campos)},bytes_pg_antes)
VALUES ({lit(eid)},{lit(tipo)},'INICIADA',{lit(m['inicio_ventana']) if m.get('inicio_ventana') else 'NULL'},{lit(m['fin_ventana']) if m.get('fin_ventana') else 'NULL'},{lit(json.dumps(m.get('fuentes',[]),ensure_ascii=False))}::jsonb,{valores},pg_database_size(current_database()))
ON CONFLICT(id_ejecucion) DO NOTHING"""

def sql_inicio_tramo(m):
    return f"UPDATE ctl.sube_bitacora_ejecuciones SET ts_sql_inicio=clock_timestamp() WHERE id_ejecucion={lit(m['id_ejecucion'])} AND estado='INICIADA'"

def cierre_sql(m,estado):
    if estado not in ("OK","SIN_CAMBIOS","BASELINE"):raise ValueError("Estado inválido")
    return f"""UPDATE ctl.sube_bitacora_ejecuciones b SET
estado={lit(estado)},ts_fin=clock_timestamp(),bytes_pg_despues=pg_database_size(current_database()),
duracion_sql_ms=round(extract(epoch from (clock_timestamp()-ts_sql_inicio))*1000)::bigint,
duracion_total_ms=round(extract(epoch from (clock_timestamp()-ts_inicio))*1000)::bigint,
inserciones_bd=(SELECT coalesce(sum(n_tup_ins),0) FROM pg_stat_xact_user_tables WHERE schemaname IN ('de_sube_1raw','de_sube_2cur','de_sube_3ref','de_sube_datamart')),
actualizaciones_bd=(SELECT coalesce(sum(n_tup_upd),0) FROM pg_stat_xact_user_tables WHERE schemaname IN ('de_sube_1raw','de_sube_2cur','de_sube_3ref','de_sube_datamart')),
eliminaciones_bd=(SELECT coalesce(sum(n_tup_del),0) FROM pg_stat_xact_user_tables WHERE schemaname IN ('de_sube_1raw','de_sube_2cur','de_sube_3ref','de_sube_datamart'))
WHERE b.id_ejecucion={lit(m['id_ejecucion'])} AND b.estado='INICIADA'"""

def fallo_sql(m,etapa,codigo=None,detalle=None,estado="ERROR",duracion_sql_ms=None):
    """Llamar fuera de la transacción fallida. Pasar solo resumen saneado."""
    if estado not in ("ERROR","FUENTE_NO_DISPONIBLE"):raise ValueError("Estado inválido")
    eid=str(UUID(m["id_ejecucion"]))
    return f"""UPDATE ctl.sube_bitacora_ejecuciones SET estado={lit(estado)},ts_fin=clock_timestamp(),
duracion_total_ms=round(extract(epoch from (clock_timestamp()-ts_inicio))*1000)::bigint,
bytes_pg_despues=pg_database_size(current_database()),duracion_sql_ms={numero(duracion_sql_ms)},etapa_error={lit(etapa[:80])},
codigo_error={lit(codigo[:40]) if codigo else 'NULL'},detalle_error={lit(detalle[:500]) if detalle else 'NULL'}
WHERE id_ejecucion={lit(eid)} AND estado='INICIADA'"""

def cambios_sql(m,tipo,fact,clave,previo,cutoff):
    """Medir antes de borrar la foto anterior. Los hashes REF excluyen metadatos."""
    eid=lit(m["id_ejecucion"]);hasta=lit(m["fin_ventana"])
    maximo=lit(max(previo)) if previo else "NULL"
    return [
    f"""INSERT INTO ctl.sube_bitacora_cambios_diarios
(id_ejecucion,fuente,fecha_transporte,clase,antiguedad_dias,filas_anteriores,filas_nuevas,altas,modificaciones,sin_cambio,vencimientos)
WITH anterior AS (SELECT a.fecha_transporte,a.{clave},a.hash_registro FROM {fact} a JOIN tmp_cambio_{tipo} c ON c.fecha=a.fecha_transporte),
delta AS (SELECT fecha_transporte,{clave},hash_registro FROM tmp_fct_{tipo}),
comparacion AS (
 SELECT coalesce(a.fecha_transporte,d.fecha_transporte) fecha,
 a.{clave} clave_anterior,d.{clave} clave_delta,a.hash_registro hash_anterior,d.hash_registro hash_delta
 FROM anterior a FULL JOIN delta d ON a.fecha_transporte=d.fecha_transporte AND a.{clave}=d.{clave})
SELECT {eid},{lit(tipo)},fecha,
 CASE WHEN count(clave_anterior)>0 THEN 'REVISION'
      WHEN DATE {hasta}>=fecha AND fecha<={maximo}::date THEN 'ALTA_TARDIA' ELSE 'NUEVO' END,
 DATE {hasta}-fecha,count(clave_anterior),count(clave_delta),
 count(*) FILTER (WHERE clave_anterior IS NULL AND clave_delta IS NOT NULL),
 count(*) FILTER (WHERE clave_anterior IS NOT NULL AND clave_delta IS NOT NULL AND hash_anterior IS DISTINCT FROM hash_delta),
 count(*) FILTER (WHERE clave_anterior IS NOT NULL AND clave_delta IS NOT NULL AND hash_anterior IS NOT DISTINCT FROM hash_delta),0
FROM comparacion GROUP BY fecha""",
    f"""INSERT INTO ctl.sube_bitacora_cambios_diarios
(id_ejecucion,fuente,fecha_transporte,clase,antiguedad_dias,filas_anteriores,filas_nuevas,altas,modificaciones,sin_cambio,vencimientos)
SELECT {eid},{lit(tipo)},fecha_transporte,'VENCIDO',DATE {hasta}-fecha_transporte,count(*),0,0,0,0,count(*)
FROM {fact} WHERE fecha_transporte < DATE {lit(cutoff)} GROUP BY fecha_transporte"""
    ]
