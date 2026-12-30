// Only while the lost letters are looked into: tries possible helps on the real game, one for each load
// of the page (?help=...). Counts how often each one had to act.
(() => {
  const help = new URLSearchParams(location.search).get('help') || 'none';
  test.helped = 0;
  const P = WebGLRenderingContext.prototype, sub = P.texSubImage2D, make = P.texImage2D, elements = P.drawElements;
  const sizes = new WeakMap();
  const bound = (gl) => gl.getParameter(gl.TEXTURE_BINDING_2D);
  P.texImage2D = function (...a) {
    if (a[0] === this.TEXTURE_2D && a.length === 9) sizes.set(bound(this), a[3] + 'x' + a[4]);
    return make.apply(this, a);
  };
  let dirty = false, copied = null, again = [];
  P.texSubImage2D = function (...a) {
    const [target, level, x, y, w, h, format, type, data] = a;
    if (target !== this.TEXTURE_2D || format !== this.LUMINANCE_ALPHA) return sub.apply(this, a);
    const big = sizes.get(bound(this)) === w + 'x' + h;
    const done = (f) => { test.helped++; f.call(this); };
    if (big && help === 'no-big') { test.helped++; return undefined; }
    if (big && help === 'big-as-texImage') { test.helped++; return make.call(this, target, level, format, w, h, 0, format, type, data); }
    if (big && help === 'flush-before-big') done(this.flush);
    sub.apply(this, a);
    if (big && help === 'flush-after-big') done(this.flush);
    if (big && help === 'finish-after-big') done(this.finish);
    if (help === 'flush-after-each') done(this.flush);
    dirty = true;
    copied = this;
    if (!big && help === 'again-next-frame') again.push([this, bound(this), [target, level, x, y, w, h, format, type, data.slice()]]);
    return undefined;
  };
  P.drawElements = function (...a) {
    if (dirty && help === 'finish-before-draw') { this.finish(); test.helped++; }
    dirty = false;
    return elements.apply(this, a);
  };
  const frame = window.requestAnimationFrame.bind(window);
  window.requestAnimationFrame = (f) => frame((t) => {
    const now = again;
    again = [];
    for (const [gl, texture, a] of now) {
      const before = bound(gl);
      gl.bindTexture(gl.TEXTURE_2D, texture);
      sub.apply(gl, a);
      gl.bindTexture(gl.TEXTURE_2D, before);
      test.helped++;
    }
    f(t);
    if (copied && help === 'finish-after-frame') { copied.finish(); test.helped++; }
    copied = null;
  });
})();
