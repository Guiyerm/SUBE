import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { parse } from 'csv-parse/sync';
import { neon } from '@neondatabase/serverless';

const [tipo, archivo, lote] = process.argv.slice(2);
if (process.env.SUBE_ENV !== 'development') throw Error('Solo desarrollo');
if (!process.env.SUBE_DATABASE_URL || !['tarjetas','calendario'].includes(tipo) || !archivo || !/^[a-f0-9-]{36}$/.test(lote??'')) throw Error('Uso: tarjetas|calendario archivo id_lote');
const bytes=readFileSync(archivo);
const sha=createHash('sha256').update(bytes).digest('hex');
const sql=neon(process.env.SUBE_DATABASE_URL);
const cfg = tipo==='tarjetas' ? {
  tabla:'de_sube_1raw.transporte_sube_tarjetas',
  manifiesto:'ctl.control_archivos',
  columnas:['dia_transporte','amba','motivo_atsf','genero','tipo_transporte','cant_trj','dato_preliminar'],
  datos() {
    const expected=['DIA_TRANSPORTE','AMBA','MOTIVO_ATSF','GENERO','TIPO_TRANSPORTE','CANT_TRJ','DATO_PRELIMINAR'];
    return parse(bytes,{bom:true,columns(h){if(JSON.stringify(h)!==JSON.stringify(expected))throw Error('Encabezado inesperado');return h;},skip_empty_lines:false}).map(r=>expected.map(k=>r[k]));
  },
} : {
  tabla:'de_sube_1raw.calendario_feriados',
  manifiesto:'ctl.control_archivos_calendario',
  columnas:['fecha_evento','nombre_evento','descripcion_evento','tipo_evento','ubicacion_nombre','ubicacion_tipo','fecha_actualizacion_fuente','anio_fuente','json_evento'],
  datos() {
    const j=JSON.parse(bytes.toString('utf8'));const items=j.mainEntity.itemListElement;
    if(!Array.isArray(items)||!items.length) throw Error('Eventos ausentes');
    return items.map((r,i)=>{
      if(r.position!==i+1)throw Error('Posición no consecutiva');
      const e=r.item;return [e.startDate,e.name,e.description??'',e.additionalProperty.value,e.location.name,e.location['@type'],j.dateModified,j.temporalCoverage,JSON.stringify(r)];
    });
  }
};
const meta=await sql.query('SELECT sha256,tamano_bytes,cantidad_registros,to_char(fecha_proceso,\'YYYYMMDD\') AS proceso,estado FROM '+cfg.manifiesto+' WHERE id_lote=$1::uuid',[lote]);
if(meta.length!==1||meta[0].estado!=='VERIFICADO'||meta[0].sha256.trim()!==sha||Number(meta[0].tamano_bytes)!==bytes.length)throw Error('Manifiesto no coincide');
const filas=cfg.datos();if(filas.length!==Number(meta[0].cantidad_registros))throw Error('Conteo no coincide con manifiesto');
const cols=[...cfg.columnas,'fecha_proceso','id_lote','nro_fila'];
const records=filas.map((row,i)=>{
 if(row.some(v=>typeof v!=='string'||/[\u001e\u001f]/.test(v)))throw Error('Valor no textual o separador reservado');
 return [...row,meta[0].proceso,lote,String(i+1).padStart(9,'0')];
});
const wanted=createHash('md5').update(records.map(r=>r.join('\x1f')).join('\x1e'),'utf8').digest('hex');
let inserted=0;
for(let i=0;i<records.length;i+=10000){
 const batch=records.slice(i,i+10000);
 const res=await sql.query('WITH cargadas AS (INSERT INTO '+cfg.tabla+' ('+cols.join(',')+') SELECT '+cols.map((_,j)=>'fila->>'+j).join(',')+' FROM jsonb_array_elements($1::jsonb) AS fila ON CONFLICT (id_lote,nro_fila) DO NOTHING RETURNING 1) SELECT count(*) AS n FROM cargadas',[JSON.stringify(batch)]);
 inserted+=Number(res[0].n);
}
const verify=await sql.query('SELECT count(*) AS n,md5(string_agg(concat_ws(chr(31),'+cols.join(',')+'),chr(30) ORDER BY nro_fila)) AS hash FROM '+cfg.tabla+' WHERE id_lote=$1',[lote]);
if(Number(verify[0].n)!==records.length||verify[0].hash!==wanted)throw Error('Conciliación RAW distinta');
console.log(JSON.stringify({fuente:tipo,sha256:sha,filas:records.length,insertadas:inserted,md5_lote:wanted,conciliado:true}));
