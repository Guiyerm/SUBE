import sys
import tempfile
import unittest
from datetime import date
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from planificar_actualizacion import CAMPOS, hashes_csv, corte_anual, plan, consulta_dias

class ActualizacionTests(unittest.TestCase):
    def test_orden_y_duplicado(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/"dat-ab-usuarios-2026.csv"
            header=",".join(CAMPOS["tarjetas"])
            a="2026-12-22,SI,GENERAL,F,TOTAL,42,NO"
            b="2026-12-22,SI,GENERAL,M,TOTAL,43,NO"
            def calc(rows):
                p.write_text(header+"\n"+"\n".join(rows)+"\n",encoding="utf-8")
                return hashes_csv(p,"tarjetas",2026)
            self.assertEqual(calc([a,b]),calc([b,a]))
            self.assertNotEqual(calc([a,b]),calc([a,b,b]))
    def test_corte(self):
        self.assertEqual(corte_anual(date(2026,12,24)),date(2025,12,25))
        self.assertEqual(corte_anual(date(2028,2,29)),date(2027,3,1))
    def test_cambio_y_vencido(self):
        d1,d2,d3=date(2025,12,21),date(2026,12,21),date(2026,12,22)
        previo={d1:(2,"a"),d2:(3,"b")}
        nuevo={d2:(3,"c"),d3:(4,"d")}
        p=plan({t:nuevo for t in CAMPOS},{t:previo for t in CAMPOS})
        self.assertEqual(p["fuentes"]["usos"]["dias_vencidos"],[d1])
        self.assertEqual(p["fuentes"]["tarjetas"]["dias_modificados"],[d2])
        self.assertEqual(p["fuentes"]["tarjetas"]["dias_nuevos"],[d3])
    def test_replay(self):
        d=date(2026,12,22)
        datos={t:{d:(1,"x")} for t in CAMPOS}
        self.assertEqual(plan(datos,datos)["fuentes"]["usos"]["filas_a_procesar"],0)
    def test_fuente_retrocede(self):
        nuevo={t:{date(2026,12,21):(1,"x")} for t in CAMPOS}
        previo={t:{date(2026,12,22):(1,"x")} for t in CAMPOS}
        with self.assertRaises(ValueError):plan(nuevo,previo)
    def test_falta_fecha(self):
        nuevo={t:{date(2026,12,20):(1,"x"),date(2026,12,22):(1,"x")} for t in CAMPOS}
        with self.assertRaises(ValueError):plan(nuevo,{t:{} for t in CAMPOS})

if __name__=="__main__": unittest.main()
