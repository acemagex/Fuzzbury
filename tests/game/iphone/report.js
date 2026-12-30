// Runs in the page after listen.js, in the iPhone test. An ordinary Safari can't be asked from outside
// what a page does, so the page itself tells the test's web host: what it prints, what goes wrong, each
// touch, and each time it moves, leaves or comes back. It also fetches orders from there, small pieces of script.
(() => {
  const load = Math.random().toString(36).slice(2, 8); // one name for each time the page is loaded
  const ask = window.fetch.bind(window);
  const wait = (ms) => new Promise((r) => setTimeout(r, ms));

  // Safari keeps a page in its memory only if nothing on it is unfinished, and a question to the host may
  // count. So before the page leaves it stops asking, gives its last answer, and is quiet until it is shown again.
  let quiet = false, leaves = false;
  test.leave = (how) => { leaves = true; setTimeout(() => { quiet = true; }, 400); setTimeout(how, 800); };

  // Whatever the page begins in the storage from now on never ends by itself: each answer asks the next question.
  test.hold = () => {
    const { transaction } = IDBDatabase.prototype;
    IDBDatabase.prototype.transaction = function (...a) {
      const one = transaction.apply(this, a), store = one.objectStore('FILE_DATA'), next = () => { try { store.count().onsuccess = next; } catch { /* the page has ended it */ } };
      next();
      return one;
    };
  };
  if (/held/.test(location.search)) test.hold();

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
  for (const level of ['log', 'info', 'warn', 'error', 'debug']) {
    const real = console[level];
    console[level] = (...a) => { note(level, a.map((x) => (x && x.stack) || String(x)).join(' ')); real.apply(console, a); };
  }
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
