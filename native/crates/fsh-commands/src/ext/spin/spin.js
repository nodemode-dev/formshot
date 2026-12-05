(function () {
  "use strict";

  var m = window.FORMSHOT_SPIN;
  var root = document.documentElement;
  if (m && m.frame && m.frame.width > 0 && m.frame.height > 0) {
    root.style.setProperty("--ar", String(m.frame.width / m.frame.height));
    if (m.background && m.background.mode === "colour" && m.background.colour) {
      root.style.setProperty("--stage-bg", m.background.colour);
    }
    if (m.title) {
      document.title = m.title;
    }
  }

  function setText(el, s) {
    if (el.textContent !== s) {
      el.textContent = s;
    }
  }

  function setAttr(el, k, v) {
    if (el.getAttribute(k) !== v) {
      el.setAttribute(k, v);
    }
  }

  function setHidden(el, h) {
    if (el.hidden !== h) {
      el.hidden = h;
    }
  }

  function start() {
    var stage = document.getElementById("stage");
    var canvas = document.getElementById("view");
    var note = document.getElementById("note");
    var full = document.getElementById("full");
    var fullImg = document.getElementById("full-img");
    var zoomBtn = document.getElementById("zoom");
    var titleEl = document.getElementById("title");
    var angleEl = document.getElementById("angle");
    var hintEl = document.getElementById("hint");
    var ctx = canvas.getContext("2d");

    if (!m || !m.views || !m.sprite || !(m.columns > 0) || !(m.rows > 0)) {
      setText(note, "This folder has no spin manifest (manifest.js).");
      setHidden(zoomBtn, true);
      return;
    }

    var cols = m.columns;
    var rows = m.rows;
    var sprite = m.sprite;
    var inertia = m.inertia !== false;
    var byCell = {};
    m.views.forEach(function (v) {
      byCell[v.row + "_" + v.column] = v;
    });

    var pos = (m.start && m.start.column) || 0;
    var rowPos = (m.start && m.start.row) || 0;
    var shown = { row: -1, column: -1, size: "" };
    var sheet = null;
    var preview = null;
    var zoomed = false;
    var pan = { x: 0, y: 0, scale: 1, w: 0, h: 0 };
    var wanted = "";
    var drag = null;
    var samples = [];
    var spinV = 0;
    var raf = 0;
    var lastT = 0;

    setText(titleEl, m.title || "");
    setText(hintEl, rows > 1 ? "Drag to turn and tilt" : "Drag to turn");

    function column() {
      var c = Math.round(pos) % cols;
      return c < 0 ? c + cols : c;
    }

    function row() {
      return Math.max(0, Math.min(rows - 1, Math.round(rowPos)));
    }

    function current() {
      return byCell[row() + "_" + column()];
    }

    function fmt(a) {
      var d = Math.round(a * 10) / 10;
      return (d % 1 === 0 ? d.toFixed(0) : d.toFixed(1)) + "°";
    }

    function fitCanvas() {
      var dpr = window.devicePixelRatio || 1;
      var w = Math.max(1, Math.round(stage.clientWidth * dpr));
      var h = Math.max(1, Math.round(stage.clientHeight * dpr));
      if (canvas.width !== w || canvas.height !== h) {
        canvas.width = w;
        canvas.height = h;
      }
      return w + "x" + h;
    }

    function draw(force) {
      var r = row();
      var c = column();
      var size = fitCanvas();
      if (!force && shown.row === r && shown.column === c && shown.size === size) {
        return;
      }
      var v = current();
      if (sheet) {
        ctx.clearRect(0, 0, canvas.width, canvas.height);
        ctx.imageSmoothingEnabled = true;
        ctx.imageSmoothingQuality = "high";
        ctx.drawImage(sheet, c * sprite.cell_width, r * sprite.cell_height, sprite.cell_width, sprite.cell_height, 0, 0, canvas.width, canvas.height);
      } else if (preview) {
        ctx.clearRect(0, 0, canvas.width, canvas.height);
        ctx.drawImage(preview, 0, 0, canvas.width, canvas.height);
      }
      if (sheet || preview) {
        shown.row = r;
        shown.column = c;
        shown.size = size;
      }
      setAttr(stage, "data-row", String(r));
      setAttr(stage, "data-column", String(c));
      if (v) {
        var a = ((v.azimuth % 360) + 360) % 360;
        setText(angleEl, rows > 1 ? fmt(a) + " · " + fmt(v.elevation) : fmt(a));
      }
      if (zoomed) {
        loadFull();
      }
    }

    function layoutFull() {
      var sw = stage.clientWidth;
      var sh = stage.clientHeight;
      var nw = fullImg.naturalWidth;
      var nh = fullImg.naturalHeight;
      if (!nw || !nh) {
        return;
      }
      var dpr = window.devicePixelRatio || 1;
      var scale = Math.max(Math.min(sw / nw, sh / nh), 1 / dpr);
      if (pan.w !== nw || pan.h !== nh || pan.scale !== scale) {
        pan.w = nw;
        pan.h = nh;
        pan.scale = scale;
        pan.x = (sw - nw * scale) / 2;
        pan.y = (sh - nh * scale) / 2;
        fullImg.style.width = nw * scale + "px";
        fullImg.style.height = nh * scale + "px";
      }
      clampPan();
    }

    function clampPan() {
      var sw = stage.clientWidth;
      var sh = stage.clientHeight;
      var dw = pan.w * pan.scale;
      var dh = pan.h * pan.scale;
      pan.x = dw <= sw ? (sw - dw) / 2 : Math.min(0, Math.max(sw - dw, pan.x));
      pan.y = dh <= sh ? (sh - dh) / 2 : Math.min(0, Math.max(sh - dh, pan.y));
      fullImg.style.transform = "translate(" + pan.x + "px," + pan.y + "px)";
    }

    function loadFull() {
      var v = current();
      if (!v) {
        return;
      }
      var src = v.file;
      if (wanted === src) {
        return;
      }
      wanted = src;
      setText(note, "Loading the full frame");
      setHidden(note, false);
      var img = new Image();
      img.onload = function () {
        if (wanted !== src || !zoomed) {
          return;
        }
        var put = function () {
          if (wanted !== src || !zoomed) {
            return;
          }
          fullImg.src = src;
          setHidden(full, false);
          setHidden(note, true);
          layoutFull();
        };
        if (img.decode) {
          img.decode().then(put, put);
        } else {
          put();
        }
      };
      img.onerror = function () {
        if (wanted === src) {
          setText(note, "The full frame could not be loaded");
        }
      };
      img.src = src;
    }

    function setZoom(on) {
      zoomed = on;
      setAttr(zoomBtn, "aria-pressed", on ? "true" : "false");
      if (on) {
        loadFull();
      } else {
        wanted = "";
        setHidden(full, true);
        if (sheet) {
          setHidden(note, true);
        }
      }
    }

    function stopSpin() {
      spinV = 0;
      if (raf) {
        cancelAnimationFrame(raf);
        raf = 0;
      }
    }

    function tick(t) {
      var dt = lastT ? Math.min(0.05, (t - lastT) / 1000) : 0;
      lastT = t;
      pos += spinV * dt;
      spinV *= Math.exp(-3.5 * dt);
      draw(false);
      if (Math.abs(spinV) > 0.6) {
        raf = requestAnimationFrame(tick);
      } else {
        raf = 0;
        pos = Math.round(pos);
        draw(false);
      }
    }

    function perColumn() {
      return Math.max(3, stage.clientWidth / cols);
    }

    function perRow() {
      return Math.max(24, stage.clientHeight / (rows * 2));
    }

    stage.addEventListener("pointerdown", function (e) {
      if (e.button !== undefined && e.button !== 0) {
        return;
      }
      stopSpin();
      stage.focus({ preventScroll: true });
      if (stage.setPointerCapture) {
        stage.setPointerCapture(e.pointerId);
      }
      drag = { id: e.pointerId, x: e.clientX, y: e.clientY, pos: pos, row: rowPos, px: pan.x, py: pan.y };
      samples = [{ t: e.timeStamp, pos: pos }];
      stage.classList.add("dragging");
      e.preventDefault();
    });

    stage.addEventListener("pointermove", function (e) {
      if (!drag || e.pointerId !== drag.id) {
        return;
      }
      var dx = e.clientX - drag.x;
      var dy = e.clientY - drag.y;
      if (zoomed) {
        pan.x = drag.px + dx;
        pan.y = drag.py + dy;
        clampPan();
        return;
      }
      pos = drag.pos - dx / perColumn();
      if (rows > 1) {
        rowPos = Math.max(0, Math.min(rows - 1, drag.row + dy / perRow()));
      }
      samples.push({ t: e.timeStamp, pos: pos });
      while (samples.length > 2 && e.timeStamp - samples[0].t > 100) {
        samples.shift();
      }
      draw(false);
    });

    function release(e) {
      if (!drag || e.pointerId !== drag.id) {
        return;
      }
      drag = null;
      stage.classList.remove("dragging");
      if (zoomed) {
        return;
      }
      rowPos = row();
      var a = samples[0];
      var b = samples[samples.length - 1];
      var dt = a && b ? (b.t - a.t) / 1000 : 0;
      if (inertia && e.type === "pointerup" && dt > 0.01 && e.timeStamp - b.t < 80) {
        spinV = (b.pos - a.pos) / dt;
      }
      if (Math.abs(spinV) > 2) {
        lastT = 0;
        raf = requestAnimationFrame(tick);
      } else {
        spinV = 0;
        pos = Math.round(pos);
        draw(false);
      }
    }

    stage.addEventListener("pointerup", release);
    stage.addEventListener("pointercancel", release);

    window.addEventListener("keydown", function (e) {
      if (e.altKey || e.ctrlKey || e.metaKey) {
        return;
      }
      var k = e.key;
      var handled = true;
      if (k === "ArrowLeft") {
        stopSpin();
        pos = Math.round(pos) + 1;
      } else if (k === "ArrowRight") {
        stopSpin();
        pos = Math.round(pos) - 1;
      } else if (k === "ArrowUp") {
        rowPos = Math.min(rows - 1, row() + 1);
      } else if (k === "ArrowDown") {
        rowPos = Math.max(0, row() - 1);
      } else if (k === "Home") {
        stopSpin();
        pos = (m.start && m.start.column) || 0;
        rowPos = (m.start && m.start.row) || 0;
      } else if (k === "z" || k === "Z") {
        setZoom(!zoomed);
      } else if (k === "Escape" && zoomed) {
        setZoom(false);
      } else {
        handled = false;
      }
      if (handled) {
        e.preventDefault();
        draw(false);
      }
    });

    zoomBtn.addEventListener("click", function () {
      setZoom(!zoomed);
    });

    if (window.ResizeObserver) {
      new ResizeObserver(function () {
        draw(false);
        if (zoomed && !full.hidden) {
          layoutFull();
        }
      }).observe(stage);
    } else {
      window.addEventListener("resize", function () {
        draw(false);
      });
    }

    var first = current();
    if (first) {
      var p = new Image();
      p.onload = function () {
        if (!sheet) {
          preview = p;
          draw(true);
        }
      };
      p.src = first.file;
    }

    var s = new Image();
    s.onload = function () {
      sheet = s;
      preview = null;
      setHidden(note, true);
      draw(true);
    };
    s.onerror = function () {
      setText(note, "The sprite sheet " + sprite.file + " could not be loaded");
    };
    s.src = sprite.file;
    draw(true);
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", start);
  } else {
    start();
  }
})();
