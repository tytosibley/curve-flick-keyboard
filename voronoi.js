/**
 * 加重ボロノイ分割（Power Diagram）計算＆角丸セル描画ユーティリティ
 * CurveFlick v0.1.0
 */
(function (global) {
  'use strict';

  /**
   * 凸多角形を半平面 (nx * x + ny * y <= c) でクリッピング（Sutherland-Hodgman）
   */
  function clipPolygonHalfPlane(poly, nx, ny, c) {
    if (!poly || poly.length === 0) return [];
    const out = [];
    const n = poly.length;
    for (let i = 0; i < n; i++) {
      const a = poly[i];
      const b = poly[(i + 1) % n];
      const da = nx * a.x + ny * a.y - c;
      const db = nx * b.x + ny * b.y - c;
      const aIn = da <= 1e-6;
      const bIn = db <= 1e-6;

      if (aIn && bIn) {
        out.push(b);
      } else if (aIn && !bIn) {
        const denom = da - db;
        if (Math.abs(denom) > 1e-9) {
          const t = da / denom;
          out.push({ x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t });
        }
      } else if (!aIn && bIn) {
        const denom = da - db;
        if (Math.abs(denom) > 1e-9) {
          const t = da / denom;
          out.push({ x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t });
        }
        out.push(b);
      }
    }
    return out;
  }

  /**
   * 重み付きボロノイ（Power Diagram）のセルポリゴン群を算出
   * @param {Array} keys - [{id, x, y, radius, ...}] (x,yは0..1正規化)
   * @param {number} width - キャンバス論理幅(px)
   * @param {number} height - キャンバス論理高さ(px)
   * @param {number} pad - 外周パディング(px)
   * @param {number} radiusScale - 重み係数(px基準)
   */
  function computeCells(keys, width, height, pad, radiusScale) {
    const minX = pad;
    const minY = pad;
    const maxX = width - pad;
    const maxY = height - pad;

    const baseRect = [
      { x: minX, y: minY },
      { x: maxX, y: minY },
      { x: maxX, y: maxY },
      { x: minX, y: maxY },
    ];

    const sites = keys.map((k) => {
      const px = minX + k.x * (maxX - minX);
      const py = minY + k.y * (maxY - minY);
      const r = (k.radius || 1.0) * radiusScale;
      const w = r * r;
      return { key: k, x: px, y: py, w };
    });

    const cells = [];
    for (let i = 0; i < sites.length; i++) {
      const si = sites[i];
      let poly = baseRect;
      for (let j = 0; j < sites.length; j++) {
        if (i === j) continue;
        const sj = sites[j];
        const dx = sj.x - si.x;
        const dy = sj.y - si.y;
        const distSq = dx * dx + dy * dy;
        if (distSq < 1e-6) continue;

        // 2 * (pj - pi) · x <= (|pj|^2 - wj) - (|pi|^2 - wi)
        const cRaw = (sj.x * sj.x + sj.y * sj.y - sj.w) - (si.x * si.x + si.y * si.y - si.w);
        const norm = 2 * Math.sqrt(distSq);
        const nx = (2 * dx) / norm;
        const ny = (2 * dy) / norm;
        const c = cRaw / norm;

        poly = clipPolygonHalfPlane(poly, nx, ny, c);
        if (poly.length === 0) break;
      }

      cells.push({
        key: si.key,
        siteX: si.x,
        siteY: si.y,
        poly,
        centroid: polygonCentroid(poly, si.x, si.y),
      });
    }
    return cells;
  }

  /**
   * ポリゴンの重心（面積加重）を計算
   */
  function polygonCentroid(poly, fallbackX, fallbackY) {
    if (!poly || poly.length < 3) return { x: fallbackX, y: fallbackY };
    let area = 0;
    let cx = 0;
    let cy = 0;
    for (let i = 0; i < poly.length; i++) {
      const a = poly[i];
      const b = poly[(i + 1) % poly.length];
      const cross = a.x * b.y - b.x * a.y;
      area += cross;
      cx += (a.x + b.x) * cross;
      cy += (a.y + b.y) * cross;
    }
    area *= 0.5;
    if (Math.abs(area) < 1e-3) {
      let sx = 0;
      let sy = 0;
      for (const p of poly) {
        sx += p.x;
        sy += p.y;
      }
      return { x: sx / poly.length, y: sy / poly.length };
    }
    return { x: cx / (6 * area), y: cy / (6 * area) };
  }

  /**
   * ポリゴンを各辺の法線方向へ内側インセット（隙間づくり用）
   * 凸多角形の各エッジを距離 inset 分だけ内側へオフセットして再クリップ
   */
  function insetPolygon(poly, inset) {
    if (!poly || poly.length < 3 || inset <= 0) return poly;
    let out = poly;
    // 時計回り / 反時計回りの向きを判定
    let signedArea = 0;
    for (let i = 0; i < poly.length; i++) {
      const a = poly[i];
      const b = poly[(i + 1) % poly.length];
      signedArea += a.x * b.y - b.x * a.y;
    }
    const sign = signedArea >= 0 ? 1 : -1;

    for (let i = 0; i < poly.length; i++) {
      const a = poly[i];
      const b = poly[(i + 1) % poly.length];
      const ex = b.x - a.x;
      const ey = b.y - a.y;
      const len = Math.hypot(ex, ey);
      if (len < 1e-4) continue;
      // 外向き単位法線
      const nx = (ey / len) * sign;
      const ny = (-ex / len) * sign;
      const c = nx * a.x + ny * a.y - inset;
      out = clipPolygonHalfPlane(out, nx, ny, c);
      if (out.length < 3) return [];
    }
    return out;
  }

  /**
   * 角丸凸ポリゴンのパスをCanvasコンテキストに構築
   */
  function traceRoundedPolygon(ctx, poly, cornerRadius) {
    const n = poly.length;
    if (n < 3) return;
    ctx.beginPath();
    for (let i = 0; i < n; i++) {
      const prev = poly[(i - 1 + n) % n];
      const curr = poly[i];
      const next = poly[(i + 1) % n];

      const v1x = prev.x - curr.x;
      const v1y = prev.y - curr.y;
      const v2x = next.x - curr.x;
      const v2y = next.y - curr.y;
      const l1 = Math.hypot(v1x, v1y);
      const l2 = Math.hypot(v2x, v2y);

      if (l1 < 1e-3 || l2 < 1e-3) {
        if (i === 0) ctx.moveTo(curr.x, curr.y);
        else ctx.lineTo(curr.x, curr.y);
        continue;
      }

      const r = Math.min(cornerRadius, l1 * 0.45, l2 * 0.45);
      const p1x = curr.x + (v1x / l1) * r;
      const p1y = curr.y + (v1y / l1) * r;
      const p2x = curr.x + (v2x / l2) * r;
      const p2y = curr.y + (v2y / l2) * r;

      if (i === 0) ctx.moveTo(p1x, p1y);
      else ctx.lineTo(p1x, p1y);
      ctx.quadraticCurveTo(curr.x, curr.y, p2x, p2y);
    }
    ctx.closePath();
  }

  /**
   * Power Distance で最も近いキーを検索（描画セルと完全に一致する判定）
   */
  function hitTest(keys, xPx, yPx, width, height, pad, radiusScale) {
    const minX = pad;
    const minY = pad;
    const maxX = width - pad;
    const maxY = height - pad;
    let best = null;
    let bestScore = Infinity;

    for (const k of keys) {
      const sx = minX + k.x * (maxX - minX);
      const sy = minY + k.y * (maxY - minY);
      const r = (k.radius || 1.0) * radiusScale;
      const dx = xPx - sx;
      const dy = yPx - sy;
      const score = dx * dx + dy * dy - r * r;
      if (score < bestScore) {
        bestScore = score;
        best = k;
      }
    }
    return best;
  }

  global.VoronoiEngine = {
    computeCells,
    insetPolygon,
    traceRoundedPolygon,
    hitTest,
  };
})(window);
