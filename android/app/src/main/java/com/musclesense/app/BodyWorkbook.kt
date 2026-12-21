package com.musclesense.app

import java.io.ByteArrayInputStream
import java.math.BigDecimal
import java.time.LocalDate
import java.util.zip.ZipInputStream
import javax.xml.parsers.SAXParserFactory
import org.xml.sax.Attributes
import org.xml.sax.InputSource
import org.xml.sax.helpers.DefaultHandler

/** Offline subset of SpreadsheetML. Read the first sheet only. No file extraction or formula evaluation. */
internal fun bodyWorkbook(bytes: ByteArray): List<List<String>> {
    val parts = mutableMapOf<String, ByteArray>()
    ZipInputStream(bytes.inputStream()).use { zip ->
        var budget = 12 * 1024 * 1024
        var entries = 0
        while (true) {
            val entry = zip.nextEntry ?: break
            if (++entries > 256) badBody("工作簿包含过多文件，请另存为 CSV")
            val part = zip.bodyBytes(budget)
            budget -= part.size
            val name = entry.name
            if (name.startsWith("xl/") && (name.endsWith(".xml") || name.endsWith(".rels"))) {
                if (parts.put(name, part) != null) badBody("工作簿含重复文件")
            }
        }
    }
    val workbook = object : SheetXml() {
        var relation: String? = null
        var macEpoch = false
        override fun open(tag: String, a: Attributes) {
            if (tag == "sheet" && relation == null) relation = a.getValue("r:id")
                ?: (0 until a.length).firstOrNull { a.getLocalName(it) == "id" }?.let { a.getValue(it) }
                ?: badBody("无法识别首张工作表")
            if (tag == "workbookPr") macEpoch = a.getValue("date1904") in listOf("true", "1")
        }
    }
    workbook.parse(parts["xl/workbook.xml"] ?: badBody("请使用 XLSX、CSV 或 TSV 文件"))
    val links = object : SheetXml() {
        var path: String? = null
        override fun open(tag: String, a: Attributes) {
            if (tag != "Relationship" || a.getValue("Id") != workbook.relation) return
            val target = a.getValue("Target") ?: badBody("工作表链接无效")
            if (a.getValue("TargetMode") == "External" || ".." in target || ':' in target)
                badBody("不支持外部工作表")
            path = if (target.startsWith('/')) target.drop(1) else "xl/" + target.removePrefix("./")
        }
    }
    links.parse(parts["xl/_rels/workbook.xml.rels"] ?: badBody("首张工作表缺失"))
    val strings = SharedStrings()
    parts["xl/sharedStrings.xml"]?.let { strings.parse(it) }
    val styles = CellFormats()
    parts["xl/styles.xml"]?.let { styles.parse(it) }
    val sheet = BodyWorksheet(strings.items, styles, workbook.macEpoch)
    sheet.parse(parts[links.path] ?: badBody("找不到首张工作表"))
    return sheet.rows
}

private abstract class SheetXml : DefaultHandler() {
    private var depth = 0
    fun parse(xml: ByteArray) {
        // UTF-8 only. Reject declarations before parsing, including on Android SAX implementations
        // that don't support all optional XMLReader security features.
        val text = String(xml, Charsets.UTF_8)
        if (text.contains('\u0000') || text.contains("<!DOCTYPE", true) || text.contains("<!ENTITY", true))
            badBody("不支持此工作簿的 XML 格式")
        val factory = SAXParserFactory.newInstance().apply {
            isNamespaceAware = true
            isValidating = false
        }
        val parser = factory.newSAXParser()
        parser.parse(InputSource(ByteArrayInputStream(xml)).apply { encoding = "UTF-8" }, this)
    }

    final override fun resolveEntity(publicId: String?, systemId: String?): InputSource =
        badBody("不支持工作簿引用外部数据")

    final override fun startElement(uri: String, localName: String, qName: String, attributes: Attributes) {
        if (++depth > 64 || attributes.length > 256) badBody("工作表结构过于复杂，请另存为 CSV")
        open(localName, attributes)
    }
    final override fun endElement(uri: String, localName: String, qName: String) {
        close(localName)
        depth--
    }
    open fun open(tag: String, a: Attributes) {}
    open fun close(tag: String) {}
}

private class SharedStrings : SheetXml() {
    val items = mutableListOf<String>()
    private var collect = false
    private val field = StringBuilder()
    override fun open(tag: String, a: Attributes) {
        if (tag == "si") field.setLength(0)
        if (tag == "t") collect = true
    }
    override fun characters(ch: CharArray, start: Int, length: Int) {
        if (!collect) return
        if (field.length + length > MAX_BODY_CELL) badBody("工作表文本过长")
        field.append(ch, start, length)
    }
    override fun close(tag: String) {
        if (tag == "t") collect = false
        if (tag == "si") {
            if (items.size >= 50_000) badBody("工作簿文本过多")
            items.add(field.toString().trim())
        }
    }
}

private class CellFormats : SheetXml() {
    private val formats = mutableMapOf<Int, String>()
    private val styles = mutableListOf<Int>()
    private var inStyles = false
    override fun open(tag: String, a: Attributes) {
        if (tag == "cellXfs") inStyles = true
        if (tag == "numFmt") {
            val id = a.getValue("numFmtId")?.toIntOrNull() ?: return
            if (formats.size >= 4096) badBody("工作簿包含过多格式")
            formats[id] = a.getValue("formatCode").orEmpty().lowercase()
        }
        if (tag == "xf" && inStyles) {
            if (styles.size >= 16384) badBody("工作簿包含过多样式")
            styles.add(a.getValue("numFmtId")?.toIntOrNull() ?: 0)
        }
    }
    override fun close(tag: String) { if (tag == "cellXfs") inStyles = false }

    fun format(raw: String, style: Int?, macEpoch: Boolean): String {
        val number = raw.toBigDecimalOrNull() ?: return raw
        if (number.scale() !in -320..320) badBody("工作簿数值过大")
        if (style == null) return raw
        val kind = styles.getOrNull(style) ?: badBody("工作簿格式引用无效")
        val format = formats[kind].orEmpty()
        if (kind in 9..10 || ('%' in format && "\\%" !in format && "\"%\"" !in format)) {
            return number.movePointRight(2).stripTrailingZeros().toPlainString() + "%"
        }
        if (kind in 14..17 || kind == 22 || kind in 27..36 || kind in 50..58 || ('y' in format && 'd' in format)) {
            if (number < BigDecimal.ZERO || number > BigDecimal("3000000")) badBody("工作簿日期无效")
            val days = number.toLong()
            val base = when {
                macEpoch -> LocalDate.of(1904, 1, 1)
                days == 60L -> badBody("工作簿日期不存在")
                days < 60 -> LocalDate.of(1899, 12, 31)
                else -> LocalDate.of(1899, 12, 30)
            }
            return base.plusDays(days).toString()
        }
        return raw
    }
}

private class BodyWorksheet(
    private val shared: List<String>, private val styles: CellFormats, private val macEpoch: Boolean,
) : SheetXml() {
    val rows = mutableListOf<List<String>>()
    private var row = mutableListOf<String>()
    private val field = StringBuilder()
    private var column = 0
    private var collect = false
    private var cell = false
    private var type: String? = null
    private var style: Int? = null
    private var budget = 5_242_880

    override fun open(tag: String, a: Attributes) {
        when (tag) {
            "row" -> row = mutableListOf()
            "c" -> {
                cell = true
                field.setLength(0)
                type = a.getValue("t")
                style = a.getValue("s")?.toIntOrNull()
                val ref = a.getValue("r")?.takeWhile(Char::isLetter)
                column = if (ref.isNullOrEmpty()) row.size else {
                    if (ref.length > 3 || ref.any { it !in 'A'..'Z' }) badBody("工作表坐标无效")
                    ref.fold(0) { n, ch -> n * 26 + (ch - 'A' + 1) } - 1
                }
                if (column < row.size || column >= MAX_BODY_COLS) badBody("工作表列号异常，最多支持 256 列")
            }
            "f" -> badBody("工作表含公式，请先粘贴为纯数值或另存为 CSV")
            "v", "t" -> collect = cell
        }
    }
    override fun characters(ch: CharArray, start: Int, length: Int) {
        if (!collect) return
        if (field.length + length > MAX_BODY_CELL) badBody("工作表单元格内容过长")
        field.append(ch, start, length)
    }
    override fun close(tag: String) {
        when (tag) {
            "v", "t" -> collect = false
            "c" -> {
                cell = false
                while (row.size < column) row.add("")
                val raw = field.toString().trim()
                val value = if (raw.isBlank()) "" else when (type) {
                    "s" -> shared.getOrNull(raw.toIntOrNull() ?: -1) ?: badBody("工作表文本引用无效")
                    "e", "b" -> badBody("工作表含错误或布尔值，请检查")
                    null, "n" -> styles.format(raw, style, macEpoch)
                    "str", "inlineStr", "d" -> raw
                    else -> badBody("未知工作簿单元格类型")
                }
                budget -= value.length
                if (budget < 0) badBody("工作表文本过多，请分批导入")
                row.add(value)
            }
            "row" -> if (row.any { it.isNotEmpty() }) {
                if (rows.size >= MAX_BODY_ROWS) badBody("每批最多导入 500 条")
                rows.add(row)
            }
        }
    }
}
