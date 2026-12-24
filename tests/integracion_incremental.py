"""Integración aislada: únicamente PostgreSQL desechable de CI."""
import csv, os, tempfile, sys
from pathlib import Path
from datetime import date,timedelta
from uuid import uuid4
import psycopg
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
from carga_incremental import *
from planificar_actualizacion import leer_dias

def run():
    with psycopg.connect(os.environ["TEST_DATABASE_URL"],autocommit=True) as c, tempfile.TemporaryDirectory() as d:
        assert c.execute("SELECT current_database(),inet_server_addr()::text").fetchone()[0]=="sube"
        c.execute("CREATE SCHEMA ctl")
        c.execute("CREATE ROLE sube_owner")
        c.execute("CREATE ROLE sube_etl; CREATE ROLE sube_dashboard")
        for name in ["001_ctl_control_archivos.sql","002_de_sube_1raw.sql","003_de_sube_2cur.sql","005_de_sube_1raw_fuentes.sql","007_de_sube_2cur_fuentes.sql","009_de_sube_3ref.sql","011_de_sube_4con.sql","012_de_sube_datamart.sql","014_ctl_bitacoras.sql"]:
            c.execute((ROOT/"sql"/name).read_text())
        lote_cal=uuid4()
        c.execute("""INSERT INTO ctl.control_archivos_calendario
(id_lote,sha256,anio_fuente,nombre_archivo,url_origen,fecha_proceso,tamano_bytes,cantidad_registros,fecha_evento_desde,fecha_evento_hasta,bucket,object_key,estado) VALUES(%s,%s,2026,'fixture','fixture',CURRENT_DATE,1,1,'2025-12-22','2026-12-22','fixture','cal','VERIFICADO')""",(lote_cal,"0"*64))
        c.execute("""INSERT INTO de_sube_3ref.dim_fecha
SELECT f::date,extract(year from f)::smallint,extract(month from f)::smallint,extract(day from f)::smallint,extract(isodow from f)::smallint,extract(isodow from f) in (6,7),false,false,false,false,false,0,%s FROM generate_series('2025-12-22'::date,'2026-12-23'::date,interval '1 day') f""",(lote_cal,))
        meta={}
        def archivos(fin,correccion=False,baja=False):
            files={t:[] for t in CAMPOS};source={t:{} for t in CAMPOS}
            dias=[date(2025,12,22)+timedelta(days=i) for i in range((fin-date(2025,12,22)).days+1)]
            for tipo in CAMPOS:
                for anio in (2025,2026):
                    p=Path(d)/f"dat-ab-{'usos' if tipo=='usos' else 'usuarios'}-{anio}.csv"
                    with p.open("w",newline="",encoding="utf8") as f:
                        w=csv.writer(f);w.writerow(CAMPOS[tipo])
                        for day in [x for x in dias if x.year==anio]:
                            val=11 if correccion and day==date(2026,12,20) else 10
                            servicio="OTRA" if baja and day==date(2026,12,21) else "1"
                            row=[str(day),"EMPRESA",servicio,"SI","COLECTIVO","NACIONAL","JN","SD",str(val),"NO"] if tipo=="usos" else [str(day),"SI","GENERAL","F","TOTAL",str(val),"NO"]
                            w.writerow(row)
                    h=hashes_csv(p,tipo,anio);sha=digest(p)
                    if sha not in meta:
                        lote=uuid4();proceso=date(2026,12,24)
                        c.execute("""INSERT INTO ctl.control_archivos
(id_lote,sha256,anio_origen,nombre_archivo,url_origen,fecha_proceso,tamano_bytes,cantidad_registros,fecha_transporte_desde,fecha_transporte_hasta,bucket,object_key,estado)
VALUES(%s,%s,%s,%s,'fixture',%s,%s,%s,%s,%s,'fixture',%s,'VERIFICADO')""",(lote,sha,anio,p.name,proceso,p.stat().st_size,sum(x[0] for x in h.values()),min(h),max(h),sha))
                        meta[sha]={"id_lote":str(lote),"fecha_proceso":str(proceso)}
                    source[tipo].update(h);files[tipo].append((anio,p))
            return source,files
        def ejecutar(source,files,fail=False):
            actual={t:leer_dias(c,t) for t in CAMPOS}
            p,stmts=sql_batch(source,actual,files,meta)
            m=p["auditoria"]
            c.execute(inicio_sql(m))
            if fail:
                try:
                    with c.transaction():
                        for sql in stmts:c.execute(sql)
                except psycopg.Error as e:
                    assert "Clave de negocio desapareció" in str(e),str(e)
                    c.execute(fallo_sql(m,"VALIDACION",e.sqlstate,"Clave ausente dentro de la ventana"))
                else: raise AssertionError("Debió abortar")
                assert actual=={t:leer_dias(c,t) for t in CAMPOS}
            elif stmts:
                with c.transaction():
                    for sql in stmts:c.execute(sql)
            return p,stmts
        s,f=archivos(date(2026,12,21));p,stmts=ejecutar(s,f)
        assert len(stmts)>0
        assert c.execute("SELECT count(*),sum(cantidad) FROM de_sube_3ref.fct_usos_diarios").fetchone()==(365,3650)
        s,f=archivos(date(2026,12,22),correccion=True);p,stmts=ejecutar(s,f)
        assert p["fuentes"]["usos"]["dias_vencidos"]==[date(2025,12,22)]
        assert p["fuentes"]["usos"]["dias_nuevos"]==[date(2026,12,22)]
        assert p["fuentes"]["usos"]["dias_modificados"]==[date(2026,12,20)]
        assert c.execute("SELECT count(*),sum(cantidad),min(fecha_transporte),max(fecha_transporte) FROM de_sube_3ref.fct_usos_diarios").fetchone()==(365,3651,date(2025,12,23),date(2026,12,22))
        assert c.execute("SELECT sum(cantidad_usos) FROM de_sube_datamart.usos_diarios_modo_amba").fetchone()[0]==3651
        p,stmts=ejecutar(s,f)
        assert all(not x.startswith(("DELETE FROM de_sube_","INSERT INTO de_sube_")) for x in stmts)
        fila=c.execute("SELECT estado,inserciones_bd,actualizaciones_bd,eliminaciones_bd FROM ctl.sube_bitacora_ejecuciones WHERE id_ejecucion=%s",(p["auditoria"]["id_ejecucion"],)).fetchone()
        assert fila==("SIN_CAMBIOS",0,0,0),fila
        assert c.execute("""SELECT sum(modificaciones),sum(vencimientos) FROM ctl.sube_bitacora_cambios_diarios WHERE clase IN ('REVISION','VENCIDO')""").fetchone()==(2,2)
        assert c.execute("SELECT count(*) FROM ctl.vw_sube_patron_correcciones WHERE modificaciones=1 AND antiguedad_maxima=2").fetchone()[0]==2
        s,f=archivos(date(2026,12,22),correccion=True,baja=True);p,_=ejecutar(s,f,fail=True)
        assert c.execute("SELECT estado,etapa_error FROM ctl.sube_bitacora_ejecuciones WHERE id_ejecucion=%s",(p["auditoria"]["id_ejecucion"],)).fetchone()==("ERROR","VALIDACION")
        assert c.execute("SELECT count(*) FROM ctl.sube_bitacora_cambios_diarios WHERE id_ejecucion=%s",(p["auditoria"]["id_ejecucion"],)).fetchone()[0]==0
        assert c.execute("SELECT count(*) FROM ctl.sube_bitacora_ejecuciones WHERE estado='OK' AND duracion_sql_ms>=0 AND bytes_pg_antes>0 AND bytes_pg_despues>0 AND inserciones_bd>0").fetchone()[0]==2
        print("OK: carga inicial, nuevo día, corrección histórica, vencimiento anual, DM, replay, rollback de bajas, registro de ejecuciones, recursos, correcciones y fallas.")

if __name__=="__main__":run()
