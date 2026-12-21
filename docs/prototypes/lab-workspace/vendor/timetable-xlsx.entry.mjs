import { readSheet } from 'read-excel-file/universal-single-thread';
import { unzipSync } from 'fflate';

export async function readCourses(file) {
  const bytes = new Uint8Array(await file.arrayBuffer());
  let files = 0, xmlBytes = 0;
  unzipSync(bytes, { filter: ({ name, originalSize }) => {
    files++;
    if (name.endsWith('.xml') || name.endsWith('.rels')) xmlBytes += originalSize;
    if (files > 128 || xmlBytes > 2 * 1024 * 1024) throw new Error('Workbook exceeds prototype limits');
    return false;
  } });
  return readSheet(bytes, 1);
}
