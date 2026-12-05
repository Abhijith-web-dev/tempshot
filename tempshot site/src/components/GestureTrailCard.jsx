import { useState, useRef } from 'react';
import { NotchedSeam } from './NotchedBento';

/**
 * Interactive pointer/touch bead-trail canvas inspired by the BRIK® coordination card.
 */
export default function GestureTrailCard() {
  const [points, setPoints] = useState([]);
  const boxRef = useRef(null);

  const handleMove = (clientX, clientY) => {
    const rect = boxRef.current?.getBoundingClientRect();
    if (!rect) return;
    const x = Math.max(12, Math.min(rect.width - 12, clientX - rect.left));
    const y = Math.max(12, Math.min(rect.height - 12, clientY - rect.top));
    setPoints((prev) => [...prev.slice(-11), { x, y, id: Date.now() + Math.random() }]);
  };

  return (
    <div
      style={{ '--bg-frame': 'var(--bg-page)' }}
      className="w-full rounded-[32px] bg-[var(--bg-page)] p-2 shadow-xl transition-colors duration-300"
    >
      <div className="flex items-center justify-between rounded-[20px] bg-[#062124] px-4 py-3 text-[#F4F2EC]">
        <span className="font-display text-sm font-bold">Swipe Physics</span>
        <span className="font-mono-tech rounded-full bg-[#C7C3F4] px-2.5 py-0.5 text-[10px] font-bold text-[#062124]">
          120 FPS
        </span>
      </div>

      <NotchedSeam />

      <div
        ref={boxRef}
        onPointerMove={(e) => handleMove(e.clientX, e.clientY)}
        onPointerLeave={() => setPoints([])}
        className="relative h-48 cursor-crosshair overflow-hidden rounded-[22px] bg-[#062124] p-4 text-[#F4F2EC] touch-none select-none"
      >
        <div className="flex items-center justify-between text-[11px] text-[#93AEB2]">
          <span>Zero-lag gesture trail</span>
          <span className="font-mono-tech text-[#C7C3F4]">
            {points.length > 0 ? 'TRACKING' : 'HOVER / DRAG'}
          </span>
        </div>

        {/* SVG curve + lavender trail beads */}
        <svg className="pointer-events-none absolute inset-0 h-full w-full">
          {points.length > 1 && (
            <polyline
              fill="none"
              stroke="rgba(199,195,244,0.35)"
              strokeWidth="1.5"
              points={points.map((p) => `${p.x},${p.y}`).join(' ')}
            />
          )}
          {points.map((p, idx) => {
            const ratio = (idx + 1) / points.length;
            return (
              <circle
                key={p.id}
                cx={p.x}
                cy={p.y}
                r={4 + ratio * 7}
                fill="#C7C3F4"
                fillOpacity={0.18 + ratio * 0.72}
              />
            );
          })}
        </svg>

        {points.length === 0 && (
          <div className="pointer-events-none flex h-32 items-center justify-center">
            <p className="max-w-[180px] text-center text-xs leading-relaxed text-[#93AEB2]">
              Move cursor or finger here to preview the 120fps swipe response.
            </p>
          </div>
        )}
      </div>
    </div>
  );
}
