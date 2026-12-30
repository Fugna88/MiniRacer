const state = {
  layout: null,
  original: null,
  manifest: {},
  orientation: "landscape",
  screenKey: "",
  selectedId: "",
  history: [],
  shotUrl: "",
};

const els = {
  screenSelect: document.getElementById("screenSelect"),
  btnLandscape: document.getElementById("btnLandscape"),
  btnPortrait: document.getElementById("btnPortrait"),
  shotInput: document.getElementById("shotInput"),
  shotOpacity: document.getElementById("shotOpacity"),
  shotBg: document.getElementById("shotBg"),
  stage: document.getElementById("stage"),
  layer: document.getElementById("layer"),
  selectedTitle: document.getElementById("selectedTitle"),
  numX: document.getElementById("numX"),
  numY: document.getElementById("numY"),
  numW: document.getElementById("numW"),
  numH: document.getElementById("numH"),
  numZ: document.getElementById("numZ"),
  numFont: document.getElementById("numFont"),
  btnLayerUp: document.getElementById("btnLayerUp"),
  btnLayerDown: document.getElementById("btnLayerDown"),
  btnLayerFront: document.getElementById("btnLayerFront"),
  btnLayerBack: document.getElementById("btnLayerBack"),
  layersPanel: document.getElementById("layersPanel"),
  layerList: document.getElementById("layerList"),
  btnUndo: document.getElementById("btnUndo"),
  btnReset: document.getElementById("btnReset"),
  btnDownload: document.getElementById("btnDownload"),
  status: document.getElementById("status"),
};

function clone(value) {
  return JSON.parse(JSON.stringify(value));
}

function screenEntries() {
  return (state.layout && state.layout.screens) || [];
}

function currentScreen() {
  return screenEntries().find((entry) => entry.id + "|" + entry.orientation === state.screenKey) || null;
}

function currentElement() {
  const screen = currentScreen();
  if (!screen) return null;
  return (screen.elements || []).find((item) => item.id === state.selectedId) || null;
}

function assetUrl(key) {
  if (!key || !state.manifest[key]) return "";
  return "../" + String(state.manifest[key]).replace(/^res:\/\//, "");
}

function setStatus(text) {
  els.status.textContent = text;
}

function pushHistory() {
  state.history.push(clone(state.layout));
  if (state.history.length > 80) state.history.shift();
}

function fillScreenSelect() {
  const select = els.screenSelect;
  const previous = state.screenKey;
  select.innerHTML = "";
  const seen = new Set();
  for (const entry of screenEntries()) {
    if (entry.orientation !== state.orientation) continue;
    const key = entry.id + "|" + entry.orientation;
    if (seen.has(key)) continue;
    seen.add(key);
    const option = document.createElement("option");
    option.value = key;
    option.textContent = entry.name || entry.id;
    select.appendChild(option);
  }
  if ([...select.options].some((opt) => opt.value === previous)) {
    select.value = previous;
  } else if (select.options.length) {
    select.selectedIndex = 0;
  }
  state.screenKey = select.value;
}

function renderStage() {
  const screen = currentScreen();
  els.layer.innerHTML = "";
  els.stage.classList.toggle("landscape", state.orientation === "landscape");
  els.stage.classList.toggle("portrait", state.orientation === "portrait");
  if (!screen) {
    fillFields();
    renderLayers();
    return;
  }
  const items = [...(screen.elements || [])].sort((a, b) => elementZ(a) - elementZ(b));
  for (const item of items) {
    const node = document.createElement("div");
    node.className = "item" + (item.id === state.selectedId ? " selected" : "");
    node.dataset.id = item.id;
    node.style.left = item.x + "%";
    node.style.top = item.y + "%";
    node.style.width = item.w + "%";
    node.style.height = item.h + "%";
    node.style.zIndex = String(Number(item.z) || 0);
    const url = assetUrl(item.asset);
    if (url) {
      const img = document.createElement("img");
      img.src = url;
      img.alt = item.label || item.id;
      node.appendChild(img);
    }
    const caption = document.createElement("div");
    caption.className = "caption";
    caption.textContent = item.label || item.id;
    node.appendChild(caption);
    if (!url) {
      const sample = document.createElement("div");
      sample.className = "sample";
      sample.textContent = item.label || item.id;
      sample.style.fontSize = Math.max(10, Number(item.font_size) || 16) + "px";
      node.appendChild(sample);
    }
    if (item.id === state.selectedId) {
      const handle = document.createElement("div");
      handle.className = "handle";
      handle.dataset.handle = "resize";
      node.appendChild(handle);
    }
    els.layer.appendChild(node);
  }
  fillFields();
  renderLayers();
}

function elementZ(item) {
  const value = Number(item && item.z);
  return Number.isFinite(value) ? value : 0;
}

function stackingOrder(elements) {
  return (elements || [])
    .map((item, index) => ({ item, index }))
    .sort((a, b) => elementZ(a.item) - elementZ(b.item) || a.index - b.index)
    .map((entry) => entry.item);
}

function assignUniqueZ(orderedBottomToTop) {
  orderedBottomToTop.forEach((item, index) => {
    item.z = index;
  });
}

function currentStackIndex() {
  const screen = currentScreen();
  if (!screen || !state.selectedId) return -1;
  return stackingOrder(screen.elements).findIndex((item) => item.id === state.selectedId);
}

function renderLayers() {
  const screen = currentScreen();
  const list = els.layerList;
  list.innerHTML = "";
  const selectedIndex = currentStackIndex();
  const stack = screen ? stackingOrder(screen.elements) : [];
  const topIndex = stack.length - 1;
  const hasSelection = selectedIndex >= 0;
  els.btnLayerUp.disabled = !hasSelection || selectedIndex >= topIndex;
  els.btnLayerFront.disabled = !hasSelection || selectedIndex >= topIndex;
  els.btnLayerDown.disabled = !hasSelection || selectedIndex <= 0;
  els.btnLayerBack.disabled = !hasSelection || selectedIndex <= 0;
  if (!screen) return;
  for (let i = topIndex; i >= 0; i -= 1) {
    const item = stack[i];
    const row = document.createElement("li");
    const button = document.createElement("button");
    button.type = "button";
    button.dataset.id = item.id;
    if (item.id === state.selectedId) button.classList.add("selected");
    const label = document.createElement("span");
    label.textContent = item.label || item.id;
    const zLabel = document.createElement("span");
    zLabel.className = "layer-z";
    zLabel.textContent = "Z " + elementZ(item);
    button.appendChild(label);
    button.appendChild(zLabel);
    button.addEventListener("click", () => {
      state.selectedId = item.id;
      renderStage();
    });
    row.appendChild(button);
    list.appendChild(row);
  }
  const selectedRow = list.querySelector("button.selected");
  if (selectedRow) selectedRow.scrollIntoView({ block: "nearest", inline: "nearest" });
}

function reorderSelected(mode) {
  const screen = currentScreen();
  const item = currentElement();
  if (!screen || !item) return;
  const ordered = stackingOrder(screen.elements);
  const from = ordered.findIndex((entry) => entry.id === item.id);
  if (from < 0) return;
  let to = from;
  if (mode === "up") to = Math.min(ordered.length - 1, from + 1);
  else if (mode === "down") to = Math.max(0, from - 1);
  else if (mode === "front") to = ordered.length - 1;
  else if (mode === "back") to = 0;
  if (to === from) return;
  pushHistory();
  ordered.splice(from, 1);
  ordered.splice(to, 0, item);
  assignUniqueZ(ordered);
  renderStage();
}

function fillFields() {
  const item = currentElement();
  const enabled = Boolean(item);
  for (const input of [els.numX, els.numY, els.numW, els.numH, els.numZ, els.numFont]) {
    input.disabled = !enabled;
  }
  if (!item) {
    els.selectedTitle.textContent = "Nessun elemento";
    els.btnLayerUp.disabled = true;
    els.btnLayerDown.disabled = true;
    els.btnLayerFront.disabled = true;
    els.btnLayerBack.disabled = true;
    return;
  }
  els.selectedTitle.textContent = item.label || item.id;
  els.numX.value = item.x;
  els.numY.value = item.y;
  els.numW.value = item.w;
  els.numH.value = item.h;
  els.numZ.value = item.z;
  els.numFont.value = item.font_size || "";
}

function applyNumericFields() {
  const item = currentElement();
  if (!item) return;
  pushHistory();
  item.x = Number(els.numX.value);
  item.y = Number(els.numY.value);
  item.w = Number(els.numW.value);
  item.h = Number(els.numH.value);
  item.z = Number(els.numZ.value);
  if (els.numFont.value !== "") item.font_size = Number(els.numFont.value);
  renderStage();
}

function stagePoint(event) {
  const rect = els.stage.getBoundingClientRect();
  return {
    x: ((event.clientX - rect.left) / rect.width) * 100,
    y: ((event.clientY - rect.top) / rect.height) * 100,
  };
}

let drag = null;

function onPointerDown(event) {
  const itemNode = event.target.closest(".item");
  if (!itemNode) return;
  event.preventDefault();
  state.selectedId = itemNode.dataset.id;
  const item = currentElement();
  if (!item) return;
  const point = stagePoint(event);
  drag = {
    id: item.id,
    resize: event.target.dataset.handle === "resize",
    startX: point.x,
    startY: point.y,
    orig: { x: item.x, y: item.y, w: item.w, h: item.h },
    moved: false,
  };
  itemNode.setPointerCapture(event.pointerId);
  renderStage();
}

function onPointerMove(event) {
  if (!drag) return;
  const item = currentElement();
  if (!item) return;
  const point = stagePoint(event);
  const dx = point.x - drag.startX;
  const dy = point.y - drag.startY;
  if (!drag.moved && Math.hypot(dx, dy) < 0.15) return;
  if (!drag.moved) {
    pushHistory();
    drag.moved = true;
  }
  if (drag.resize) {
    item.w = Math.max(1, drag.orig.w + dx);
    item.h = Math.max(1, drag.orig.h + dy);
  } else {
    item.x = drag.orig.x + dx;
    item.y = drag.orig.y + dy;
  }
  renderStage();
}

function onPointerUp() {
  drag = null;
}

function downloadLayout() {
  const blob = new Blob([JSON.stringify(state.layout, null, 2) + "\n"], { type: "application/json" });
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = "ui_layout.json";
  link.click();
  URL.revokeObjectURL(url);
}

async function loadAll() {
  try {
    const [layoutRes, manifestRes] = await Promise.all([
      fetch("../data/ui_layout.json", { cache: "no-store" }),
      fetch("../data/assets_manifest.json", { cache: "no-store" }),
    ]);
    if (!layoutRes.ok || !manifestRes.ok) {
      throw new Error("File di layout o manifest non raggiungibili");
    }
    state.layout = await layoutRes.json();
    state.original = clone(state.layout);
    state.manifest = await manifestRes.json();
    fillScreenSelect();
    renderStage();
    setStatus("Layout caricato. Modifica, poi scarica ui_layout.json.");
  } catch (err) {
    setStatus("Errore di caricamento: " + err.message);
  }
}

els.screenSelect.addEventListener("change", () => {
  state.screenKey = els.screenSelect.value;
  state.selectedId = "";
  renderStage();
});

els.btnLandscape.addEventListener("click", () => {
  state.orientation = "landscape";
  els.btnLandscape.classList.add("active");
  els.btnPortrait.classList.remove("active");
  const current = currentScreen();
  fillScreenSelect();
  if (current) {
    const next = current.id + "|landscape";
    if ([...els.screenSelect.options].some((opt) => opt.value === next)) {
      els.screenSelect.value = next;
      state.screenKey = next;
    }
  }
  renderStage();
});

els.btnPortrait.addEventListener("click", () => {
  state.orientation = "portrait";
  els.btnPortrait.classList.add("active");
  els.btnLandscape.classList.remove("active");
  const current = currentScreen();
  fillScreenSelect();
  if (current) {
    const next = current.id + "|portrait";
    if ([...els.screenSelect.options].some((opt) => opt.value === next)) {
      els.screenSelect.value = next;
      state.screenKey = next;
    }
  }
  renderStage();
});

els.shotInput.addEventListener("change", () => {
  const file = els.shotInput.files && els.shotInput.files[0];
  if (!file) return;
  if (state.shotUrl) URL.revokeObjectURL(state.shotUrl);
  state.shotUrl = URL.createObjectURL(file);
  els.shotBg.src = state.shotUrl;
  els.shotBg.hidden = false;
  els.shotBg.style.opacity = String(Number(els.shotOpacity.value) / 100);
});

els.shotOpacity.addEventListener("input", () => {
  els.shotBg.style.opacity = String(Number(els.shotOpacity.value) / 100);
});

for (const input of [els.numX, els.numY, els.numW, els.numH, els.numZ, els.numFont]) {
  input.addEventListener("change", applyNumericFields);
}

els.btnUndo.addEventListener("click", () => {
  if (!state.history.length) return;
  state.layout = state.history.pop();
  fillScreenSelect();
  renderStage();
});

els.btnReset.addEventListener("click", () => {
  pushHistory();
  state.layout = clone(state.original);
  fillScreenSelect();
  renderStage();
});

els.btnLayerUp.addEventListener("click", () => reorderSelected("up"));
els.btnLayerDown.addEventListener("click", () => reorderSelected("down"));
els.btnLayerFront.addEventListener("click", () => reorderSelected("front"));
els.btnLayerBack.addEventListener("click", () => reorderSelected("back"));
els.btnDownload.addEventListener("click", downloadLayout);
els.layer.addEventListener("pointerdown", onPointerDown);
window.addEventListener("pointermove", onPointerMove);
window.addEventListener("pointerup", onPointerUp);
window.addEventListener("pointercancel", onPointerUp);

loadAll();
