package com.musclesense.app

import org.junit.Assert.*
import org.junit.Test
import java.io.ByteArrayOutputStream
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

class BodyEngineTest {
    private val whenTested = LocalDate.of(2024, 2, 29)
    private val metrics = listOf(
        BodyMetric("weight", "体重", "kg", "基础", listOf("Body weight"), 0.01, 1500.0),
        BodyMetric("height", "身高", "cm", "基础", min = 1.0, max = 300.0),
        BodyMetric("fatPct", "体脂率", "%", "基础", listOf("PBF"), 0.0, 100.0),
        BodyMetric("bmd", "骨密度", "g/cm²", "骨密度", min = 0.0, max = 10.0),
        BodyMetric("tScore", "T 值", "SD", "骨密度", listOf("T-Score"), -30.0, 30.0),
        BodyMetric("fastingGlucose", "空腹血糖", "mmol/L", "化验", listOf("FBG")),
        BodyMetric("hb", "血红蛋白", "g/L", "化验", listOf("HGB")),
        BodyMetric("ecwRatio", "细胞外水分比值", "比值", "体成分", listOf("ECW/TBW"), 0.0, 1.0),
    )
    private fun reader(old: List<BodyRecord> = emptyList()) = BodyImportReader(metrics, old, whenTested, "导入")

    @Test
    fun csvPreservesPrecisionAndEscapesSpreadsheetText() {
        val item = BodyRecord(date = whenTested, source = "=2+3", note = "'hello,\n\"quoted\"",
            values = mapOf("weight" to 71.4567, "bmd" to 1.23456, "tScore" to -1.25),
            extras = listOf(BodyExtra("握力均值", 42.0, "kg"), BodyExtra("其他读数", 0.5, "")))
        val bytes = exportBody(listOf(item), metrics)
        assertTrue(String(bytes).startsWith("\uFEFF"))
        assertTrue(String(bytes).contains("'=2+3"))
        val again = reader().read(bytes.inputStream()).records.single()
        assertEquals(item, again.copy(id = item.id))
        assertFalse(String(bytes).contains("fatPct"))
        assertTrue(String(exportBody(emptyList(), metrics)).contains("fatPct[%]"))
        assertEquals("1.235", bodyNumber(1.23456))
    }

    @Test
    fun rowsValidateDatesConflictingUnitsAndDuplicatesWithoutOverwriting() {
        val existing = BodyRecord(date = whenTested, source = "其他", values = mapOf("weight" to 70.0))
        val report = reader(listOf(existing)).read(
            "日期,体重（斤）,PBF,未知列\n" +
                "2024/02/29,140,,ignored\n" +
                "20240229,142,18%,abc\n" +
                "2024-02-29,142,18,\n" +
                "2023-02-29,130,15,\n" +
                "2024-02-14,100kg,10,\n" +
                "2024-02-15,145,105,\n" +
                "2024-02-16,=2+3,18,\n" +
                "2024-02-17,140,NaN,\n" +
                "2024-02-18,140,13,,extra\n")
        assertEquals(8, report.skipped)
        assertEquals(mapOf("weight" to 71.0, "fatPct" to 18.0), report.records.single().values)
        assertTrue(report.issues.any { "未知列" in it })
        assertTrue(report.issues.any { "分别保留" in it })
        assertTrue(reader().read("weight,体重,日期\n71,70,2024-01-01").records.isEmpty())
        assertTrue(reader().read("date,weight\n${LocalDate.now().plusDays(1)},60").records.isEmpty())
    }

    @Test
    fun pairedReportsRespectUnitsSignAndEncoding() {
        val data = "项目\t结果\t单位\t参考区间\r\n" +
            "身高\t1.75\tm\t\r\n体重\t65000\tg\t\r\n体脂率\t0.2\t%\t\r\n" +
            "ECW/TBW\t35\t%\t\r\nT-Score\t−1.5\tSD\t\r\n" +
            "骨密度\t1.134\tg/cm2\t\r\nHGB\t14\tg/dL\t\r\nFBG\t108\tmg/dL\t"
        val report = reader().read(data.toByteArray(charset("GB18030")).inputStream())
        val record = report.records.single()
        assertEquals(whenTested, record.date)
        assertEquals(3, report.issues.size)
        assertEquals(mapOf("weight" to 65.0, "height" to 175.0, "fatPct" to 0.2, "tScore" to -1.5,
            "bmd" to 1.134, "hb" to 140.0), record.values)
        val copied = reader().read("体重：70 kg\nBody fat: 20\nT-Score -1.5 SD\n身高 170cm")
        assertEquals(3, copied.records.single().values.size)
        assertEquals(1, copied.issues.size)
        assertTrue(reader().read("body weight: 150 lb\n体重 71 kg").records.isEmpty())
    }

    @Test
    fun multipleDatesInOneVerticalTableAndSingleColumnCsv() {
        val data = "检验报告\n日期,项目,单位,结果,来源\n2024-03-20,体重,kg,70,医院\n" +
            "2024-03-20,HGB,g/dL,14,医院\n2024-03-21,体重,kg,71,医院"
        val rows = reader().read(data).records
        assertEquals(2, rows.size)
        assertEquals(140.0, rows.first().values["hb"]!!, 0.001)
        assertEquals("医院", rows.last().source)
        assertEquals(70.0, reader().read("weight\n70").records.single().values["weight"]!!, 0.001)
    }

    @Test
    fun allOrNothingSizeLimitsAndQuotedFields() {
        assertTrue(reader().read("weight,source\n70,\"unterminated").records.isEmpty())
        val lines = List(501) { "2024-01-01,70" }.joinToString("\n")
        assertTrue(reader().read("date,weight\n" + lines).records.isEmpty())
        assertTrue(reader().read(ByteArray(MAX_BODY_FILE + 1).inputStream()).records.isEmpty())
        assertTrue(reader().read("项目,结果,单位\n体重,70,kg\n日期,invalid,").records.isEmpty())
        assertTrue(reader().read("weight,source\n<50,test").records.isEmpty())
    }

    @Test
    fun estimatesUseDatedInputsAndGivePrecedenceToMeasuredValues() {
        val row = BodyRecord(date = whenTested, values = mapOf("weight" to 70.0, "height" to 175.0,
            "fatPct" to 20.0, "waist" to 75.0, "hip" to 95.0, "bmi" to 22.0))
        val calculated = bodyDerived(row)
        assertFalse("bmi" in calculated)
        assertFalse("rmr" in calculated)
        assertFalse("tdee" in calculated)
        assertEquals(14.0, calculated["fatMass"]!!, 0.001)
        assertEquals(56.0, calculated["ffm"]!!, 0.001)
        assertEquals(75.0 / 175, calculated["whtr"]!!, 0.001)
        assertEquals(75.0 / 95, calculated["whr"]!!, 0.001)
        val frozen = row.copy(snapshot = BodySnapshot(155.0, "女", 30, 1.5))
        val derived = bodyDerived(frozen, 181.0, "男", 21, 2.0)
        assertEquals(1482.75, derived["rmr"]!!, 0.001)
        assertEquals(2224.125, derived["tdee"]!!, 0.001)
        assertFalse("rmr" in bodyDerived(row, 172.0, "男", 18))
        assertFalse("rmr" in bodyDerived(row, 172.0, "男", 79))
    }

    private fun workbook(cell: String, xml: String = ""): ByteArray {
        val out = ByteArrayOutputStream()
        val serial = ChronoUnit.DAYS.between(LocalDate.of(1899, 12, 30), whenTested)
        ZipOutputStream(out).use { zip ->
            fun entry(path: String, body: String) {
                zip.putNextEntry(ZipEntry("xl/" + path))
                zip.write(body.toByteArray())
                zip.closeEntry()
            }
            entry("workbook.xml", xml + """<workbook xmlns:r="urn:test"><sheets><sheet r:id="rId2"/></sheets></workbook>""")
            entry("_rels/workbook.xml.rels", """<Relationships><Relationship Id="rId2" Target="/xl/worksheets/sheet2.xml"/></Relationships>""")
            entry("styles.xml", """<styleSheet><cellXfs><xf numFmtId="14"/><xf numFmtId="10"/></cellXfs></styleSheet>""")
            entry("sharedStrings.xml", """<sst><si><t>date</t></si><si><t>fatPct[%]</t></si></sst>""")
            entry("worksheets/sheet2.xml", """<worksheet><sheetData>
                <row><c r="A1" t="s"><v>0</v></c><c r="C1" t="s"><v>1</v></c></row>
                <row><c r="A2" s="0"><v>$serial</v></c><c r="C2" s="1">$cell</c></row>
                </sheetData></worksheet>""")
        }
        return out.toByteArray()
    }

    @Test
    fun workbookReadsFirstRelationshipStylesAndMissingCells() {
        val row = reader().read(workbook("<v>0.18</v>").inputStream()).records.single()
        assertEquals(whenTested, row.date)
        assertEquals(18.0, row.values["fatPct"]!!, 0.001)
        assertTrue(reader().read(workbook("<f>1+1</f><v>0.1</v>").inputStream()).records.isEmpty())
        assertTrue(reader().read(workbook("<v>0.1</v>", "<!DOCTYPE foo>").inputStream()).records.isEmpty())
    }
}
