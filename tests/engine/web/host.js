// A plain web host for the tests: files packed with gzip, kept by the browser for ten minutes.
//
//   host(folder, { headers, page, more, speed })
//     headers   sent with every file, beside the usual ones
//     page      changes the text of index.html on its way out
//     more      gets every request first, and says true when it has dealt with it
//     speed     megabits a second that all files share, for a browser that can't be slowed down itself
'use strict';
const fs = require('fs');
const path = require('path');
const http = require('http');
const zlib = require('zlib');

const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };

module.exports = (folder, { headers = {}, page = (text) => text, more = () => false, speed } = {}) => {
  const packed = {};
  const line = []; // what is still on its way, when the line is slow
  if (speed) setInterval(() => {
    for (let left = speed * 1e6 / 8 / 50; left > 0 && line.length;) {
      const [answer, bytes] = line.shift(), now = bytes.subarray(0, Math.min(left, 4096));
      answer.write(now);
      left -= now.length;
      if (now.length < bytes.length) line.push([answer, bytes.subarray(now.length)]); else answer.end();
    }
  }, 20).unref();
  return http.createServer((ask, answer) => {
    if (more(ask, answer)) return;
    const name = ask.url.split('?')[0].slice(1) || 'index.html';
    const file = path.join(folder, name);
    if (!file.startsWith(folder + path.sep) || !fs.existsSync(file)) { answer.writeHead(404); answer.end(); return; }
    packed[name] = packed[name] || zlib.gzipSync(name === 'index.html' ? page(fs.readFileSync(file, 'utf8')) : fs.readFileSync(file));
    answer.writeHead(200, {
      'content-type': TYPES[path.extname(name)] || 'application/octet-stream', 'content-encoding': 'gzip',
      'content-length': packed[name].length, 'cache-control': 'max-age=600', ...headers,
    });
    if (speed) line.push([answer, packed[name]]); else answer.end(packed[name]);
  });
};
