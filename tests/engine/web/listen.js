// Runs in the page before anything else, in every web test. Notes when each line was printed, and
// listens to what goes to the speakers (muting happens after that).
(() => {
  const t = window.test = { lines: [], loud: [] };
  const log = console.log;
  console.log = (...a) => { t.lines.push([performance.now(), a.join(' ')]); log(...a); };
  const connect = AudioNode.prototype.connect;
  AudioNode.prototype.connect = function (to, ...more) {
    if (to instanceof AudioDestinationNode) {
      if (!t.ear) {
        t.context = this.context;
        t.ear = this.context.createAnalyser();
        const heard = new Float32Array(t.ear.fftSize);
        setInterval(() => {
          t.ear.getFloatTimeDomainData(heard);
          const peak = Math.max(...heard.map(Math.abs));
          if (peak > 0.01) t.loud.push([performance.now(), peak]);
        }, 20);
      }
      connect.call(this, t.ear);
    }
    return connect.call(this, to, ...more);
  };
})();
