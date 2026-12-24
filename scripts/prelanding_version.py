"""Preparar una copia gzip reversible del CSV original, sin cambiar contenido.
La carga de objeto usa un URL PUT firmado de Neon; el llamador debe descargarlo
con GET firmado y verificarlo antes de insertar el manifiesto. Sin red ni DB aquí.
"""
import argparse
import gzip
import hashlib
import json
from pathlib import Path
from planificar_actualizacion import hashes_csv
from carga_incremental import digest


def preparar(path,tipo,anio,out):
    path=Path(path);out=Path(out)
    dias=hashes_csv(path,tipo,anio)
    sha=digest(path)
    with path.open("rb") as f, out.open("wb") as g:
        with gzip.GzipFile(filename="",fileobj=g,mode="wb",mtime=0,compresslevel=6) as z:
            while chunk:=f.read(1024*1024): z.write(chunk)
    verificar(out,sha,path.stat().st_size)
    base="prelanding/sube" if tipo=="usos" else "prelanding/sube/tarjetas"
    return {
        "sha256":sha,"tamano_bytes":path.stat().st_size,
        "sha256_gzip":digest(out),"tamano_gzip_bytes":out.stat().st_size,
        "anio_origen":anio,"nombre_archivo":path.name,
        "cantidad_registros":sum(v[0] for v in dias.values()),
        "fecha_transporte_desde":str(min(dias)),"fecha_transporte_hasta":str(max(dias)),
        "object_key":f"{base}/anio={anio}/sha256={sha}/{path.name}.gz",
        "bucket":"sube-datalake",
    }


def verificar(path,sha,size):
    h=hashlib.sha256();n=0
    with gzip.open(path,"rb") as f:
        while chunk:=f.read(1024*1024):
            h.update(chunk);n+=len(chunk)
    if h.hexdigest()!=sha or n!=size: raise ValueError("La copia no reconstruye los bytes originales")
    return True


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("tipo",choices=["usos","tarjetas"])
    p.add_argument("anio",type=int)
    p.add_argument("archivo",type=Path)
    p.add_argument("gzip",type=Path)
    a=p.parse_args()
    print(json.dumps(preparar(a.archivo,a.tipo,a.anio,a.gzip),indent=2))
