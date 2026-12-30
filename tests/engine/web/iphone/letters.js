// Runs in the page, as an order from measure.js. LÖVE keeps the letters of a font in one picture, and
// copies each new letter into it when it is first needed. In the iPhone simulator's Safari the letters
// that were there before vanished. This does the same without LÖVE: twelve letters, a few frames drawn
// with them, then a thirteenth. It counts how many of the twelve are left, and looks for the new one.
//
// `real` holds the browser's own functions, from before the page put its help around them.
async (real) => {
  const wide = 512, high = 256, canvas = document.createElement('canvas');
  canvas.width = wide;
  canvas.height = high;
  const gl = canvas.getContext('webgl', { preserveDrawingBuffer: true });
  const program = gl.createProgram();
  for (const [type, text] of [
    [gl.VERTEX_SHADER, 'attribute vec2 p; varying vec2 at; void main() { at = p; gl_Position = vec4(p * 2.0 - 1.0, 0.0, 1.0); }'],
    [gl.FRAGMENT_SHADER, 'precision mediump float; uniform sampler2D t; varying vec2 at; void main() { gl_FragColor = vec4(vec3(texture2D(t, at).a), 1.0); }'],
  ]) {
    const shader = gl.createShader(type);
    gl.shaderSource(shader, text);
    gl.compileShader(shader);
    gl.attachShader(program, shader);
  }
  gl.bindAttribLocation(program, 0, 'p');
  gl.linkProgram(program);
  gl.useProgram(program);
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([0, 0, 1, 0, 0, 1, 1, 1]), gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0);
  gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
  gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1);

  const draw = () => gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  const frames = async (n) => { for (let i = 0; i < n; i++) { await new Promise((r) => requestAnimationFrame(r)); draw(); } };
  const own = { texSubImage2D: (...a) => real.texSubImage2D.call(gl, ...a) };
  async function attempt(copy, format, bytes, before) {
    gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
    for (const [what, how] of [[gl.TEXTURE_MIN_FILTER, gl.NEAREST], [gl.TEXTURE_MAG_FILTER, gl.NEAREST], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, what, how);
    const letter = (i) => copy.texSubImage2D(gl.TEXTURE_2D, 0, 2 + i * 30, 2, 20, 20, format, gl.UNSIGNED_BYTE, new Uint8Array(20 * 20 * bytes).fill(255));
    gl.texImage2D(gl.TEXTURE_2D, 0, format, wide, high, 0, format, gl.UNSIGNED_BYTE, null);
    copy.texSubImage2D(gl.TEXTURE_2D, 0, 0, 0, wide, high, format, gl.UNSIGNED_BYTE, new Uint8Array(wide * high * bytes));
    for (let i = 0; i < 12; i++) letter(i);
    draw();
    await frames(5);
    before();
    letter(12);
    draw();
    await frames(5);
    const dot = new Uint8Array(4), there = (i) => { gl.readPixels(12 + i * 30, 12, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, dot); return dot[0] > 128; };
    const old = [...Array(12).keys()].filter(there).length, wrong = gl.getError();
    return `${old} of 12 left, the new one ${there(12) ? 'there' : 'MISSING'}` + (wrong ? `, error ${wrong}` : '');
  }
  const found = {}, nothing = () => {};
  for (const [name, format, bytes] of [['letters (LUMINANCE_ALPHA)', gl.LUMINANCE_ALPHA, 2], ['full colour (RGBA)', gl.RGBA, 4], ['ALPHA', gl.ALPHA, 1]]) {
    found[name] = await attempt(own, format, bytes, nothing);
    found[name + ', flush before it'] = await attempt(own, format, bytes, () => gl.flush());
    found[name + ', finish before it'] = await attempt(own, format, bytes, () => gl.finish());
    found[name + ', with the page\'s help'] = await attempt(gl, format, bytes, nothing);
  }
  return found;
}
