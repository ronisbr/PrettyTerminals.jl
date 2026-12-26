// Description /////////////////////////////////////////////////////////////////////////////
//
// Typeset LaTeX expressions with MathJax and write each of them as an SVG file.
//
// Usage:
//
//     node mathjax_typeset.js <mathjax> <font> <jobs> <output> <font size> <cell width>
//         <cell height>
//
// `<mathjax>` and `<font>` are the directories of the packages `mathjax` and
// `@mathjax/mathjax-newcm-font`. `<jobs>` is a file in which each line has a color, a tab,
// and an expression encoded in Base64. The expression of the line `n` is written to the
// file `<output>/<n>.svg`, unless it is not valid. The image has the given color, a font
// with `<font size>` pixels, and a size that is a whole number of cells.
//
////////////////////////////////////////////////////////////////////////////////////////////

const fs = require('fs');
const path = require('path');
const {pathToFileURL} = require('url');

const [mathjaxDir, fontDir, jobsFile, outputDir] = process.argv.slice(2, 6);
const [fontSize, cellWidth, cellHeight] = process.argv.slice(6, 9).map(Number);

const jobs = fs
  .readFileSync(jobsFile, 'utf8')
  .split('\n')
  .filter((line) => line.length > 0);

// MathJax imports its files by their paths. On Windows, Node only imports an absolute path
// if it is converted to a URL. This must be set before MathJax is loaded.
global.MathJax = {
  loader: {
    require: (file) => import(path.isAbsolute(file) ? pathToFileURL(file).href : file),
  },
};

require(path.join(mathjaxDir, 'node-main.cjs'))
  .init({
    loader: {
      load: ['input/tex', 'output/svg'],
      paths: {'mathjax-newcm': fontDir},
    },
    svg: {fontCache: 'none'},
  })
  .then(async (MathJax) => {
    for (let i = 0; i < jobs.length; i++) {
      const [color, encoded] = jobs[i].split('\t');
      const source = Buffer.from(encoded, 'base64').toString('utf8');

      const node = await MathJax.tex2svgPromise(source, {display: true});
      let svg = MathJax.startup.adaptor.innerHTML(node);

      // An expression that is not valid is typeset as an error message.
      if (/data-mjx-error/.test(svg)) continue;

      const box = svg.match(/viewBox="([-\d.]+) ([-\d.]+) ([-\d.]+) ([-\d.]+)"/);
      if (!box) continue;

      // The units of the view box are thousandths of the size of the font. The view box
      // is enlarged around the expression up to a whole number of cells.
      const [x, y, width, height] = box.slice(1, 5).map(Number);
      const scale = fontSize / 1000;

      const columns = Math.max(Math.ceil((width * scale) / cellWidth), 1);
      const rows = Math.max(Math.ceil((height * scale) / cellHeight), 1);

      const fullWidth = (columns * cellWidth) / scale;
      const fullHeight = (rows * cellHeight) / scale;

      const left = x - (fullWidth - width) / 2;
      const top = y - (fullHeight - height) / 2;

      svg = svg
        .replace(/viewBox="[^"]*"/, `viewBox="${left} ${top} ${fullWidth} ${fullHeight}"`)
        .replace(/width="[^"]*"/, `width="${columns * cellWidth}px"`)
        .replace(/height="[^"]*"/, `height="${rows * cellHeight}px"`)
        .replace(/currentColor/g, color);

      fs.writeFileSync(path.join(outputDir, `${i + 1}.svg`), svg);
    }
  })
  .catch((error) => {
    console.error(error.message);
    process.exit(1);
  });
