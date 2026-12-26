/**
 * CurveFlick v0.4.1 メインロジック（シンプル・グリッド版）
 * 調整項目：キーの入れ替え／列の幅／行の幅／全体の高さ
 */
(function () {
  'use strict';

  const VERSION = '0.4.1';
  const STORAGE_KEY = 'curveflick_grid_v4';
  const FALLBACK_STORAGE_KEYS = ['curveflick_grid_v3', 'curveflick_grid_v2'];
  const FLICK_THRESHOLD = 26;

  const { KEY_DEFS, MODIFIER_CYCLE, PRESETS, clone } = window.CurveFlickPresets;

  // --- 状態 ---
  let appMode = 'test';           // 'test' | 'edit'
  let inputMode = 'kana';         // 'kana' | 'abc' | 'num'
  let typedText = '';
  let layout = loadInitialLayout();
  let selectedCell = null;        // { r, c } タップ入れ替え用
  let activeFlick = null;         // { pointerId, r, c, keyId, startX, startY }
  let activeDrag = null;          // { pointerId, r, c, hoverR, hoverC, moved }

  const el = {
    stage: document.getElementById('keyboardStage'),
    kbGrid: document.getElementById('kbGrid'),
    flickPopup: document.getElementById('flickPopup'),
    textDisplay: document.getElementById('textDisplay'),
    statusHint: document.getElementById('statusHint'),
    kbMeta: document.getElementById('kbMeta'),
    btnModeTest: document.getElementById('btnModeTest'),
    btnModeEdit: document.getElementById('btnModeEdit'),
    btnClearText: document.getElementById('btnClearText'),
    btnCopyText: document.getElementById('btnCopyText'),
    inspectorPanel: document.getElementById('inspectorPanel'),
    slHeight: document.getElementById('slHeight'),
    outHeight: document.getElementById('outHeight'),
    colSliders: document.getElementById('colSliders'),
    rowSliders: document.getElementById('rowSliders'),
    presetSelect: document.getElementById('presetSelect'),
    btnLoadPreset: document.getElementById('btnLoadPreset'),
    btnMirror: document.getElementById('btnMirror'),
    btnExportJson: document.getElementById('btnExportJson'),
    btnImportJson: document.getElementById('btnImportJson'),
    fileImport: document.getElementById('fileImport'),
    jsonModal: document.getElementById('jsonModal'),
    jsonOutput: document.getElementById('jsonOutput'),
    btnCloseJsonModal: document.getElementById('btnCloseJsonModal'),
    btnSelectJson: document.getElementById('btnSelectJson'),
    btnDownloadJson: document.getElementById('btnDownloadJson'),
    toast: document.getElementById('toast'),
  };

  let toastTimer = null;

  function showToast(msg) {
    el.toast.textContent = msg;
    el.toast.classList.remove('hidden');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.toast.classList.add('hidden'), 1700);
  }

  function isValidLayout(obj) {
    return (
      obj &&
      Array.isArray(obj.grid) &&
      Array.isArray(obj.colWidths) &&
      Array.isArray(obj.rowHeights) &&
      typeof obj.height === 'number'
    );
  }

  function loadInitialLayout() {
    const keysToTry = [STORAGE_KEY, ...FALLBACK_STORAGE_KEYS];
    for (const k of keysToTry) {
      try {
        const raw = localStorage.getItem(k);
        if (raw) {
          const parsed = JSON.parse(raw);
          if (isValidLayout(parsed)) {
            const migrated = {
              name: parsed.name || '保存済み配置',
              colWidths: parsed.colWidths,
              rowHeights: parsed.rowHeights,
              height: parsed.height,
              grid: parsed.grid,
            };
            if (k !== STORAGE_KEY) {
              localStorage.setItem(STORAGE_KEY, JSON.stringify(migrated));
            }
            return migrated;
          }
        }
      } catch (_) {}
    }
    return clone(PRESETS['left-basic']);
  }

  function saveState() {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(layout));
    } catch (_) {}
  }

  function getFlickChars(keyId) {
    const def = KEY_DEFS[keyId];
    if (!def) return null;
    if (inputMode === 'abc') return def.abc;
    if (inputMode === 'num') return def.num;
    return def.kana;
  }

  /**
   * 移動ベクトルからフリック方向を判定
   * 0: 中央, 1: 左, 2: 上, 3: 右, 4: 下
   */
  function resolveFlickDirection(dx, dy) {
    if (Math.hypot(dx, dy) < FLICK_THRESHOLD) return 0;
    if (Math.abs(dx) >= Math.abs(dy)) {
      return dx < 0 ? 1 : 3;
    }
    return dy < 0 ? 2 : 4;
  }

  function updateTextDisplay() {
    if (!typedText) {
      el.textDisplay.innerHTML = '<span class="placeholder">ここに入力結果が出ます</span>';
    } else {
      el.textDisplay.textContent = typedText;
      el.textDisplay.scrollTop = el.textDisplay.scrollHeight;
    }
  }

  function updateStatus() {
    const modeLabel = inputMode === 'kana' ? 'かな' : inputMode === 'abc' ? 'ABC' : '数字';
    if (appMode === 'edit') {
      el.statusHint.textContent = '調整モード';
      el.kbMeta.textContent = selectedCell
        ? '入れ替え先のマスをタップしてね'
        : 'ドラッグかタップ→タップでキー入替';
    } else {
      el.statusHint.textContent = `${modeLabel}入力中`;
      el.kbMeta.textContent = 'タップ・フリックで入力';
    }
  }

  function showFlickPopup(clientX, clientY, text) {
    if (!text) {
      hideFlickPopup();
      return;
    }
    const rect = el.stage.getBoundingClientRect();
    const x = Math.max(26, Math.min(rect.width - 26, clientX - rect.left));
    const y = Math.max(44, Math.min(rect.height - 10, clientY - rect.top - 22));
    el.flickPopup.textContent = text;
    el.flickPopup.style.left = `${x}px`;
    el.flickPopup.style.top = `${y}px`;
    el.flickPopup.classList.remove('hidden');
  }

  function hideFlickPopup() {
    el.flickPopup.classList.add('hidden');
  }

  function swapCells(r1, c1, r2, c2) {
    if (r1 === r2 && c1 === c2) return;
    const tmp = layout.grid[r1][c1];
    layout.grid[r1][c1] = layout.grid[r2][c2];
    layout.grid[r2][c2] = tmp;
    saveState();
    renderKeyboard();
  }

  function swapCol1And5() {
    for (let r = 0; r < layout.grid.length; r++) {
      if (layout.grid[r].length < 5) continue;
      const tmp = layout.grid[r][0];
      layout.grid[r][0] = layout.grid[r][4];
      layout.grid[r][4] = tmp;
    }
    if (layout.colWidths.length >= 5) {
      const tmpW = layout.colWidths[0];
      layout.colWidths[0] = layout.colWidths[4];
      layout.colWidths[4] = tmpW;
    }
    selectedCell = null;
    saveState();
    buildSliders();
    renderKeyboard();
  }

  function mirrorLayout() {
    layout.grid = layout.grid.map((row) => [...row].reverse());
    layout.colWidths = [...layout.colWidths].reverse();
    selectedCell = null;
    saveState();
    buildSliders();
    renderKeyboard();
  }

  function handleKeyAction(keyId, dx, dy) {
    const def = KEY_DEFS[keyId];
    if (!def) return;

    switch (def.role) {
      case 'char': {
        const chars = getFlickChars(keyId);
        if (!chars) return;
        const dir = resolveFlickDirection(dx, dy);
        const ch = chars[dir] || chars[0];
        if (ch) typedText += ch;
        break;
      }
      case 'backspace':
        if (typedText.length > 0) {
          typedText = Array.from(typedText).slice(0, -1).join('');
        }
        break;
      case 'space':
        typedText += inputMode === 'kana' ? '　' : ' ';
        break;
      case 'enter':
        typedText += '\n';
        break;
      case 'modifier': {
        const arr = Array.from(typedText);
        if (arr.length > 0) {
          const last = arr[arr.length - 1];
          if (MODIFIER_CYCLE[last]) {
            arr[arr.length - 1] = MODIFIER_CYCLE[last];
            typedText = arr.join('');
          }
        }
        break;
      }
      case 'mode-kana':
        inputMode = 'kana';
        renderKeyboard();
        break;
      case 'mode-abc':
        inputMode = 'abc';
        renderKeyboard();
        break;
      case 'mode-num':
        inputMode = 'num';
        renderKeyboard();
        break;
      case 'hand':
        swapCol1And5();
        showToast('列1と列5を入れ替えました');
        break;
    }
    updateTextDisplay();
    updateStatus();
  }

  function applyGridStyles() {
    el.stage.style.height = `${Math.round(layout.height)}px`;
    el.kbGrid.style.gridTemplateColumns = layout.colWidths.map((w) => `${w}fr`).join(' ');
    el.kbGrid.style.gridTemplateRows = layout.rowHeights.map((h) => `${h}fr`).join(' ');
  }

  function renderKeyboard() {
    applyGridStyles();
    el.kbGrid.innerHTML = '';

    const rows = layout.grid.length;
    const cols = rows > 0 ? layout.grid[0].length : 0;
    const skip = Array.from({ length: rows }, () => Array(cols).fill(false));

    for (let r = 0; r < rows; r++) {
      for (let c = 0; c < cols; c++) {
        if (skip[r][c]) continue;

        const keyId = layout.grid[r][c];
        const cell = document.createElement('div');
        cell.className = 'kb-cell';
        cell.dataset.r = String(r);
        cell.dataset.c = String(c);
        cell.style.gridRow = `${r + 1} / span 1`;
        cell.style.gridColumn = `${c + 1} / span 1`;

        // 入力モード時は縦に連続する enter を1つの大きなキーに結合描画
        if (appMode === 'test' && keyId === 'enter') {
          let span = 1;
          while (r + span < rows && layout.grid[r + span][c] === 'enter') {
            skip[r + span][c] = true;
            span++;
          }
          if (span > 1) {
            cell.style.gridRow = `${r + 1} / span ${span}`;
          }
        }

        if (appMode === 'edit') cell.classList.add('edit-mode');
        if (selectedCell && selectedCell.r === r && selectedCell.c === c) {
          cell.classList.add('selected');
        }
        if (activeDrag && activeDrag.hoverR === r && activeDrag.hoverC === c && (activeDrag.r !== r || activeDrag.c !== c)) {
          cell.classList.add('drop-target');
        }

        if (!keyId || !KEY_DEFS[keyId]) {
          cell.classList.add('empty');
          cell.textContent = '';
        } else {
          const def = KEY_DEFS[keyId];
          let label = def.label;
          if (def.role === 'char') {
            cell.classList.add('char');
            const chars = getFlickChars(keyId);
            if (chars && chars[0]) {
              label = inputMode === 'abc' && keyId !== 'a' && keyId !== 'wa' && keyId !== 'punc'
                ? chars[0].toUpperCase()
                : chars[0];
            }
          } else if (def.role === 'backspace' || def.role === 'enter' || def.role === 'hand') {
            cell.classList.add('icon');
          }

          if (
            (def.role === 'mode-kana' && inputMode === 'kana') ||
            (def.role === 'mode-abc' && inputMode === 'abc') ||
            (def.role === 'mode-num' && inputMode === 'num')
          ) {
            cell.classList.add('mode-active');
          }

          cell.textContent = label;
        }

        el.kbGrid.appendChild(cell);
      }
    }
  }

  function findCellFromPoint(clientX, clientY) {
    const node = document.elementFromPoint(clientX, clientY);
    if (!node) return null;
    const cell = node.closest ? node.closest('.kb-cell') : null;
    if (!cell || !el.kbGrid.contains(cell)) return null;
    return {
      el: cell,
      r: Number(cell.dataset.r),
      c: Number(cell.dataset.c),
    };
  }

  // --- ポインター操作（入力フリック／ドラッグ入れ替え／タップ入れ替え） ---
  el.kbGrid.addEventListener('pointerdown', (ev) => {
    const target = ev.target.closest ? ev.target.closest('.kb-cell') : null;
    if (!target) return;
    ev.preventDefault();
    el.kbGrid.setPointerCapture(ev.pointerId);

    const r = Number(target.dataset.r);
    const c = Number(target.dataset.c);

    if (appMode === 'edit') {
      activeDrag = {
        pointerId: ev.pointerId,
        r,
        c,
        startX: ev.clientX,
        startY: ev.clientY,
        hoverR: r,
        hoverC: c,
        moved: false,
      };
      return;
    }

    const keyId = layout.grid[r][c];
    if (!keyId) return;
    target.classList.add('pressed');
    activeFlick = {
      pointerId: ev.pointerId,
      r,
      c,
      keyId,
      cellEl: target,
      startX: ev.clientX,
      startY: ev.clientY,
    };

    const def = KEY_DEFS[keyId];
    if (def && def.role === 'char') {
      const chars = getFlickChars(keyId);
      if (chars && chars[0]) {
        showFlickPopup(ev.clientX, ev.clientY, chars[0]);
      }
    }
  });

  el.kbGrid.addEventListener('pointermove', (ev) => {
    if (appMode === 'edit' && activeDrag && ev.pointerId === activeDrag.pointerId) {
      ev.preventDefault();
      if (Math.hypot(ev.clientX - activeDrag.startX, ev.clientY - activeDrag.startY) > 10) {
        activeDrag.moved = true;
      }
      const hit = findCellFromPoint(ev.clientX, ev.clientY);
      const nextR = hit ? hit.r : -1;
      const nextC = hit ? hit.c : -1;
      if (nextR !== activeDrag.hoverR || nextC !== activeDrag.hoverC) {
        activeDrag.hoverR = nextR;
        activeDrag.hoverC = nextC;
        el.kbGrid.querySelectorAll('.drop-target').forEach((n) => n.classList.remove('drop-target'));
        if (hit && (hit.r !== activeDrag.r || hit.c !== activeDrag.c)) {
          hit.el.classList.add('drop-target');
        }
      }
      return;
    }

    if (activeFlick && ev.pointerId === activeFlick.pointerId) {
      ev.preventDefault();
      const def = KEY_DEFS[activeFlick.keyId];
      if (def && def.role === 'char') {
        const dx = ev.clientX - activeFlick.startX;
        const dy = ev.clientY - activeFlick.startY;
        const dir = resolveFlickDirection(dx, dy);
        const chars = getFlickChars(activeFlick.keyId);
        const ch = (chars && chars[dir]) || (chars && chars[0]) || '';
        showFlickPopup(activeFlick.startX, activeFlick.startY, ch);
      }
    }
  });

  function finishPointer(ev) {
    if (activeDrag && ev.pointerId === activeDrag.pointerId) {
      const d = activeDrag;
      activeDrag = null;
      if (d.moved && d.hoverR >= 0 && d.hoverC >= 0 && (d.hoverR !== d.r || d.hoverC !== d.c)) {
        selectedCell = null;
        swapCells(d.r, d.c, d.hoverR, d.hoverC);
        showToast('キーを入れ替えました');
      } else {
        // タップ→タップ入れ替え
        if (!selectedCell) {
          selectedCell = { r: d.r, c: d.c };
        } else if (selectedCell.r === d.r && selectedCell.c === d.c) {
          selectedCell = null;
        } else {
          swapCells(selectedCell.r, selectedCell.c, d.r, d.c);
          selectedCell = null;
          showToast('キーを入れ替えました');
        }
        renderKeyboard();
      }
      updateStatus();
      return;
    }

    if (activeFlick && ev.pointerId === activeFlick.pointerId) {
      const f = activeFlick;
      activeFlick = null;
      if (f.cellEl) f.cellEl.classList.remove('pressed');
      hideFlickPopup();
      const dx = ev.clientX - f.startX;
      const dy = ev.clientY - f.startY;
      handleKeyAction(f.keyId, dx, dy);
    }
  }

  el.kbGrid.addEventListener('pointerup', finishPointer);
  el.kbGrid.addEventListener('pointercancel', finishPointer);

  // --- スライダー生成 ---
  function buildSliders() {
    el.slHeight.value = String(layout.height);
    el.outHeight.textContent = `${Math.round(layout.height)}px`;

    el.colSliders.innerHTML = '';
    layout.colWidths.forEach((val, idx) => {
      const label = document.createElement('label');
      label.className = 'slider-item';
      const title = document.createElement('span');
      title.textContent = `列${idx + 1}`;
      const input = document.createElement('input');
      input.type = 'range';
      input.min = '0.4';
      input.max = '2.0';
      input.step = '0.05';
      input.value = String(val);
      const out = document.createElement('output');
      out.textContent = Number(val).toFixed(2);
      input.addEventListener('input', () => {
        layout.colWidths[idx] = Number(input.value);
        out.textContent = Number(input.value).toFixed(2);
        saveState();
        applyGridStyles();
      });
      label.append(title, input, out);
      el.colSliders.appendChild(label);
    });

    el.rowSliders.innerHTML = '';
    layout.rowHeights.forEach((val, idx) => {
      const label = document.createElement('label');
      label.className = 'slider-item';
      const title = document.createElement('span');
      title.textContent = `行${idx + 1}`;
      const input = document.createElement('input');
      input.type = 'range';
      input.min = '0.5';
      input.max = '2.0';
      input.step = '0.05';
      input.value = String(val);
      const out = document.createElement('output');
      out.textContent = Number(val).toFixed(2);
      input.addEventListener('input', () => {
        layout.rowHeights[idx] = Number(input.value);
        out.textContent = Number(input.value).toFixed(2);
        saveState();
        applyGridStyles();
      });
      label.append(title, input, out);
      el.rowSliders.appendChild(label);
    });
  }

  el.slHeight.addEventListener('input', () => {
    layout.height = Number(el.slHeight.value);
    el.outHeight.textContent = `${Math.round(layout.height)}px`;
    saveState();
    applyGridStyles();
  });

  // --- モード・ボタン ---
  function setAppMode(mode) {
    appMode = mode;
    const isEdit = mode === 'edit';
    selectedCell = null;
    hideFlickPopup();
    el.btnModeTest.classList.toggle('active', !isEdit);
    el.btnModeTest.setAttribute('aria-selected', String(!isEdit));
    el.btnModeEdit.classList.toggle('active', isEdit);
    el.btnModeEdit.setAttribute('aria-selected', String(isEdit));
    el.inspectorPanel.classList.toggle('hidden', !isEdit);
    updateStatus();
    renderKeyboard();
  }

  el.btnModeTest.addEventListener('click', () => setAppMode('test'));
  el.btnModeEdit.addEventListener('click', () => setAppMode('edit'));

  el.btnClearText.addEventListener('click', () => {
    typedText = '';
    updateTextDisplay();
  });

  async function copyTextWithFallback(text) {
    if (navigator.clipboard && window.isSecureContext) {
      try {
        await navigator.clipboard.writeText(text);
        return true;
      } catch (_) {}
    }
    try {
      const ta = document.createElement('textarea');
      ta.value = text;
      ta.setAttribute('readonly', '');
      ta.style.position = 'fixed';
      ta.style.top = '0';
      ta.style.left = '0';
      ta.style.opacity = '0';
      document.body.appendChild(ta);
      ta.focus();
      ta.select();
      ta.setSelectionRange(0, text.length);
      const ok = document.execCommand('copy');
      document.body.removeChild(ta);
      return ok;
    } catch (_) {
      return false;
    }
  }

  el.btnCopyText.addEventListener('click', async () => {
    if (!typedText) return;
    const ok = await copyTextWithFallback(typedText);
    showToast(ok ? 'コピーしました' : 'コピーに失敗しました');
  });

  el.btnLoadPreset.addEventListener('click', () => {
    const key = el.presetSelect.value;
    if (!PRESETS[key]) return;
    layout = clone(PRESETS[key]);
    selectedCell = null;
    saveState();
    buildSliders();
    renderKeyboard();
    showToast(`${PRESETS[key].name}を読み込みました`);
  });

  el.btnMirror.addEventListener('click', () => {
    mirrorLayout();
    showToast('左右反転しました');
  });

  el.btnExportJson.addEventListener('click', async () => {
    const json = JSON.stringify({ version: VERSION, ...layout }, null, 2);
    const ok = await copyTextWithFallback(json);
    el.jsonOutput.value = json;
    el.jsonModal.classList.remove('hidden');
    if (ok) {
      showToast('JSONをコピーしました（下にも表示中）');
    } else {
      showToast('下の枠から全選択→コピーしてね');
    }
  });

  el.btnCloseJsonModal.addEventListener('click', () => {
    el.jsonModal.classList.add('hidden');
  });

  el.btnSelectJson.addEventListener('click', () => {
    el.jsonOutput.focus();
    el.jsonOutput.select();
    el.jsonOutput.setSelectionRange(0, el.jsonOutput.value.length);
    try {
      document.execCommand('copy');
      showToast('全選択＆コピーを試しました');
    } catch (_) {
      showToast('全選択しました');
    }
  });

  el.btnDownloadJson.addEventListener('click', () => {
    const json = el.jsonOutput.value || JSON.stringify({ version: VERSION, ...layout }, null, 2);
    const blob = new Blob([json], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `curveflick-layout-v${VERSION}.json`;
    a.click();
    URL.revokeObjectURL(url);
    showToast('JSONファイルを保存しました');
  });

  el.btnImportJson.addEventListener('click', () => el.fileImport.click());
  el.fileImport.addEventListener('change', (ev) => {
    const file = ev.target.files && ev.target.files[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      try {
        const parsed = JSON.parse(String(reader.result));
        if (!isValidLayout(parsed)) throw new Error('invalid');
        layout = {
          name: parsed.name || file.name,
          colWidths: parsed.colWidths,
          rowHeights: parsed.rowHeights,
          height: parsed.height,
          grid: parsed.grid,
        };
        selectedCell = null;
        saveState();
        buildSliders();
        renderKeyboard();
        showToast('JSONを読み込みました');
      } catch (_) {
        showToast('JSON形式が正しくありません');
      }
    };
    reader.readAsText(file);
    ev.target.value = '';
  });

  // 初期化
  updateTextDisplay();
  updateStatus();
  buildSliders();
  renderKeyboard();
})();
