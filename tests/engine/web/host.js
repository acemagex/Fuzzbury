// A plain web host for the tests: files packed with gzip, kept by the browser for ten minutes.
//
//   host(folder, { headers, page, more })
//     headers   sent with every file, beside the usual ones
//     page      changes the text of index.html on its way out
//     more      gets every request first, and says true when it has dealt with it
'use strict';
const fs = require('fs');
const path = require('path');
const http = require('http');
const zlib = require('zlib');

const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm' };

module.exports = (folder, { headers = {}, page = (text) => text, more = () => false } = {}) => {
  const packed = {};
  return http.createServer((ask, answer) => {
    if (more(ask, answer)) return;
    const name = ask.url === '/' ? 'index.html' : path.basename(ask.url.split('?')[0]);
    const file = path.join(folder, name);
    if (!fs.existsSync(file)) { answer.writeHead(404); answer.end(); return; }
    packed[name] = packed[name] || zlib.gzipSync(name === 'index.html' ? page(fs.readFileSync(file, 'utf8')) : fs.readFileSync(file));
    answer.writeHead(200, {
      'content-type': TYPES[path.extname(name)] || 'application/octet-stream', 'content-encoding': 'gzip',
      'content-length': packed[name].length, 'cache-control': 'max-age=600', ...headers,
    });
    answer.end(packed[name]);
  });
};
