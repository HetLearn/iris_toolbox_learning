/* Charts of the documentation site, drawn as SVG from assets/data/<name>.json (build_chart_data.py).

   In a page:   <div class="hl-chart" data-chart="app1" data-panels="inflation share"></div>
   Thumbnail:   <div class="hl-spark" data-chart="app1" data-panel="inflation"></div>

   Text inherits the page's font and colors come from CSS variables (stylesheets/extra.css), so a chart follows
   the light and dark schemes without a redraw. Every chart has a table of its values below it. No dependencies. */
(function () {
  "use strict";

  const BASE = new URL("../assets/data/", document.currentScript.src);
  const NS = "http://www.w3.org/2000/svg";
  const cache = new Map();

  const load = (name) => {
    if (!cache.has(name)) {
      cache.set(name, fetch(new URL(name + ".json", BASE)).then((r) => {
        if (!r.ok) throw new Error(r.status + " " + name);
        return r.json();
      }));
    }
    return cache.get(name);
  };

  // ------------------------------------------------------------------------------------------- small helpers
  const el = (tag, cls, text) => {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined) e.textContent = text;
    return e;
  };
  const svg = (tag, attrs, parent) => {
    const e = document.createElementNS(NS, tag);
    for (const k in attrs) if (attrs[k] !== null && attrs[k] !== undefined) e.setAttribute(k, attrs[k]);
    if (parent) parent.appendChild(e);
    return e;
  };
  const q2i = (q) => 4 * +q.slice(0, 4) + +q.slice(5) - 1;
  const i2q = (i) => Math.floor(i / 4) + "Q" + ((i % 4) + 1);
  const minus = (s) => s.replace("-", "\u2212");
  const decimals = (step) => { const s = String(+step.toPrecision(6)); return s.includes(".") ? s.split(".")[1].length : 0; };
  const fmt = (v, d) => (v === null || v === undefined ? "n/a" : minus(v.toFixed(d)));
  const ticks = ([lo, hi, step]) => {
    const out = [];
    for (let k = 0; lo + k * step <= hi + 1e-9; k++) out.push(+(lo + k * step).toFixed(6));
    return out;
  };
  const at = (s, i) => { const v = s.v[i - q2i(s.from)]; return v === undefined ? null : v; };
  const keyClass = (d) => "hl-k-" + d.key + (d.style ? " hl-s-" + d.style : "");
  // text width in the page's own font
  const pen = document.createElement("canvas").getContext("2d");
  const width = (text, size, weight) => {
    pen.font = (weight || 400) + " " + size + "px " + getComputedStyle(document.body).fontFamily;
    return pen.measureText(text).width;
  };

  // ------------------------------------------------------------------------------------------------- legend
  const swatch = (d) => {
    const w = 26, h = 12;
    const s = svg("svg", { width: w, height: h, viewBox: `0 0 ${w} ${h}`, "aria-hidden": "true", class: keyClass(d) });
    if (d.mark === "band") svg("rect", { x: 1, y: 1, width: w - 2, height: h - 2, rx: 2, class: "hl-band" }, s);
    else if (d.mark === "bar") svg("rect", { x: 5, y: 1, width: 16, height: 10, rx: 2, class: "hl-bar" }, s);
    else if (d.mark === "dot") svg("circle", { cx: w / 2, cy: h / 2, r: 4.5, class: "hl-dot" }, s);
    else if (d.mark === "interval") {
      svg("line", { x1: 1, x2: w - 1, y1: h / 2, y2: h / 2, class: "hl-span" }, s);
      svg("circle", { cx: w / 2, cy: h / 2, r: 4, class: "hl-dot" }, s);
    }
    else {
      svg("line", { x1: 1, x2: w - 1, y1: h / 2, y2: h / 2, class: "hl-line" }, s);
      if (d.style === "dots") for (const x of [7, 19]) svg("circle", { cx: x, cy: h / 2, r: 2.6, class: "hl-pin" }, s);
    }
    return s;
  };
  const legend = (items) => {
    const ul = el("ul", "hl-legend");
    for (const d of items) {
      const li = el("li");
      li.append(swatch(d), el("span", null, d.label));
      ul.append(li);
    }
    return ul;
  };

  // ------------------------------------------------------------------------------------------------ tooltip
  const tip = (host) => {
    const box = el("div", "hl-tip");
    box.hidden = true;
    host.append(box);
    return {
      show(title, list, x, y) {
        box.replaceChildren(el("div", "hl-tip__title", title));
        for (const [d, value] of list) {
          const row = el("div", "hl-tip__row");
          row.append(swatch(d), el("strong", null, value), el("span", null, d.label));
          box.append(row);
        }
        box.hidden = false;
        const w = box.offsetWidth, W = host.clientWidth;
        box.style.left = Math.max(0, Math.min(W - w, x + 14 + w > W ? x - w - 14 : x + 14)) + "px";
        box.style.top = Math.max(0, y) + "px";
      },
      hide() { box.hidden = true; },
    };
  };

  // -------------------------------------------------------------------------------------------- line panels
  const linePath = (s, X, Y) => {
    let d = "", pen = false;
    s.v.forEach((v, k) => {
      if (v === null) { pen = false; return; }
      d += (pen ? "L" : "M") + X(q2i(s.from) + k).toFixed(1) + " " + Y(v).toFixed(1);
      pen = true;
    });
    return d;
  };
  const bandPath = (b, X, Y) => {
    const n = b.lo.length, x = (k) => X(q2i(b.from) + k).toFixed(1);
    let d = "";
    for (let k = 0; k < n; k++) d += (k ? "L" : "M") + x(k) + " " + Y(b.hi[k]).toFixed(1);
    for (let k = n - 1; k >= 0; k--) d += "L" + x(k) + " " + Y(b.lo[k]).toFixed(1);
    return d + "Z";
  };

  // The years of the axis: every 1, 2, 5 or 10 years, as many as fit.
  const yearTicks = (i0, i1, w) => {
    const first = Math.ceil(i0 / 4), last = Math.floor(i1 / 4);
    for (const step of [1, 2, 5, 10, 20]) {
      const out = [];
      for (let y = Math.ceil(first / step) * step; y <= last; y += step) out.push(y);
      if (out.length * 44 <= w || step === 20) return out;
    }
  };

  // The place of a reference line's label, above or below the line, where the data come least near it.
  const freeSpot = (p, r, X, Y, x0, x1) => {
    const w = width(r.label, 12);
    let best = null;
    for (const below of [0, 1]) {
      const top = Y(r.y) + (below ? 4 : -16), bottom = top + 13;
      for (let k = 0; k <= 24; k++) {
        const x = x0 + ((x1 - x0) * k) / 24;
        let room = 12;
        for (const d of p.lines) d.v.forEach((v, j) => {
          const px = X(q2i(d.from) + j);
          if (v !== null && px > x - 6 && px < x + w + 6) room = Math.min(room, Math.max(top - Y(v), Y(v) - bottom));
        });
        if (!best || room > best.room + 0.5) best = { room, x, y: bottom - 2 };
      }
    }
    return [best.x, best.y];
  };

  function drawPanel(chart, p, W, group) {
    const host = el("div", "hl-panel");
    const head = el("div", "hl-panel__head");
    head.append(el("span", "hl-panel__title", p.title), el("span", "hl-panel__unit", p.unit));
    const plot = el("div", "hl-plot");
    host.append(head, plot);

    const [i0, i1] = chart.x.map(q2i);
    const H = chart.columns === 1 ? Math.max(200, Math.min(270, W * 0.36)) : Math.max(170, Math.min(230, W * 0.62));
    const yt = ticks(p.y), yd = decimals(p.y[2]);
    const m = { t: 8, r: 10, b: 24, l: Math.ceil(Math.max(...yt.map((v) => width(fmt(v, yd), 12)))) + 10 };
    const X = (i) => m.l + ((i - i0) / (i1 - i0)) * (W - m.l - m.r);
    const Y = (v) => m.t + ((p.y[1] - v) / (p.y[1] - p.y[0])) * (H - m.t - m.b);
    const s = svg("svg", { width: W, height: H, viewBox: `0 0 ${W} ${H}`, class: "hl-svg", tabindex: 0, role: "img",
      "aria-label": `${p.title}, ${p.unit}: ${p.lines.map((d) => d.label).join(", ")}. The values are in the table below the chart.` });
    plot.append(s);

    if (chart.shade) {
      const a = X(q2i(chart.shade.from)), b = X(q2i(chart.shade.to));
      svg("rect", { x: a, y: m.t, width: b - a, height: H - m.t - m.b, class: "hl-shade" }, s);
    }
    for (const v of yt) {
      svg("line", { x1: m.l, x2: W - m.r, y1: Y(v), y2: Y(v), class: v === 0 && p.y[0] < 0 ? "hl-zero" : "hl-grid" }, s);
      svg("text", { x: m.l - 8, y: Y(v) + 4, class: "hl-tick", "text-anchor": "end" }, s).textContent = fmt(v, yd);
    }
    for (const y of yearTicks(i0, i1, W - m.l - m.r)) {
      const x = X(4 * y);
      svg("line", { x1: x, x2: x, y1: H - m.b, y2: H - m.b + 4, class: "hl-axis" }, s);
      svg("text", { x, y: H - 6, class: "hl-tick", "text-anchor": x > W - 14 ? "end" : "middle" }, s).textContent = y;
    }
    svg("line", { x1: m.l, x2: W - m.r, y1: H - m.b, y2: H - m.b, class: "hl-axis" }, s);

    if (chart.mark) {                              // its label at the top, or at the bottom where a line runs through the top
      const x = X(q2i(chart.mark.at)), w = width(chart.mark.label, 12), places = [m.t + 10, H - m.b - 7];
      const taken = (y) => p.lines.some((d) => d.v.some((v, j) => {
        const px = X(q2i(d.from) + j);
        return v !== null && px > x - w - 10 && px < x - 2 && Y(v) > y - 15 && Y(v) < y + 5;
      }));
      svg("line", { x1: x, x2: x, y1: m.t, y2: H - m.b, class: "hl-mark" }, s);
      svg("text", { x: x - 6, y: places.find((y) => !taken(y)) || places[0], class: "hl-note", "text-anchor": "end" }, s).textContent = chart.mark.label;
    }
    for (const b of p.bands || []) svg("path", { d: bandPath(b, X, Y), class: "hl-band " + keyClass(b) }, s);
    for (const r of p.ref || []) svg("line", { x1: m.l, x2: W - m.r, y1: Y(r.y), y2: Y(r.y), class: "hl-ref" }, s);
    const thin = i1 - i0 > 120 ? " hl-thin" : "";
    for (const d of p.lines) {
      const g = svg("g", { class: keyClass(d) }, s);
      svg("path", { d: linePath(d, X, Y), class: "hl-line" + thin }, g);
      if (d.key === "data" && i1 - i0 < 60) d.v.forEach((v, k) => v !== null && svg("circle", { cx: X(q2i(d.from) + k), cy: Y(v), r: 1.9, class: "hl-speck" }, g));
      if (d.style === "dots") d.v.forEach((v, k) => v !== null && svg("circle", { cx: X(q2i(d.from) + k), cy: Y(v), r: 2.6, class: "hl-pin" }, g));
    }
    // words on the plot: the shaded range, reference lines
    if (chart.shade && group.first) {
      svg("text", { x: X(q2i(chart.shade.from)) + 6, y: m.t + 13, class: "hl-note" }, s).textContent = chart.shade.label;
    }
    for (const r of p.ref || []) {
      const [x, y] = freeSpot(p, r, X, Y, m.l + 6, W - m.r - width(r.label, 12) - 6);
      svg("text", { x, y, class: "hl-note hl-halo" }, s).textContent = r.label;
    }

    // crosshair, one per panel, moved together over the whole chart
    const cross = svg("g", { class: "hl-cross", visibility: "hidden" }, s);
    const vline = svg("line", { y1: m.t, y2: H - m.b }, cross);
    const pins = p.lines.map((d) => svg("circle", { r: 4, class: "hl-hot " + keyClass(d) }, cross));
    const digits = Math.max(2, yd + 1);
    const read = (i) => {
      const list = [];
      for (const d of p.lines) if (at(d, i) !== null) list.push([d, fmt(at(d, i), digits)]);
      for (const b of p.bands || []) {
        const k = i - q2i(b.from);
        if (b.lo[k] !== undefined) list.push([{ ...b, mark: "band" }, `${fmt(b.lo[k], digits)} to ${fmt(b.hi[k], digits)}`]);
      }
      return list;
    };
    const place = (i) => {
      if (i === null) { cross.setAttribute("visibility", "hidden"); return; }
      cross.setAttribute("visibility", "visible");
      vline.setAttribute("x1", X(i));
      vline.setAttribute("x2", X(i));
      p.lines.forEach((d, k) => {
        const v = at(d, i);
        pins[k].setAttribute("visibility", v === null ? "hidden" : "inherit");
        if (v !== null) { pins[k].setAttribute("cx", X(i)); pins[k].setAttribute("cy", Y(v)); }
      });
    };
    group.panels.push(place);
    const t = tip(plot);
    let now = null;
    const go = (i) => {
      now = i;
      group.panels.forEach((f) => f(i));
      const list = i === null ? [] : read(i);
      if (list.length) t.show(i2q(i), list, X(i), m.t); else t.hide();
    };
    s.addEventListener("pointermove", (e) => {
      const x = e.clientX - s.getBoundingClientRect().left;
      go(Math.max(i0, Math.min(i1, Math.round(i0 + ((x - m.l) / (W - m.l - m.r)) * (i1 - i0)))));
    });
    s.addEventListener("pointerleave", () => go(null));
    s.addEventListener("blur", () => go(null));
    s.addEventListener("keydown", (e) => {
      const step = { ArrowLeft: -1, ArrowRight: 1 }[e.key];
      if (step) { e.preventDefault(); go(Math.max(i0, Math.min(i1, (now === null ? i0 - step : now) + step))); }
      if (e.key === "Escape") go(null);
    });
    return host;
  }

  // ----------------------------------------------------------------------------------------- density curves
  // Panels with a parameter on the horizontal axis, p.x = [low, high, step]. A curve has its heights v on an even
  // grid from a to b, and mean, lo, hi (mean and 90% interval): these are what the tooltip and the table show, since
  // the heights have no meaning of their own. Mark "band" (the prior) is an area without a line; mark "interval" has no
  // heights and is drawn as a bar with a dot above the axis.
  const interval = (d, digits) => `${fmt(d.mean, digits)} (${fmt(d.lo, digits)} to ${fmt(d.hi, digits)})`;

  function drawCurve(chart, p, W) {
    const host = el("div", "hl-panel");
    const head = el("div", "hl-panel__head hl-panel__head--stacked");
    head.append(el("span", "hl-panel__title", p.title), el("span", "hl-panel__unit", p.unit));
    const plot = el("div", "hl-plot");
    host.append(head, plot);
    const H = Math.max(130, Math.min(190, W * 0.5)), m = { t: 8, r: 10, b: 24, l: 10 };
    const top = 1.06 * Math.max(...p.lines.flatMap((d) => d.v || []));
    const X = (v) => m.l + ((v - p.x[0]) / (p.x[1] - p.x[0])) * (W - m.l - m.r);
    const Y = (v) => H - m.b - (v / top) * (H - m.t - m.b);
    const digits = decimals(p.x[2]) + 1;
    const s = svg("svg", { width: W, height: H, viewBox: `0 0 ${W} ${H}`, class: "hl-svg", tabindex: 0, role: "img",
      "aria-label": `${p.title}, densities: ${p.lines.map((d) => d.label + ", mean and 90% interval " + interval(d, digits)).join("; ")}.` });
    plot.append(s);
    let tk = ticks(p.x);
    while (tk.length * 40 > W - m.l - m.r) tk = tk.filter((_, k) => k % 2 === 0);
    for (const v of tk) {
      svg("line", { x1: X(v), x2: X(v), y1: m.t, y2: H - m.b, class: "hl-grid" }, s);
      svg("text", { x: X(v), y: H - 6, class: "hl-tick", "text-anchor": v === p.x[0] ? "start" : v === p.x[1] ? "end" : "middle" }, s)
        .textContent = fmt(v, decimals(p.x[2]));
    }
    const path = (d) => d.v.map((v, k) => (k ? "L" : "M") + X(d.a + (k * (d.b - d.a)) / (d.v.length - 1)).toFixed(1) + " " + Y(v).toFixed(1)).join("");
    const area = p.lines.filter((d) => d.mark === "band"), curves = p.lines.filter((d) => !d.mark);
    for (const d of area) svg("path", { d: `${path(d)}L${X(d.b).toFixed(1)} ${Y(0)}L${X(d.a).toFixed(1)} ${Y(0)}Z`, class: "hl-band " + keyClass(d) }, s);
    svg("line", { x1: m.l, x2: W - m.r, y1: H - m.b, y2: H - m.b, class: "hl-axis" }, s);
    for (const d of curves) svg("path", { d: path(d), class: "hl-line" }, svg("g", { class: keyClass(d) }, s));
    p.lines.filter((d) => d.mark === "interval").forEach((d, k) => {
      const g = svg("g", { class: keyClass(d) }, s), y = H - m.b - 9 - 10 * k;
      svg("line", { x1: X(d.lo), x2: X(d.hi), y1: y, y2: y, class: "hl-span" }, g);
      svg("circle", { cx: X(d.mean), cy: y, r: 4, class: "hl-dot" }, g);
    });
    for (const r of p.ref || []) {
      svg("line", { x1: X(r.x), x2: X(r.x), y1: m.t, y2: H - m.b, class: "hl-ref" }, s);
      const right = X(r.x) + 6 + width(r.label, 12) < W;
      svg("text", { x: X(r.x) + (right ? 5 : -5), y: m.t + 10, class: "hl-note hl-halo", "text-anchor": right ? "start" : "end" }, s).textContent = r.label;
    }
    const t = tip(plot);
    const show = (x) => t.show("Mean (90% interval)", p.lines.map((d) => [d, interval(d, digits)]), x, m.t);
    s.addEventListener("pointermove", (e) => show(e.clientX - s.getBoundingClientRect().left));
    s.addEventListener("focus", () => show(W / 2));
    s.addEventListener("pointerleave", t.hide);
    s.addEventListener("blur", t.hide);
    return host;
  }

  // The panels of a chart on a grid, with a heading above each row that has one.
  function drawPanels(host, chart, panels) {
    const W = host.clientWidth;
    let cols = Math.min(chart.columns || 2, panels.length);
    while (cols > 1 && (W - 28 * (cols - 1)) / cols < (chart.kind === "curves" ? 160 : 215)) cols--;
    if (chart.columns === 3 && cols === 2 && chart.rows) cols = 1;
    const w = Math.floor((W - 28 * (cols - 1)) / cols);
    const group = { panels: [], first: true };
    let grid = null, row;
    for (const p of panels) {
      if (!grid || p.row !== row) {
        if (p.row) host.append(el("div", "hl-row", p.row));
        grid = el("div", "hl-grid-box");
        grid.style.gridTemplateColumns = `repeat(${cols}, minmax(0, 1fr))`;
        if (chart.kind === "curves") grid.style.alignItems = "end";       // titles of one and of two lines
        host.append(grid);
        row = p.row;
      }
      grid.append(chart.kind === "curves" ? drawCurve(chart, p, w) : drawPanel(chart, p, w, group));
      group.first = false;
    }
  }

  // ---------------------------------------------------------------------------------- dots and bars by item
  function drawItems(host, chart) {
    const W = host.clientWidth, bars = chart.kind === "bars", digits = chart.digits === undefined ? decimals(chart.x[2]) + 1 : chart.digits;
    const items = chart.items, facet = chart.facet;
    const wrap = el("div", "hl-plot");
    host.append(el("div", "hl-panel__unit hl-items__unit", chart.unit), wrap);
    const lab = Math.min(W * 0.46, Math.max(...items.map((d) => width(d.label, 14))) + 14);
    const rowH = bars ? 38 : chart.legend ? 26 : 25;
    const groups = [];
    for (const it of items) {
      const g = groups[groups.length - 1];
      if (g && g.name === it.group) g.items.push(it); else groups.push({ name: it.group, items: [it] });
    }
    const top = chart.ref ? 22 : 6, titled = groups.some((g) => g.name), gap = titled ? 30 : 0;
    const H = top + groups.length * gap + items.length * rowH + 30;
    const right = bars ? 44 : 48, x0 = lab, x1 = W - right;
    const X = (v) => x0 + ((v - chart.x[0]) / (chart.x[1] - chart.x[0])) * (x1 - x0);
    const s = svg("svg", { width: W, height: H, viewBox: `0 0 ${W} ${H}`, class: "hl-svg", role: "img",
      "aria-label": `${chart.unit}. The values are in the table below the chart.` });
    wrap.append(s);
    const t = tip(wrap), bottom = H - 26;
    let tk = ticks(chart.x);
    while (tk.length * 40 > x1 - x0) tk = tk.filter((_, k) => k % 2 === 0);
    for (const v of tk) {
      svg("line", { x1: X(v), x2: X(v), y1: top, y2: bottom, class: v === 0 && chart.x[0] < 0 ? "hl-zero" : "hl-grid" }, s);
      svg("text", { x: X(v), y: H - 8, class: "hl-tick", "text-anchor": "middle" }, s).textContent = fmt(v, decimals(chart.x[2]));
    }
    (chart.ref || []).forEach((r, k, all) => {
      svg("line", { x1: X(r.x), x2: X(r.x), y1: top - 4, y2: bottom, class: "hl-ref hl-line hl-k-" + r.key }, s);
      const left = all.length > 1 && k === 0;
      svg("text", { x: X(r.x) + (left ? -4 : 4), y: 12, class: "hl-note", "text-anchor": left ? "end" : "start" }, s)
        .textContent = `${r.label} ${fmt(r.x, chart.digits === undefined ? 2 : 0)}`;
    });
    let y = top;
    for (const g of groups) {
      if (titled) { svg("text", { x: 0, y: y + 21, class: "hl-group" }, s).textContent = g.name; y += gap; }
      for (const it of g.items) {
        const row = svg("g", { class: "hl-item", tabindex: 0 }, s);
        svg("rect", { x: 0, y, width: W, height: rowH, class: "hl-hit" }, row);
        const mid = y + rowH / 2;
        svg("text", { x: titled ? 12 : 0, y: mid + 4.5, class: "hl-label" }, row).textContent = it.label;
        if (bars) {
          it.v.forEach((d, k) => {
            const a = X(0), b = X(d.v), yy = mid - 13 + k * 14, w = Math.max(1, Math.abs(b - a));
            svg("rect", { x: Math.min(a, b), y: yy, width: w, height: 12, rx: 2, class: "hl-bar " + keyClass(d) }, row);
            svg("text", { x: b + (d.v < 0 ? -5 : 5), y: yy + 10, class: "hl-value", "text-anchor": d.v < 0 ? "end" : "start" }, row)
              .textContent = fmt(d.v, 2);
          });
        } else {
          const v0 = it.span ? it.v[1].v : chart.ref ? chart.ref[chart.from_ref].x : null;
          if (v0 !== null) svg("line", { x1: X(v0), x2: X(it.v[0].v), y1: mid, y2: mid, class: "hl-stem " + keyClass(it.v[0]) }, row);
          it.v.forEach((d) => svg("circle", { cx: X(d.v), cy: mid, r: 5, class: "hl-dot " + keyClass(d) }, row));
          if (!it.span) {
            const v = it.v[0].v, back = v0 !== null && v < v0;
            const word = fmt(v, digits), w = width(word, 13);
            let at = X(v) + (back ? -10 : 10);
            // a reference line under the number: the number moves to the far side of the line
            for (const r of chart.ref || []) {
              const a = back ? at - w : at, x = X(r.x);
              if (x > a - 3 && x < a + w + 3) at = x + (back ? -5 : 5);
            }
            svg("text", { x: at, y: mid + 4.5, class: "hl-value", "text-anchor": back ? "end" : "start" }, row)
              .textContent = word;
          }
        }
        const show = () => {
          const all = it.v.map((d) => [bars ? { ...d, mark: "bar" } : { ...d, mark: "dot" }, fmt(d.v, bars ? 2 : chart.legend ? 1 : digits)]);
          t.show((it.group && !facet ? it.group + ": " : "") + it.label, all, Math.max(...it.v.map((d) => X(d.v))), mid - top);
        };
        row.addEventListener("pointerenter", show);
        row.addEventListener("focus", show);
        row.addEventListener("pointerleave", t.hide);
        row.addEventListener("blur", t.hide);
        y += rowH;
      }
    }
  }

  // ----------------------------------------------------------------------------------------- table of values
  function valueTable(chart, panels) {
    const table = el("table"), head = el("tr"), body = el("tbody");
    const rows = [];
    if (chart.items) {
      const heads = [...new Set(chart.items.flatMap((d) => d.v.map((x) => x.label)))];
      const grouped = chart.items.some((d) => d.group);
      rows.push([...(grouped ? ["Group"] : []), "", ...heads]);
      for (const it of chart.items) rows.push([...(grouped ? [it.group] : []), it.label,
        ...heads.map((h) => { const d = it.v.find((x) => x.label === h); return d ? minus(String(d.v)) : ""; })]);
    } else if (chart.kind === "curves") {
      const heads = [...new Set(panels.flatMap((p) => p.lines.map((d) => d.label)))];
      rows.push(["Parameter", ...heads.map((h) => h + ": mean (90% interval)")]);
      for (const p of panels) rows.push([p.title, ...heads.map((h) => {
        const d = p.lines.find((x) => x.label === h);
        return d ? interval(d, decimals(p.x[2]) + 1) : "";
      })]);
    } else {
      const cols = [];
      for (const p of panels) {
        const name = (p.row ? p.row + ", " : "") + p.title.charAt(0).toLowerCase() + p.title.slice(1);
        for (const d of p.lines) cols.push([`${d.label}: ${p.row ? name : p.title}`, (i) => at(d, i)]);
        for (const b of p.bands || []) {
          cols.push([`${b.label}, low: ${p.row ? name : p.title}`, (i) => { const v = b.lo[i - q2i(b.from)]; return v === undefined ? null : v; }]);
          cols.push([`${b.label}, high: ${p.row ? name : p.title}`, (i) => { const v = b.hi[i - q2i(b.from)]; return v === undefined ? null : v; }]);
        }
      }
      rows.push(["Quarter", ...cols.map((c) => c[0])]);
      for (let i = q2i(chart.x[0]); i <= q2i(chart.x[1]); i++) {
        const v = cols.map((c) => c[1](i));
        if (v.some((x) => x !== null)) rows.push([i2q(i), ...v.map((x) => (x === null ? "" : minus(String(x))))]);
      }
    }
    rows[0].forEach((h) => { const th = el("th", null, h); th.scope = "col"; head.append(th); });
    for (const r of rows.slice(1)) {
      const tr = el("tr");
      r.forEach((c) => tr.append(el("td", null, c)));
      body.append(tr);
    }
    const th = el("thead");
    th.append(head);
    table.append(th, body);
    const csv = rows.map((r) => r.map((c) => (/[",]/.test(c) ? `"${c.replace(/"/g, '""')}"` : c)).join(",")).join("\r\n").replace(/\u2212/g, "-");
    return { table, csv };
  }

  // -------------------------------------------------------------------------------------------- one chart
  async function mount(node) {
    if (node.dataset.ready) return;
    node.dataset.ready = "1";
    const name = node.dataset.chart;
    let chart;
    try {
      chart = await load(name);
    } catch (err) {
      node.append(el("p", "hl-missing", "The chart could not be loaded."));
      return;
    }
    const want = (node.dataset.panels || "").split(/\s+/).filter(Boolean);
    const panels = chart.panels ? (want.length ? want.map((id) => chart.panels.find((p) => p.id === id)) : chart.panels) : null;
    const spec = node.dataset.columns ? { ...chart, columns: +node.dataset.columns } : chart;
    if (chart.legend) node.append(legend(chart.legend));
    const body = el("div", "hl-body");
    node.append(body);
    const draw = () => {
      if (!body.clientWidth) return;
      body.replaceChildren();
      if (panels) drawPanels(body, spec, panels); else drawItems(body, spec);
    };
    draw();
    let last = body.clientWidth;
    new ResizeObserver(() => {
      if (Math.abs(body.clientWidth - last) > 1) { last = body.clientWidth; draw(); }
    }).observe(body);
    if (document.fonts && document.fonts.ready) document.fonts.ready.then(draw);

    if (node.dataset.table === "no") return;
    const more = el("details", "hl-values"), sum = el("summary", null, "Values");
    more.append(sum);
    more.addEventListener("toggle", () => {
      if (!more.open || more.dataset.ready) return;
      more.dataset.ready = "1";
      const { table, csv } = valueTable(chart, panels);
      const box = el("div", "hl-values__box"), a = el("a", "hl-values__csv", "Download as CSV");
      a.href = URL.createObjectURL(new Blob([csv], { type: "text/csv" }));
      a.download = "hetlearn_" + name + ".csv";
      box.append(table);
      more.append(a, box);
    });
    node.append(more);
  }

  async function spark(node) {
    if (node.dataset.ready) return;
    node.dataset.ready = "1";
    let chart;
    try { chart = await load(node.dataset.chart); } catch (err) { return; }
    const W = 240, H = 84, s = svg("svg", { viewBox: `0 0 ${W} ${H}`, "aria-hidden": "true", preserveAspectRatio: "none" });
    if (chart.kind === "curves") {
      const p = chart.panels.find((d) => d.id === node.dataset.panel) || chart.panels[0];
      const c = p.lines.filter((d) => d.v), top = Math.max(...c.flatMap((d) => d.v));
      const X = (v) => 2 + ((v - p.x[0]) / (p.x[1] - p.x[0])) * (W - 4), Y = (v) => H - 4 - (v / top) * (H - 10);
      for (const d of c) {
        const path = d.v.map((v, k) => (k ? "L" : "M") + X(d.a + (k * (d.b - d.a)) / (d.v.length - 1)).toFixed(1) + " " + Y(v).toFixed(1)).join("");
        if (d.mark === "band") svg("path", { d: `${path}L${W - 2} ${H - 4}L2 ${H - 4}Z`, class: "hl-band " + keyClass(d) }, s);
        else svg("path", { d: path, class: "hl-line" }, svg("g", { class: keyClass(d) }, s));
      }
    } else if (chart.panels) {
      const p = chart.panels.find((d) => d.id === node.dataset.panel) || chart.panels[0];
      const v = [...p.lines.flatMap((d) => d.v), ...(p.bands || []).flatMap((b) => [...b.lo, ...b.hi])].filter((x) => x !== null);
      const lo = Math.min(...v), hi = Math.max(...v), [i0, i1] = chart.x.map(q2i);
      const X = (i) => 2 + ((i - i0) / (i1 - i0)) * (W - 4), Y = (x) => 5 + ((hi - x) / (hi - lo)) * (H - 10);
      for (const b of p.bands || []) svg("path", { d: bandPath(b, X, Y), class: "hl-band " + keyClass(b) }, s);
      for (const d of p.lines) svg("path", { d: linePath(d, X, Y), class: "hl-line" }, svg("g", { class: keyClass(d) }, s));
    }
    node.append(s);
  }

  const start = () => {
    document.querySelectorAll(".hl-chart").forEach(mount);
    document.querySelectorAll(".hl-spark").forEach(spark);
  };
  if (window.document$) window.document$.subscribe(start);
  else if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", start);
  else start();
})();
