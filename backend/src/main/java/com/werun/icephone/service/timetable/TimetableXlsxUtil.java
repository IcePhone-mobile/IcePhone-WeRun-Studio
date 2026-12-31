package com.werun.icephone.service.timetable;

import com.werun.icephone.common.exception.BusinessException;
import org.w3c.dom.Document;
import org.w3c.dom.Element;
import org.w3c.dom.Node;
import org.w3c.dom.NodeList;

import javax.xml.XMLConstants;
import javax.xml.parsers.DocumentBuilderFactory;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;
import java.util.zip.ZipOutputStream;

/**
 * 轻量、无外部依赖的 .xlsx 课表模板生成与安全解析工具。
 * 防护：限制压缩大小/解压总额/条目数（防 Zip Bomb），禁用 DTD/外部实体（防 XXE）。
 */
public final class TimetableXlsxUtil {

    public static final int MAX_FILE_SIZE_BYTES = 1024 * 1024;
    private static final int MAX_UNCOMPRESSED_BYTES = 10 * 1024 * 1024;
    private static final int MAX_ENTRIES = 100;

    private TimetableXlsxUtil() {
    }

    /**
     * 读取 .xlsx 第一个工作表的全部行（按列下标对齐）。
     */
    public static List<List<String>> readFirstSheetRows(InputStream inputStream) {
        Map<String, byte[]> entries = unzipSafely(inputStream);
        List<String> sharedStrings = parseSharedStrings(entries.get("xl/sharedStrings.xml"));
        String sheetPath = resolveFirstSheetPath(entries);
        byte[] sheetBytes = entries.get(sheetPath);
        if (sheetBytes == null) {
            throw new BusinessException(400, "无法读取 Excel 第一个工作表，请使用标准 .xlsx 模板");
        }
        return parseSheet(sheetBytes, sharedStrings);
    }

    /**
     * 读取 CSV 全部行（支持 RFC 4180 双引号多行单元格，优先 UTF-8，回退 GB18030）。
     */
    public static List<List<String>> readCsvRows(byte[] rawBytes) {
        if (rawBytes == null || rawBytes.length == 0) {
            throw new BusinessException(400, "CSV 文件为空");
        }
        String text = decodeCsvText(rawBytes);
        if (!text.isEmpty() && text.charAt(0) == '\uFEFF') {
            text = text.substring(1);
        }
        List<List<String>> rows = new ArrayList<>();
        List<String> currentRow = new ArrayList<>();
        StringBuilder field = new StringBuilder();
        boolean inQuotes = false;
        for (int i = 0; i < text.length(); i++) {
            char ch = text.charAt(i);
            if (inQuotes) {
                if (ch == '"') {
                    if (i + 1 < text.length() && text.charAt(i + 1) == '"') {
                        field.append('"');
                        i++;
                    } else {
                        inQuotes = false;
                    }
                } else {
                    field.append(ch);
                }
            } else {
                if (ch == '"') {
                    inQuotes = true;
                } else if (ch == ',') {
                    currentRow.add(field.toString());
                    field.setLength(0);
                } else if (ch == '\r') {
                    if (i + 1 < text.length() && text.charAt(i + 1) == '\n') {
                        i++;
                    }
                    currentRow.add(field.toString());
                    field.setLength(0);
                    rows.add(currentRow);
                    currentRow = new ArrayList<>();
                } else if (ch == '\n') {
                    currentRow.add(field.toString());
                    field.setLength(0);
                    rows.add(currentRow);
                    currentRow = new ArrayList<>();
                } else {
                    field.append(ch);
                }
            }
        }
        if (field.length() > 0 || !currentRow.isEmpty()) {
            currentRow.add(field.toString());
            rows.add(currentRow);
        }
        return rows;
    }

    private static String decodeCsvText(byte[] rawBytes) {
        try {
            java.nio.charset.CharsetDecoder decoder = StandardCharsets.UTF_8.newDecoder()
                    .onMalformedInput(java.nio.charset.CodingErrorAction.REPORT)
                    .onUnmappableCharacter(java.nio.charset.CodingErrorAction.REPORT);
            return decoder.decode(java.nio.ByteBuffer.wrap(rawBytes)).toString();
        } catch (java.nio.charset.CharacterCodingException ignored) {
            return new String(rawBytes, java.nio.charset.Charset.forName("GB18030"));
        }
    }

    /**
     * 生成标准课表导入模板（包含表头与两行脱敏示例）。
     */
    public static byte[] buildTemplate() {
        List<List<String>> rows = List.of(
                List.of("课程名称", "星期", "节次", "周次", "地点"),
                List.of("数据结构", "周一", "1-2", "1-16", "实验楼 B402"),
                List.of("算法设计", "周三", "5-6", "1-8,10,12", "教学楼 A306")
        );
        try (ByteArrayOutputStream baos = new ByteArrayOutputStream();
             ZipOutputStream zos = new ZipOutputStream(baos, StandardCharsets.UTF_8)) {
            writeEntry(zos, "[Content_Types].xml",
                    "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>"
                            + "<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\">"
                            + "<Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/>"
                            + "<Default Extension=\"xml\" ContentType=\"application/xml\"/>"
                            + "<Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/>"
                            + "<Override PartName=\"/xl/worksheets/sheet1.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/>"
                            + "</Types>");
            writeEntry(zos, "_rels/.rels",
                    "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>"
                            + "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">"
                            + "<Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"xl/workbook.xml\"/>"
                            + "</Relationships>");
            writeEntry(zos, "xl/workbook.xml",
                    "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>"
                            + "<workbook xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\" "
                            + "xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\">"
                            + "<sheets><sheet name=\"课表导入\" sheetId=\"1\" r:id=\"rId1\"/></sheets>"
                            + "</workbook>");
            writeEntry(zos, "xl/_rels/workbook.xml.rels",
                    "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>"
                            + "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">"
                            + "<Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet1.xml\"/>"
                            + "</Relationships>");
            writeEntry(zos, "xl/worksheets/sheet1.xml", buildSheetXml(rows));
            zos.finish();
            return baos.toByteArray();
        } catch (IOException e) {
            throw new IllegalStateException("生成课表模板失败", e);
        }
    }

    private static String buildSheetXml(List<List<String>> rows) {
        StringBuilder sb = new StringBuilder();
        sb.append("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>")
                .append("<worksheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\">")
                .append("<sheetData>");
        for (int r = 0; r < rows.size(); r++) {
            int rowNum = r + 1;
            sb.append("<row r=\"").append(rowNum).append("\">");
            List<String> row = rows.get(r);
            for (int c = 0; c < row.size(); c++) {
                String ref = colLetter(c) + rowNum;
                sb.append("<c r=\"").append(ref).append("\" t=\"inlineStr\"><is><t xml:space=\"preserve\">")
                        .append(escapeXml(row.get(c)))
                        .append("</t></is></c>");
            }
            sb.append("</row>");
        }
        sb.append("</sheetData></worksheet>");
        return sb.toString();
    }

    private static Map<String, byte[]> unzipSafely(InputStream inputStream) {
        Map<String, byte[]> entries = new HashMap<>();
        int totalBytes = 0;
        int entryCount = 0;
        try (ZipInputStream zis = new ZipInputStream(inputStream, StandardCharsets.UTF_8)) {
            ZipEntry entry;
            byte[] buffer = new byte[4096];
            while ((entry = zis.getNextEntry()) != null) {
                if (entry.isDirectory()) {
                    continue;
                }
                entryCount++;
                if (entryCount > MAX_ENTRIES) {
                    throw new BusinessException(400, "Excel 文件结构异常（条目过多）");
                }
                String name = normalizeZipName(entry.getName());
                if (name.startsWith("..") || name.contains("/../")) {
                    throw new BusinessException(400, "Excel 文件路径异常");
                }
                ByteArrayOutputStream out = new ByteArrayOutputStream();
                int len;
                while ((len = zis.read(buffer)) != -1) {
                    totalBytes += len;
                    if (totalBytes > MAX_UNCOMPRESSED_BYTES) {
                        throw new BusinessException(400, "Excel 解压内容过大，请精简后重试");
                    }
                    out.write(buffer, 0, len);
                }
                entries.put(name, out.toByteArray());
            }
        } catch (BusinessException e) {
            throw e;
        } catch (Exception e) {
            throw new BusinessException(400, "无法读取此 Excel，请使用未加密的 .xlsx 模板文件");
        }
        if (entries.isEmpty()) {
            throw new BusinessException(400, "Excel 文件为空或格式不正确");
        }
        return entries;
    }

    private static String normalizeZipName(String raw) {
        String s = raw.replace('\\', '/');
        while (s.startsWith("/")) {
            s = s.substring(1);
        }
        return s;
    }

    private static String resolveFirstSheetPath(Map<String, byte[]> entries) {
        byte[] workbook = entries.get("xl/workbook.xml");
        byte[] rels = entries.get("xl/_rels/workbook.xml.rels");
        if (workbook != null && rels != null) {
            try {
                Document wbDoc = parseXml(workbook);
                NodeList sheets = wbDoc.getElementsByTagNameNS("*", "sheet");
                if (sheets.getLength() > 0) {
                    Element firstSheet = (Element) sheets.item(0);
                    String rid = firstSheet.getAttribute("r:id");
                    if (rid == null || rid.isEmpty()) {
                        rid = firstSheet.getAttributeNS(
                                "http://schemas.openxmlformats.org/officeDocument/2006/relationships", "id");
                    }
                    if (rid != null && !rid.isEmpty()) {
                        Document relDoc = parseXml(rels);
                        NodeList relList = relDoc.getElementsByTagNameNS("*", "Relationship");
                        for (int i = 0; i < relList.getLength(); i++) {
                            Element rel = (Element) relList.item(i);
                            if (rid.equals(rel.getAttribute("Id"))) {
                                String target = normalizeZipName(rel.getAttribute("Target"));
                                return target.startsWith("xl/") ? target : "xl/" + target;
                            }
                        }
                    }
                }
            } catch (Exception ignored) {
                // 回退到默认路径
            }
        }
        return "xl/worksheets/sheet1.xml";
    }

    private static List<String> parseSharedStrings(byte[] bytes) {
        List<String> strings = new ArrayList<>();
        if (bytes == null) {
            return strings;
        }
        Document doc = parseXml(bytes);
        NodeList siNodes = doc.getElementsByTagNameNS("*", "si");
        for (int i = 0; i < siNodes.getLength(); i++) {
            Element si = (Element) siNodes.item(i);
            StringBuilder sb = new StringBuilder();
            // 仅读取 <si> 直接子 <t> 或富文本 <r>/<t>，跳过东亚拼音注音 <rPh>
            NodeList children = si.getChildNodes();
            for (int j = 0; j < children.getLength(); j++) {
                Node child = children.item(j);
                if (child.getNodeType() != Node.ELEMENT_NODE) {
                    continue;
                }
                String local = child.getLocalName() != null ? child.getLocalName() : child.getNodeName();
                if ("t".equals(local)) {
                    sb.append(child.getTextContent());
                } else if ("r".equals(local)) {
                    NodeList rChildren = child.getChildNodes();
                    for (int k = 0; k < rChildren.getLength(); k++) {
                        Node rc = rChildren.item(k);
                        if (rc.getNodeType() == Node.ELEMENT_NODE) {
                            String rLocal = rc.getLocalName() != null ? rc.getLocalName() : rc.getNodeName();
                            if ("t".equals(rLocal)) {
                                sb.append(rc.getTextContent());
                            }
                        }
                    }
                }
            }
            strings.add(sb.toString());
        }
        return strings;
    }

    private static List<List<String>> parseSheet(byte[] bytes, List<String> sharedStrings) {
        Document doc = parseXml(bytes);
        NodeList rowNodes = doc.getElementsByTagNameNS("*", "row");
        List<List<String>> rows = new ArrayList<>();
        for (int i = 0; i < rowNodes.getLength(); i++) {
            Element rowEl = (Element) rowNodes.item(i);
            NodeList cellNodes = rowEl.getElementsByTagNameNS("*", "c");
            Map<Integer, String> cellMap = new HashMap<>();
            int maxCol = -1;
            for (int j = 0; j < cellNodes.getLength(); j++) {
                Element cell = (Element) cellNodes.item(j);
                int colIndex = parseColIndex(cell.getAttribute("r"), j);
                if (colIndex > maxCol) {
                    maxCol = colIndex;
                }
                cellMap.put(colIndex, readCellText(cell, sharedStrings));
            }
            int size = Math.max(maxCol + 1, 0);
            List<String> row = new ArrayList<>(size);
            for (int c = 0; c < size; c++) {
                row.add(cellMap.getOrDefault(c, ""));
            }
            rows.add(row);
        }
        return rows;
    }

    private static String readCellText(Element cell, List<String> sharedStrings) {
        String type = cell.getAttribute("t");
        if ("inlineStr".equals(type)) {
            NodeList tNodes = cell.getElementsByTagNameNS("*", "t");
            StringBuilder sb = new StringBuilder();
            for (int i = 0; i < tNodes.getLength(); i++) {
                sb.append(tNodes.item(i).getTextContent());
            }
            return sb.toString();
        }
        NodeList vNodes = cell.getElementsByTagNameNS("*", "v");
        if (vNodes.getLength() == 0) {
            return "";
        }
        String raw = vNodes.item(0).getTextContent();
        if ("s".equals(type)) {
            int idx;
            try {
                idx = Integer.parseInt(raw.trim());
            } catch (NumberFormatException e) {
                return "";
            }
            return idx >= 0 && idx < sharedStrings.size() ? sharedStrings.get(idx) : "";
        }
        return raw == null ? "" : raw;
    }

    private static int parseColIndex(String cellRef, int fallback) {
        if (cellRef == null || cellRef.isEmpty()) {
            return fallback;
        }
        int col = 0;
        boolean found = false;
        for (int i = 0; i < cellRef.length(); i++) {
            char ch = cellRef.charAt(i);
            if (ch >= 'A' && ch <= 'Z') {
                col = col * 26 + (ch - 'A' + 1);
                found = true;
            } else if (ch >= 'a' && ch <= 'z') {
                col = col * 26 + (ch - 'a' + 1);
                found = true;
            } else {
                break;
            }
        }
        return found ? col - 1 : fallback;
    }

    private static Document parseXml(byte[] bytes) {
        try {
            DocumentBuilderFactory factory = DocumentBuilderFactory.newInstance();
            factory.setNamespaceAware(true);
            factory.setFeature(XMLConstants.FEATURE_SECURE_PROCESSING, true);
            factory.setFeature("http://apache.org/xml/features/disallow-doctype-decl", true);
            factory.setFeature("http://xml.org/sax/features/external-general-entities", false);
            factory.setFeature("http://xml.org/sax/features/external-parameter-entities", false);
            factory.setFeature("http://apache.org/xml/features/nonvalidating/load-external-dtd", false);
            factory.setXIncludeAware(false);
            factory.setExpandEntityReferences(false);
            Document doc = factory.newDocumentBuilder().parse(new ByteArrayInputStream(bytes));
            Node root = doc.getDocumentElement();
            if (root == null) {
                throw new BusinessException(400, "Excel XML 内容为空");
            }
            return doc;
        } catch (BusinessException e) {
            throw e;
        } catch (Exception e) {
            throw new BusinessException(400, "无法解析 Excel 内容，请确认文件未损坏且未加密");
        }
    }

    private static void writeEntry(ZipOutputStream zos, String name, String content) throws IOException {
        ZipEntry entry = new ZipEntry(name);
        zos.putNextEntry(entry);
        zos.write(content.getBytes(StandardCharsets.UTF_8));
        zos.closeEntry();
    }

    private static String colLetter(int index) {
        return String.valueOf((char) ('A' + index));
    }

    private static String escapeXml(String value) {
        return value.replace("&", "&amp;")
                .replace("<", "&lt;")
                .replace(">", "&gt;")
                .replace("\"", "&quot;")
                .replace("'", "&apos;");
    }
}
