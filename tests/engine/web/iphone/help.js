// Only while the lost letters are looked into: ?help=... puts another help, or none, in place of the
// page's own, which then can't get in any more.
(() => {
  const help = new URLSearchParams(location.search).get('help') || 'page';
  test.helped = 0;
  if (help === 'page') return;
  const P = WebGLRenderingContext.prototype, sub = P.texSubImage2D, make = P.texImage2D;
  const kept = new WeakMap(), bound = (gl) => gl.getParameter(gl.TEXTURE_BINDING_2D);
  P.texImage2D = function (...a) {
    if (a[6] === this.LUMINANCE_ALPHA) kept.set(bound(this), { wide: a[3], bytes: new Uint8Array(a[3] * a[4] * 2), high: a[4] });
    return make.apply(this, a);
  };
  const mine = function (...a) {
    const [target, level, x, y, w, h, format, type, data] = a;
    if (help === 'flush') { this.flush(); test.helped++; }
    const all = help === 'whole' && format === this.LUMINANCE_ALPHA && kept.get(bound(this));
    if (!all) return sub.apply(this, a);
    test.helped++;
    for (let row = 0; row < h; row++) all.bytes.set(data.subarray(row * w * 2, (row + 1) * w * 2), ((y + row) * all.wide + x) * 2);
    return sub.call(this, target, level, 0, 0, all.wide, all.high, format, type, all.bytes);
  };
  Object.defineProperty(P, 'texSubImage2D', { get: () => mine, set() {} });
})();
