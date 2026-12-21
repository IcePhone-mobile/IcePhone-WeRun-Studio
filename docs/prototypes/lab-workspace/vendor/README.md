# 课表 Excel 读取器

`timetable-xlsx.js` 是 `timetable-xlsx.entry.mjs` 的离线浏览器构建，随产品原型本地加载；不使用 CDN。生产 App 不引用此打包文件。

使用 Node.js 在临时目录复现：将 `timetable-xlsx.entry.mjs` 复制过去，执行以下命令，然后把生成的 `timetable-xlsx.js` 复制回本目录。

```sh
npm install --save-exact esbuild@0.28.2 read-excel-file@9.3.30 fflate@0.8.4
npx esbuild timetable-xlsx.entry.mjs --bundle --minify --format=iife --global-name=TimetableXlsx --target=es2020 --outfile=timetable-xlsx.js
```

打包依赖的许可见 `read-excel-file.LICENSE` 与 `fflate.LICENSE`。
