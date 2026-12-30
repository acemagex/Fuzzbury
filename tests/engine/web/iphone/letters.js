// Runs in the page, as an order from measure.js. LÖVE keeps the letters of a font in one texture: it
// makes it, fills it with "nothing" in one big copy, and adds twelve letters with small ones, all before
// it draws. In the iPhone simulator's Safari those letters were lost. This does the same without LÖVE,
// in several ways, and counts how many of the twelve can be seen.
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
  const seen = () => {
    draw();
    const dot = new Uint8Array(4);
    let n = 0;
    for (let i = 0; i < 12; i++) {
      gl.readPixels(12 + i * 30, 12, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, dot);
      if (dot[0] > 128) n++;
    }
    return n;
  };
  const sub = (own, ...a) => (own ? real.texSubImage2D.call(gl, ...a) : gl.texSubImage2D(...a));
  const ways = (format, bytes, own = true) => {
    const nothing = new Uint8Array(wide * high * bytes), letter = new Uint8Array(20 * 20 * bytes).fill(255);
    return {
      empty: () => gl.texImage2D(gl.TEXTURE_2D, 0, format, wide, high, 0, format, gl.UNSIGNED_BYTE, null),
      whole: () => gl.texImage2D(gl.TEXTURE_2D, 0, format, wide, high, 0, format, gl.UNSIGNED_BYTE, nothing),
      fill: () => sub(own, gl.TEXTURE_2D, 0, 0, 0, wide, high, format, gl.UNSIGNED_BYTE, nothing),
      letters: (after = () => {}) => { for (let i = 0; i < 12; i++) { sub(own, gl.TEXTURE_2D, 0, 2 + i * 30, 2, 20, 20, format, gl.UNSIGNED_BYTE, letter); after(); } },
    };
  };
  const la = ways(gl.LUMINANCE_ALPHA, 2), rgba = ways(gl.RGBA, 4), a = ways(gl.ALPHA, 1), helped = ways(gl.LUMINANCE_ALPHA, 2, false);
  const all = {
    'as LÖVE does it': () => { la.empty(); la.fill(); la.letters(); },
    'as LÖVE does it, with the page\'s help': () => { helped.empty(); helped.fill(); helped.letters(); },
    'the same in full colour': () => { rgba.empty(); rgba.fill(); rgba.letters(); },
    'the same in alpha only': () => { a.empty(); a.fill(); a.letters(); },
    'without the big copy': () => { la.empty(); la.letters(); },
    'the big copy while making it': () => { la.whole(); la.letters(); },
    'flush after the big copy': () => { la.empty(); la.fill(); gl.flush(); la.letters(); },
    'finish after the big copy': () => { la.empty(); la.fill(); gl.finish(); la.letters(); },
    'one draw after the big copy': () => { la.empty(); la.fill(); draw(); la.letters(); },
    'flush after each letter': () => { la.empty(); la.fill(); la.letters(() => gl.flush()); },
    'one draw after each letter': () => { la.empty(); la.fill(); la.letters(draw); },
    'the letters twice': () => { la.empty(); la.fill(); la.letters(); la.letters(); },
    'the letters again after a draw': () => { la.empty(); la.fill(); la.letters(); draw(); la.letters(); },
  };
  const fresh = () => {
    const texture = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, texture);
    for (const [what, how] of [[gl.TEXTURE_MIN_FILTER, gl.NEAREST], [gl.TEXTURE_MAG_FILTER, gl.NEAREST], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, what, how);
    return texture;
  };
  const other = fresh();
  rgba.whole();
  const found = {};
  for (const [name, way] of Object.entries(all)) {
    fresh();
    way();
    const now = seen();

    // The second time as in a game: something else was drawn just before, and nothing is read back for three frames.
    const frame = () => new Promise((r) => requestAnimationFrame(r));
    await frame();
    gl.bindTexture(gl.TEXTURE_2D, other);
    draw();
    gl.bindTexture(gl.TEXTURE_2D, fresh());
    way();
    draw();
    for (let i = 0; i < 3; i++) { await frame(); draw(); }
    const wrong = gl.getError();
    found[name] = `${now}, in a game's frame ${seen()}` + (wrong ? `, error ${wrong}` : '');
  }
  return found;
}
