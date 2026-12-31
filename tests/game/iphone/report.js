// Runs in the page after listen.js, in the iPhone test. An ordinary Safari can't be asked from outside
// what a page does, so the page itself tells the test's web host: what it prints, what goes wrong, each
// touch, each time it moves, leaves or comes back, and each step of its start, so that a start that stands still says
// where. It also fetches orders from there, small pieces of script.
(() => {
  const load = Math.random().toString(36).slice(2, 8); // one name for each time the page is loaded
  const ask = window.fetch.bind(window);
  const wait = (ms) => new Promise((r) => setTimeout(r, ms));

  // Safari keeps a page in its memory only if nothing on it is unfinished, and a question to the host may
  // count. So before the page leaves it stops asking, gives its last answer, and is quiet until it is shown again.
  let quiet = false, leaves = false;
  test.leave = (how) => { leaves = true; setTimeout(() => { quiet = true; }, 400); setTimeout(how, 800); };

  // Whatever the page begins in the storage from now on doesn't end by itself: each answer asks the next question, for ever
  // or for so many seconds since the first time.
  test.hold = (seconds = Infinity) => {
    const { transaction } = IDBDatabase.prototype;
    let until = 0;
    IDBDatabase.prototype.transaction = function (...a) {
      until = until || performance.now() + seconds * 1000;
      const one = transaction.apply(this, a), store = one.objectStore('FILE_DATA'), next = () => { try { store.count().onsuccess = performance.now() < until ? next : null; } catch { /* the page has ended it */ } };
      next();
      return one;
    };
  };
  const held = /held=?(\d*)/.exec(location.search);
  if (held) test.hold(Number(held[1]) || Infinity);

  const notes = [];
  let sending = false;
  const send = async () => {
    if (sending) return;
    sending = true;
    while (notes.length && !quiet) {
      const some = notes.splice(0);
      try { await ask('/report?' + load, { method: 'POST', body: JSON.stringify(some) }); } catch { notes.unshift(...some); await wait(300); }
    }
    sending = false;
  };
  const note = (kind, what) => { notes.push([Math.round(performance.now()), kind, what]); send(); };

  const { texImage2D, texSubImage2D } = WebGLRenderingContext.prototype;
  test.real = { texImage2D, texSubImage2D }; // for letters.js
  note('open', { hidden: document.hidden, browser: navigator.userAgent, alone: navigator.standalone === true, address: location.href });
  let home = false; // the saves are read, and the start is over
  for (const level of ['log', 'info', 'warn', 'error', 'debug']) {
    const real = console[level];
    console[level] = (...a) => {
      const text = a.map((x) => (x && x.stack) || String(x)).join(' ');
      note(level, text);
      home = home || text.startsWith('[home]');
      real.apply(console, a);
    };
  }

  const step = (what) => { if (!home) note('step', what); };
  let says = '';
  const looking = setInterval(() => {
    const n = document.getElementById('note'), now = n && !n.hidden ? n.textContent : '';
    if (now !== says) step('it says: ' + (says = now));
    if (home) clearInterval(looking);
  }, 200);
  document.addEventListener('readystatechange', () => step('page ' + document.readyState));
  if (window.PerformanceObserver) new PerformanceObserver((list) => {
    for (const e of list.getEntries()) if (!/\/(report|orders)\?/.test(e.name)) step(`has ${e.name.split('/').pop()}, asked for at ${Math.round(e.startTime)}`);
  }).observe({ type: 'resource', buffered: true });
  for (const how of ['instantiate', 'instantiateStreaming']) {
    const real = WebAssembly[how];
    if (real) WebAssembly[how] = (...a) => {
      step('engine begins');
      const made = real.apply(WebAssembly, a);
      made.then(() => step('engine is there'), (e) => step('engine failed: ' + e));
      return made;
    };
  }
  const { open } = IDBFactory.prototype, { transaction } = IDBDatabase.prototype;
  IDBFactory.prototype.open = function (...a) {
    const asked = open.apply(this, a);
    step('storage asked');
    for (const how of ['success', 'blocked', 'error']) asked.addEventListener(how, () => step('storage ' + { success: 'open' }[how] || how));
    return asked;
  };
  IDBDatabase.prototype.transaction = function (...a) {
    const one = transaction.apply(this, a);
    step('storage reads');
    for (const how of ['complete', 'abort']) one.addEventListener(how, () => step('storage ' + { complete: 'has read' }[how] || how));
    return one;
  };
  addEventListener('error', (e) => note('error', e.message || 'not loaded: ' + (e.target.src || e.target.href)), true);
  addEventListener('unhandledrejection', (e) => note('error', 'nobody caught: ' + ((e.reason && e.reason.stack) || e.reason)));

  for (const type of ['touchstart', 'touchend', 'touchcancel'])
    addEventListener(type, (e) => { const t = e.changedTouches[0]; note('touch', { type, x: t.clientX, y: t.clientY, real: e.isTrusted }); }, true);
  const moved = () => note('moved', { scroll: [scrollX, scrollY], view: [visualViewport.offsetLeft, visualViewport.offsetTop], zoom: visualViewport.scale });
  addEventListener('scroll', moved, true);
  visualViewport.addEventListener('scroll', moved);
  visualViewport.addEventListener('resize', moved);

  document.addEventListener('visibilitychange', () => note('life', document.hidden ? 'hidden' : 'shown'));
  addEventListener('beforeunload', () => note('life', 'beforeunload'));
  addEventListener('pagehide', (e) => note('life', e.persisted ? 'pagehide, may be kept' : 'pagehide, thrown away'));
  addEventListener('pageshow', (e) => {
    note('life', e.persisted ? 'pageshow from memory' : 'pageshow, new');
    quiet = leaves = false;
    send();
  });

  (async () => {
    for (;;) {
      if (leaves) { await wait(50); continue; }
      let order;
      try { order = await (await ask('/orders?' + load)).json(); } catch { await wait(300); continue; }
      if (!order.id) continue;
      try { note('answer', { id: order.id, value: await (0, eval)(`(async () => { ${order.js} })()`) }); } catch (e) { note('answer', { id: order.id, problem: String(e) }); }
    }
  })();
})();
