// Hex Grid Math for 11x9 odd-r (pointy-top) offset grid
// Portable 1:1 to C# (Unity) — pure functions, no DOM dependencies.

window.HexEngine = (function () {
  const COLS = 11;
  const ROWS = 9;

  // Pointy-top odd-r neighbor offsets: [dc, dr]
  const EVEN_ROW_DIRS = [
    [1, 0], [0, -1], [-1, -1],
    [-1, 0], [-1, 1], [0, 1]
  ];
  const ODD_ROW_DIRS = [
    [1, 0], [1, -1], [0, -1],
    [-1, 0], [0, 1], [1, 1]
  ];

  function inBounds(col, row) {
    return col >= 0 && col < COLS && row >= 0 && row < ROWS;
  }

  function key(col, row) {
    return col + ',' + row;
  }

  function offsetToCube(col, row) {
    const x = col - ((row - (row & 1)) >> 1);
    const z = row;
    const y = -x - z;
    return { x, y, z };
  }

  function distance(c1, r1, c2, r2) {
    const a = offsetToCube(c1, r1);
    const b = offsetToCube(c2, r2);
    return Math.max(Math.abs(a.x - b.x), Math.abs(a.y - b.y), Math.abs(a.z - b.z));
  }

  function getNeighbors(col, row) {
    const dirs = (row & 1) === 1 ? ODD_ROW_DIRS : EVEN_ROW_DIRS;
    const result = [];
    for (let i = 0; i < dirs.length; i++) {
      const nc = col + dirs[i][0];
      const nr = row + dirs[i][1];
      if (inBounds(nc, nr)) {
        result.push({ col: nc, row: nr });
      }
    }
    return result;
  }

  function getHexesInRadius(col, row, radius) {
    const result = [];
    for (let r = 0; r < ROWS; r++) {
      for (let c = 0; c < COLS; c++) {
        if (distance(col, row, c, r) <= radius) {
          result.push({ col: c, row: r });
        }
      }
    }
    return result;
  }

  // BFS reachable hexes for a unit given speed, flying, and occupied/obstacle set
  function getReachableHexes(startCol, startRow, speed, isFlying, blockedSet) {
    const reachable = new Map(); // key -> { col, row, dist, parent }
    const startKey = key(startCol, startRow);

    if (isFlying) {
      for (let r = 0; r < ROWS; r++) {
        for (let c = 0; c < COLS; c++) {
          const d = distance(startCol, startRow, c, r);
          const k = key(c, r);
          if (d > 0 && d <= speed && !blockedSet.has(k)) {
            reachable.set(k, { col: c, row: r, dist: d, parent: startKey });
          }
        }
      }
      return reachable;
    }

    const queue = [{ col: startCol, row: startRow, dist: 0 }];
    const visited = new Set([startKey]);

    while (queue.length > 0) {
      const curr = queue.shift();
      if (curr.dist >= speed) continue;

      const neighbors = getNeighbors(curr.col, curr.row);
      for (let i = 0; i < neighbors.length; i++) {
        const n = neighbors[i];
        const nk = key(n.col, n.row);
        if (visited.has(nk) || blockedSet.has(nk)) continue;
        visited.add(nk);
        const nd = curr.dist + 1;
        reachable.set(nk, { col: n.col, row: n.row, dist: nd, parent: key(curr.col, curr.row) });
        queue.push({ col: n.col, row: n.row, dist: nd });
      }
    }

    return reachable;
  }

  // Convert hex (col, row) to pixel center for pointy-top hexes
  function hexToPixel(col, row, size, originX, originY) {
    const w = Math.sqrt(3) * size;
    const h = 1.5 * size;
    const x = originX + col * w + ((row & 1) === 1 ? w / 2 : 0);
    const y = originY + row * h;
    return { x, y };
  }

  // Find closest hex to pixel (px, py)
  function pixelToHex(px, py, size, originX, originY) {
    let best = null;
    let bestDist = Infinity;
    for (let r = 0; r < ROWS; r++) {
      for (let c = 0; c < COLS; c++) {
        const center = hexToPixel(c, r, size, originX, originY);
        const dx = px - center.x;
        const dy = py - center.y;
        const d = Math.hypot(dx, dy);
        if (d < size * 0.96 && d < bestDist) {
          bestDist = d;
          best = { col: c, row: r };
        }
      }
    }
    return best;
  }

  return {
    COLS,
    ROWS,
    inBounds,
    key,
    distance,
    getNeighbors,
    getHexesInRadius,
    getReachableHexes,
    hexToPixel,
    pixelToHex
  };
})();
