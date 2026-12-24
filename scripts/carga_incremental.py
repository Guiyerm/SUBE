"""Carga incremental SUBE en DESA. Preparación local; transacción SQL ejecutable.
Requiere CSV originales y manifiestos previamente verificados en PRELANDING.
No crea credenciales ni da de baja ausentes dentro de la ventana.
"""
from __future__ import annotations
import csv
import hashlib
import json
import re
from pathlib import Path
from datetime import date
from uuid import UUID
from planificar_actualizacion import CAMPOS, hashes_csv, plan
from bitacora import meta_carga, inicio_sql, sql_inicio_tramo, cierre_sql, fallo_sql, cambios_sql

ROOT=Path(__file__).resolve().parents[1]
CAP_BYTES=900*1024**2
MAX_DELTA=100_000

def lit(s):
    return "'" + str(s).replace("'","''") + "'"

def digest(path):
    with Path(path).open("rb") as f:
        return hashlib.file_digest(f,"sha256").hexdigest()

def assert_sql(cond, message):
    return f"DO $$ BEGIN IF NOT ({cond}) THEN RAISE EXCEPTION {lit(message)}; END IF; END $$"

def table(tipo, layer):
    return f"de_sube_{layer}.transporte_sube_{tipo}"

def cur_template(tipo):
    name="004_carga_de_sube_2cur.sql" if tipo=="usos" else "008_carga_de_sube_2cur_fuentes.sql"
    tx=(ROOT/"sql"/name).read_text()
    if tipo=="tarjetas":
        tx=tx[:tx.index("DO $$ DECLARE calidad record; BEGIN SELECT filas,invalidos INTO calidad FROM (SELECT count(*) AS filas,\ncount(*) FILTER")]
    tx=tx.replace("BEGIN;\n","",1).replace("\nCOMMIT;","")
    # Preserve the existing normalization and quality controls, now against staging.
    tx=tx.replace(table(tipo,"1raw"),"tmp_raw_"+tipo).replace(table(tipo,"2cur"),"tmp_cur_"+tipo)
    # All days from the input have already been selected. Different annual lots can coexist.
    tx=re.sub(r"\s+WHERE id_lote\s*=\s*'[0-9a-f-]{36}'","",tx)
    return tx.strip()

def fact_select(tipo):
    if tipo=="usos":
        return """SELECT fecha_transporte,id_servicio,cantidad,dato_preliminar,flag_revision,motivo_revision,fecha_proceso,id_lote,nro_fila,encode(sha256(convert_to(jsonb_build_array(cantidad,dato_preliminar,flag_revision,motivo_revision)::text,'UTF8')),'hex') hash_registro FROM tmp_cur_usos"""
    return """SELECT fecha_transporte,encode(sha256(convert_to(jsonb_build_array(amba,motivo_atsf,genero,tipo_transporte)::text,'UTF8')),'hex') id_segmento,cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos,fecha_proceso,id_lote,nro_fila,encode(sha256(convert_to(jsonb_build_array(cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos)::text,'UTF8')),'hex') hash_registro FROM tmp_cur_tarjetas"""

CUR_COLS={
 "usos":"fecha_transporte,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio,cantidad,dato_preliminar,fecha_proceso,id_lote,nro_fila,id_servicio,flag_revision,motivo_revision",
 "tarjetas":"fecha_transporte,amba,motivo_atsf,genero,tipo_transporte,cant_trj,dato_preliminar,fecha_proceso,id_lote,nro_fila,es_total,flag_total_supera_modos,flag_modos_incompletos,flag_genero_no_documentado",
}
FACT_COLS={
 "usos":"fecha_transporte,id_servicio,cantidad,dato_preliminar,flag_revision,motivo_revision,fecha_proceso,id_lote,nro_fila,hash_registro",
 "tarjetas":"fecha_transporte,id_segmento,cant_trj,dato_preliminar,flag_total_supera_modos,flag_modos_incompletos,fecha_proceso,id_lote,nro_fila,hash_registro",
}

# Dynamic DM statements use the already-reviewed seed queries and aggregates.
def dm_refresh():
    seed=(ROOT/"sql/013_carga_de_sube_datamart.sql").read_text()
    r=[]
    for m in re.finditer(r"WITH insertados AS \(INSERT INTO (de_sube_datamart\.\w+)\(([^\n]+)\)\n(SELECT [^\n]+)\nON CONFLICT\(([^)]+)\) DO NOTHING RETURNING 1\)",seed):
        target,cols,select,pk=m.groups()
        daily="fecha_transporte" in pk
        filtro=("fecha_transporte IN (SELECT fecha FROM tmp_fechas)" if daily else
                "date_trunc('month',fecha_transporte::timestamp)::date IN (SELECT mes FROM tmp_meses)")
        select=select.replace(" GROUP BY "," WHERE "+filtro+" GROUP BY ",1)
        cond="fecha_transporte IN (SELECT fecha FROM tmp_fechas)" if daily else "mes_inicio IN (SELECT mes FROM tmp_meses)"
        r += [f"DELETE FROM {target} WHERE {cond}",f"INSERT INTO {target} ({cols}) {select}"]
    if len(r)!=10: raise ValueError("Contrato DM cambió; revisar")
    return r

def sql_batch(origen, actual, archivos, manifiestos, mediciones=None):
    """archivos[tipo] = [(año,path)]; manifiestos[sha] contiene id_lote, fecha_proceso verificada.
    Se prepara sin escribir. Debe ejecutar el lote completo en una sesión/transacción.
    """
    p=plan(origen,actual)
    changes={t:set(p["fuentes"][t]["dias_nuevos"]+p["fuentes"][t]["dias_modificados"]) for t in CAMPOS}
    expired={t:set(p["fuentes"][t]["dias_vencidos"]) for t in CAMPOS}
    affected=set().union(*changes.values(),*expired.values())
    auditoria=meta_carga(p,origen,actual,archivos,mediciones)
    p["auditoria"]=auditoria
    base=["SELECT pg_advisory_xact_lock(hashtextextended('sube_actualizacion_diaria',0))",
          assert_sql("current_database()='sube'","Base incorrecta"),
          inicio_sql(auditoria),
          assert_sql(f"EXISTS (SELECT 1 FROM ctl.sube_bitacora_ejecuciones WHERE id_ejecucion={lit(auditoria['id_ejecucion'])} AND estado='INICIADA')","Ejecución ya finalizada"),
          sql_inicio_tramo(auditoria)]
    if not affected: return p,base+[cierre_sql(auditoria,"SIN_CAMBIOS")]
    n=sum(v["filas_a_procesar"] for v in p["fuentes"].values())
    if n>MAX_DELTA: raise ValueError("Delta grande; revisar capacidad y dividir en lotes validados")
    stmts=base+[assert_sql(f"pg_database_size(current_database())+{n*2048} < {CAP_BYTES}","Capacidad insuficiente para el delta"),
      "CREATE TEMP TABLE tmp_fechas(fecha date PRIMARY KEY) ON COMMIT DROP",
      "INSERT INTO tmp_fechas VALUES "+",".join(f"({lit(d)})" for d in sorted(affected)),
      "CREATE TEMP TABLE tmp_meses ON COMMIT DROP AS SELECT DISTINCT date_trunc('month',fecha::timestamp)::date mes FROM tmp_fechas"]
    for t in CAMPOS:
        raw,cur=table(t,"1raw"),table(t,"2cur")
        fact="de_sube_3ref.fct_"+t+"_diarios" if t=="usos" else "de_sube_3ref.fct_tarjetas_diarias"
        clave="id_servicio" if t=="usos" else "id_segmento"
        fechas=changes[t]|expired[t]
        if not fechas: continue
        cols=",".join(CAMPOS[t])
        raw_cols=cols+",fecha_proceso,id_lote,nro_fila"
        # Optimistic guard: compare exact count+content of all previously observed days.
        wanted=[(str(d),count,h) for d,(count,h) in sorted(actual[t].items())]
        vals=json.dumps(wanted)
        stmts += [
          f"LOCK TABLE {raw},{cur},{fact} IN SHARE ROW EXCLUSIVE MODE",
          f"CREATE TEMP TABLE tmp_baseline_{t} ON COMMIT DROP AS SELECT (a->>0)::date fecha,(a->>1)::bigint filas,a->>2 huella FROM jsonb_array_elements({lit(vals)}::jsonb) a",
          assert_sql(f"""NOT EXISTS (
             WITH h AS (SELECT dia_transporte::date fecha,encode(sha256(convert_to(concat_ws(chr(31),{cols}),'UTF8')),'hex') huella FROM {raw}),
             actual AS (SELECT fecha,count(*)::bigint filas,encode(sha256(convert_to(string_agg(huella,'' ORDER BY huella COLLATE "C"),'UTF8')),'hex') huella FROM h GROUP BY fecha)
             SELECT 1 FROM actual FULL JOIN tmp_baseline_{t} previo USING(fecha) WHERE actual.filas IS DISTINCT FROM previo.filas OR actual.huella IS DISTINCT FROM previo.huella)""","RAW cambió después del perfilado; recalcular delta"),
          f"CREATE TEMP TABLE tmp_raw_{t} (LIKE {raw} INCLUDING ALL) ON COMMIT DROP",
          f"CREATE TEMP TABLE tmp_cur_{t} (LIKE {cur} INCLUDING ALL) ON COMMIT DROP",
          f"CREATE TEMP TABLE tmp_cambio_{t}(fecha date PRIMARY KEY) ON COMMIT DROP"]
        if changes[t]:
            stmts.append(f"INSERT INTO tmp_cambio_{t} VALUES "+",".join(f"({lit(d)})" for d in sorted(changes[t])))
            records=[]
            for anio,path in archivos[t]:
                if not any(d.year==anio for d in changes[t]): continue
                sha=digest(path)
                meta=manifiestos[sha]
                lote=str(UUID(meta["id_lote"]))
                proceso=date.fromisoformat(meta["fecha_proceso"]).strftime("%Y%m%d")
                stmts.append(assert_sql(f"EXISTS (SELECT 1 FROM ctl.control_archivos WHERE id_lote={lit(lote)} AND sha256={lit(sha)} AND estado='VERIFICADO' AND fecha_proceso=to_date({lit(proceso)},'YYYYMMDD'))","Manifiesto de PRELANDING no verificado"))
                with Path(path).open(encoding="utf-8-sig",newline="") as f:
                    reader=csv.reader(f,strict=True);next(reader)
                    for i,row in enumerate(reader,1):
                        if date.fromisoformat(row[0]) in changes[t]:
                            records.append(row+[proceso,lote,str(i).zfill(9)])
            if len(records)!=p["fuentes"][t]["filas_a_procesar"]: raise ValueError("Conteo delta no coincide")
            for start in range(0,len(records),1000):
                lista=records[start:start+1000]
                allcols=cols+",fecha_proceso,id_lote,nro_fila"
                stmts.append(f"INSERT INTO tmp_raw_{t} ({allcols}) SELECT "+",".join("a->>"+str(i) for i in range(len(CAMPOS[t])+3))+f" FROM jsonb_array_elements({lit(json.dumps(lista,ensure_ascii=False))}::jsonb) a")
            # Compare staged exact per-day fingerprints to the input before transforming.
            expected=json.dumps([(str(d),*origen[t][d]) for d in sorted(changes[t])])
            stmts.append(assert_sql(f"""NOT EXISTS (
              WITH h AS (SELECT dia_transporte::date fecha,encode(sha256(convert_to(concat_ws(chr(31),{cols}),'UTF8')),'hex') huella FROM tmp_raw_{t}),
              actual AS (SELECT fecha,count(*)::bigint filas,encode(sha256(convert_to(string_agg(huella,'' ORDER BY huella COLLATE "C"),'UTF8')),'hex') huella FROM h GROUP BY fecha),
              esperado AS (SELECT (a->>0)::date fecha,(a->>1)::bigint filas,a->>2 huella FROM jsonb_array_elements({lit(expected)}::jsonb) a)
              SELECT 1 FROM actual FULL JOIN esperado USING(fecha) WHERE actual.filas IS DISTINCT FROM esperado.filas OR actual.huella IS DISTINCT FROM esperado.huella)""","Delta RAW no concilia con origen"))
            control, carga = cur_template(t).split("END $$;",1)
            stmts.extend([control+"END $$",carga.strip().rstrip(";")])
        stmts += [f"CREATE TEMP TABLE tmp_fct_{t} ON COMMIT DROP AS {fact_select(t)}",
                  assert_sql(f"(SELECT count(*) FROM tmp_raw_{t})=(SELECT count(*) FROM tmp_cur_{t}) AND (SELECT count(*) FROM tmp_cur_{t})=(SELECT count(*) FROM tmp_fct_{t})","Conteo de capas incoherente"),
                  assert_sql(f"NOT EXISTS (SELECT 1 FROM tmp_fct_{t} GROUP BY fecha_transporte,{clave} HAVING count(*)>1)","PK de negocio duplicada"),
                  assert_sql(f"NOT EXISTS (SELECT 1 FROM tmp_fct_{t} delta LEFT JOIN de_sube_3ref.dim_fecha d ON d.fecha=delta.fecha_transporte WHERE d.fecha IS NULL)","Falta calendario oficial"),
                  assert_sql(f"NOT EXISTS (SELECT 1 FROM {fact} anterior JOIN tmp_cambio_{t} f ON f.fecha=anterior.fecha_transporte LEFT JOIN tmp_fct_{t} delta USING(fecha_transporte,{clave}) WHERE delta.{clave} IS NULL)","Clave de negocio desapareció dentro de ventana: revisar corrección")]
        stmts += cambios_sql(auditoria,t,fact,clave,actual[t],p["fecha_desde"])
        if t=="usos":
            stmts.append("""INSERT INTO de_sube_3ref.dim_servicio (id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio,fecha_primera_observacion)
SELECT id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio,min(fecha_transporte) FROM tmp_cur_usos GROUP BY id_servicio,nombre_empresa,linea,amba,tipo_transporte,jurisdiccion,provincia,municipio
ON CONFLICT(id_servicio) DO NOTHING""")
        else:
            stmts.append("""INSERT INTO de_sube_3ref.dim_segmento_tarjeta (id_segmento,amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado)
SELECT encode(sha256(convert_to(jsonb_build_array(amba,motivo_atsf,genero,tipo_transporte)::text,'UTF8')),'hex'),amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado FROM tmp_cur_tarjetas GROUP BY amba,motivo_atsf,genero,tipo_transporte,es_total,flag_genero_no_documentado
ON CONFLICT(id_segmento) DO NOTHING""")
        cond=f"fecha_transporte < DATE {lit(p['fecha_desde'])} OR fecha_transporte IN (SELECT fecha FROM tmp_cambio_{t})"
        rawcond=f"dia_transporte::date < DATE {lit(p['fecha_desde'])} OR dia_transporte::date IN (SELECT fecha FROM tmp_cambio_{t})"
        stmts += [f"DELETE FROM {fact} WHERE {cond}", f"DELETE FROM {cur} WHERE {cond}", f"DELETE FROM {raw} WHERE {rawcond}",
          f"INSERT INTO {raw} ({raw_cols}) SELECT {raw_cols} FROM tmp_raw_{t}",f"INSERT INTO {cur} ({CUR_COLS[t]}) SELECT {CUR_COLS[t]} FROM tmp_cur_{t}",f"INSERT INTO {fact} ({FACT_COLS[t]}) SELECT {FACT_COLS[t]} FROM tmp_fct_{t}",
          assert_sql(f"NOT EXISTS (SELECT {FACT_COLS[t]} FROM tmp_fct_{t} EXCEPT SELECT {FACT_COLS[t]} FROM {fact})","Hechos delta no conciliados"),
          assert_sql(f"NOT EXISTS (SELECT 1 FROM {fact} WHERE fecha_transporte < DATE {lit(p['fecha_desde'])})","Persisten hechos vencidos"),
          assert_sql(f"(SELECT count(*) FROM {fact})=(SELECT count(*) FROM {cur}) AND (SELECT count(*) FROM {cur})=(SELECT count(*) FROM {raw})","Capas no conciliadas")]
    stmts += dm_refresh()
    for t,metric,fact,dm,dm_metric in [
      ("usos","cantidad","fct_usos_diarios","usos_diarios_modo_amba","cantidad_usos"),
      ("tarjetas","cant_trj","fct_tarjetas_diarias","tarjetas_diarias_modo_amba","tarjetas_dia_segmentadas")]:
        stmts.append(assert_sql(f"(SELECT coalesce(sum({metric}),0) FROM de_sube_3ref.{fact})=(SELECT coalesce(sum({dm_metric}),0) FROM de_sube_datamart.{dm})","DM diario no concilia"))
    for dm in ("usos_mensuales_servicio","usos_mensuales_jurisdiccion","usos_mensuales_tipo_dia"):
        stmts.append(assert_sql(f"(SELECT coalesce(sum(cantidad),0) FROM de_sube_3ref.fct_usos_diarios)=(SELECT coalesce(sum(cantidad_usos),0) FROM de_sube_datamart.{dm})","DM mensual no concilia"))
    stmts.append(assert_sql(f"pg_database_size(current_database()) < {CAP_BYTES}","Capacidad supera margen gratuito"))
    stmts.append(cierre_sql(auditoria,"OK"))
    return p,stmts


def run_from_files(files, db_hashes, manifests, out, sentencias_json=None, auditoria_json=None):
    """Genera SQL con la evidencia de planificación; no ejecuta escrituras."""
    import time,sys
    wall=time.perf_counter(); cpu=time.process_time()
    sources={t:{} for t in CAMPOS}
    for t in CAMPOS:
        for year,path in files[t]:
            h=hashes_csv(path,t,year)
            if sources[t].keys() & h.keys(): raise ValueError("Año repetido")
            sources[t].update(h)
    prior={t:{date.fromisoformat(r["fecha"]):(int(r["filas"]),r["huella"]) for r in db_hashes[t]} for t in CAMPOS}
    mediciones={"duracion_perfil_ms":round((time.perf_counter()-wall)*1000),"cpu_perfil_ms":round((time.process_time()-cpu)*1000)}
    if sys.platform.startswith("linux"):
        import resource
        mediciones["rss_pico_kib"]=resource.getrusage(resource.RUSAGE_SELF).ru_maxrss
    p,stmts=sql_batch(sources,prior,files,manifests,mediciones)
    if auditoria_json is not None:
        m=p["auditoria"]
        Path(auditoria_json).write_text(json.dumps({"meta":m,"inicio_sql":inicio_sql(m),"fallo_sql":fallo_sql(m,"SQL",detalle="La transacción no se confirmó. Consultar diagnóstico saneado.")},ensure_ascii=False),encoding="utf8")
    if sentencias_json is not None:
        Path(sentencias_json).write_text(json.dumps(stmts,ensure_ascii=False),encoding="utf8")
    if stmts:
        Path(out).write_text("BEGIN;\n"+";\n".join(stmts)+";\nCOMMIT;\n",encoding="utf8")
    else:
        Path(out).write_text("-- Sin cambios: no hay escrituras.\n",encoding="utf8")
    return p


if __name__=="__main__":
    import argparse
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--usos",type=Path,nargs="+",required=True)
    ap.add_argument("--tarjetas",type=Path,nargs="+",required=True)
    ap.add_argument("--huellas-db",type=Path,required=True)
    ap.add_argument("--manifiestos",type=Path,required=True)
    ap.add_argument("--sql-salida",type=Path,required=True)
    ap.add_argument("--sentencias-json",type=Path,help="Lista de sentencias para una transacción; no ejecutar separadamente")
    ap.add_argument("--auditoria-json",type=Path,help="SQL de alta previo y cierre en caso de rollback, para registrar fallas fuera de la transacción")
    a=ap.parse_args()
    files={t:[(int(re.search(r"(\d{4})\.csv$",p.name).group(1)),p) for p in getattr(a,t)] for t in CAMPOS}
    p=run_from_files(files,json.loads(a.huellas_db.read_text()),json.loads(a.manifiestos.read_text()),a.sql_salida,a.sentencias_json,a.auditoria_json)
    print(json.dumps(p,default=str,ensure_ascii=False,indent=2))
