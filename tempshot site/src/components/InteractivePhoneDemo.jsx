import { useState, useRef } from 'react';
import gsap from 'gsap';
import { useGSAP } from '@gsap/react';
import {
  Trash2,
  Clock,
  ShieldCheck,
  Layers,
  RotateCcw,
  Check,
  Undo2,
  HardDrive,
} from 'lucide-react';
import { INITIAL_SWIPE_CARDS, DUPLICATE_PAIR } from '../data/tempshotData';
import { NotchedSeam, SegmentedBar } from './NotchedBento';

gsap.registerPlugin(useGSAP);

export default function InteractivePhoneDemo() {
  const [mode, setMode] = useState('swipe'); // 'swipe' | 'storage' | 'dupes'
  const [cards, setCards] = useState(INITIAL_SWIPE_CARDS);
  const [history, setHistory] = useState([]);
  const [activeStamp, setActiveStamp] = useState(null);
  const [freedMb, setFreedMb] = useState(28.6);
  const [keptMb, setKeptMb] = useState(14.2);
  const [dupesCleaned, setDupesCleaned] = useState(false);

  const phoneRef = useRef(null);
  const topCardRef = useRef(null);
  const animatingRef = useRef(false);

  const { contextSafe } = useGSAP({ scope: phoneRef });

  const handleSwipe = contextSafe((direction) => {
    if (!topCardRef.current || cards.length === 0 || animatingRef.current) return;
    animatingRef.current = true;
    const swiped = cards[0];
    const mb = parseFloat(swiped.sizeMb) || 1.5;

    setActiveStamp(
      direction === 'left' ? 'TRASH' : direction === 'right' ? 'STORE' : '+7D'
    );

    const xTarget = direction === 'left' ? -220 : direction === 'right' ? 220 : 0;
    const yTarget = direction === 'up' ? -170 : 12;
    const rot = direction === 'left' ? -13 : direction === 'right' ? 13 : 0;

    gsap.to(topCardRef.current, {
      x: xTarget,
      y: yTarget,
      rotation: rot,
      opacity: 0,
      duration: 0.26,
      ease: 'power2.in',
      onComplete: () => {
        setCards((prev) => prev.slice(1));
        setHistory((prev) => [{ card: swiped, direction, mb }, ...prev]);
        if (direction === 'left') setFreedMb((m) => +(m + mb).toFixed(1));
        if (direction === 'right') setKeptMb((m) => +(m + mb).toFixed(1));
        setActiveStamp(null);
        animatingRef.current = false;
        if (topCardRef.current) {
          gsap.set(topCardRef.current, { x: 0, y: 0, rotation: 0, opacity: 1 });
        }
      },
    });
  });

  const handleUndo = () => {
    if (history.length === 0 || animatingRef.current) return;
    const [last, ...rest] = history;
    setHistory(rest);
    setCards((prev) => [last.card, ...prev]);
    if (last.direction === 'left') {
      setFreedMb((m) => Math.max(0, +(m - last.mb).toFixed(1)));
    } else if (last.direction === 'right') {
      setKeptMb((m) => Math.max(0, +(m - last.mb).toFixed(1)));
    }
  };

  const resetDemo = () => {
    setCards(INITIAL_SWIPE_CARDS);
    setHistory([]);
    setActiveStamp(null);
    setFreedMb(28.6);
    setKeptMb(14.2);
    setDupesCleaned(false);
  };

  const freedPct = Math.min(
    100,
    Math.round((freedMb / Math.max(1, freedMb + keptMb)) * 100)
  );

  return (
    <div
      ref={phoneRef}
      style={{ '--bg-frame': '#F4F2EC' }}
      className="relative mx-auto w-full max-w-[366px] rounded-[42px] border-4 border-[#F4F2EC] bg-[#F4F2EC] p-2.5 text-[#F4F2EC] shadow-[0_28px_80px_rgba(0,0,0,0.35)]"
    >
      {/* Top BRIK® Header Block */}
      <div className="flex items-center justify-between rounded-[22px] bg-[#062124] px-4 py-3">
        <span className="font-display text-sm font-bold tracking-tight">
          tempshot®
        </span>
        <span className="font-mono-tech rounded-full bg-[#C7C3F4] px-2.5 py-0.5 text-[10px] font-bold text-[#062124]">
          39 BUCKETS
        </span>
      </div>

      <NotchedSeam />

      {/* Segmented Storage Progress Block */}
      <div className="rounded-[22px] bg-[#062124] px-4 py-3.5">
        <div className="flex items-center justify-between">
          <p className="text-[11px] font-medium text-[#93AEB2]">
            Storage reclaimed
          </p>
          <span className="font-mono-tech text-[11px] font-semibold text-[#C7C3F4]">
            {freedMb.toFixed(1)} MB freed
          </span>
        </div>
        <div className="mt-2 flex items-center justify-between gap-3">
          <span className="font-display text-3xl font-extrabold text-[#F4F2EC]">
            {freedPct}%
          </span>
          <SegmentedBar percent={freedPct} segments={15} />
        </div>
      </div>

      <NotchedSeam />

      {/* Main Interactive Viewport Block */}
      <div className="rounded-[26px] bg-[#062124] p-4">
        <div className="mb-3 flex items-center justify-between">
          <span className="font-mono-tech text-[10px] uppercase tracking-wider text-[#93AEB2]">
            {mode === 'swipe'
              ? `${cards.length} pending in digest`
              : mode === 'storage'
                ? 'ZLib + Watermark Stats'
                : '64-bit dHash Match'}
          </span>
          {mode === 'swipe' && history.length > 0 && (
            <button
              type="button"
              onClick={handleUndo}
              className="inline-flex items-center gap-1 rounded-full bg-[#0B2C30] px-2.5 py-1 text-[10px] font-semibold text-[#C7C3F4] transition hover:bg-[#173D42]"
            >
              <Undo2 className="h-3 w-3" />
              Undo
            </button>
          )}
        </div>

        {/* TAB 1: SWIPE DECK */}
        {mode === 'swipe' && (
          <div>
            <div className="relative h-[196px]">
              {cards.length === 0 ? (
                <div className="flex h-full flex-col items-center justify-center rounded-[20px] border border-dashed border-[#173D42] bg-[#031618] p-4 text-center">
                  <Check className="mb-1.5 h-7 w-7 text-[#C7C3F4]" />
                  <p className="font-display text-sm font-bold">Digest Clear</p>
                  <p className="mt-0.5 text-[11px] text-[#93AEB2]">
                    {freedMb.toFixed(1)} MB reclaimed
                  </p>
                  <button
                    type="button"
                    onClick={resetDemo}
                    className="mt-3 inline-flex items-center gap-1.5 rounded-full bg-[#C7C3F4] px-3.5 py-1.5 text-[11px] font-bold text-[#062124]"
                  >
                    <RotateCcw className="h-3 w-3" />
                    Replay
                  </button>
                </div>
              ) : (
                cards
                  .slice(0, 2)
                  .reverse()
                  .map((card, revIdx, arr) => {
                    const isTop = revIdx === arr.length - 1;
                    return (
                      <div
                        key={card.id}
                        ref={isTop ? topCardRef : null}
                        className={`absolute inset-0 flex flex-col justify-between rounded-[20px] bg-[#FAF8F3] p-3.5 text-[#062124] shadow-lg ${
                          isTop
                            ? 'z-20'
                            : 'z-10 translate-y-2 scale-[0.95] opacity-65'
                        }`}
                      >
                        {isTop && activeStamp && (
                          <span
                            className={`pointer-events-none absolute top-3 right-3 z-30 rounded-lg border-2 px-2.5 py-0.5 font-mono-tech text-[11px] font-extrabold ${
                              activeStamp === 'TRASH'
                                ? '-rotate-12 border-red-600 bg-red-600/15 text-red-700'
                                : activeStamp === 'STORE'
                                  ? 'rotate-12 border-emerald-700 bg-emerald-600/15 text-emerald-800'
                                  : 'border-amber-600 bg-amber-500/15 text-amber-800'
                            }`}
                          >
                            {activeStamp}
                          </span>
                        )}

                        <div className="flex items-center justify-between gap-2">
                          <span className="rounded-full bg-[#062124] px-2.5 py-0.5 text-[10px] font-bold text-[#C7C3F4]">
                            {card.category}
                          </span>
                          <span className="font-mono-tech text-[10px] font-semibold text-[#566B6E]">
                            {card.sizeMb}
                          </span>
                        </div>

                        <p className="rounded-xl bg-[#F4F2EC] p-2.5 text-xs font-medium leading-relaxed text-[#062124]">
                          {card.snippet}
                        </p>

                        <div className="flex items-center justify-between text-[10px] text-[#566B6E]">
                          <span>0 KB copy</span>
                          <span className="font-mono-tech font-semibold text-[#062124]">
                            {card.ttl}
                          </span>
                        </div>
                      </div>
                    );
                  })
              )}
            </div>

            <div className="mt-3 grid grid-cols-3 gap-2">
              <button
                type="button"
                disabled={cards.length === 0}
                onClick={() => handleSwipe('left')}
                className="flex min-h-[44px] items-center justify-center gap-1.5 rounded-2xl bg-[#0B2C30] text-xs font-semibold text-red-300 transition hover:bg-[#173D42] disabled:opacity-35"
              >
                <Trash2 className="h-3.5 w-3.5" />
                Trash
              </button>
              <button
                type="button"
                disabled={cards.length === 0}
                onClick={() => handleSwipe('up')}
                className="flex min-h-[44px] items-center justify-center gap-1.5 rounded-2xl bg-[#0B2C30] text-xs font-semibold text-amber-200 transition hover:bg-[#173D42] disabled:opacity-35"
              >
                <Clock className="h-3.5 w-3.5" />
                +7d
              </button>
              <button
                type="button"
                disabled={cards.length === 0}
                onClick={() => handleSwipe('right')}
                className="flex min-h-[44px] items-center justify-center gap-1.5 rounded-2xl bg-[#C7C3F4] text-xs font-bold text-[#062124] transition hover:brightness-105 disabled:opacity-35"
              >
                <ShieldCheck className="h-3.5 w-3.5" />
                Store
              </button>
            </div>
          </div>
        )}

        {/* TAB 2: STORAGE BREAKDOWN */}
        {mode === 'storage' && (
          <div className="space-y-2.5">
            <div className="grid grid-cols-2 gap-2">
              <div className="rounded-2xl bg-[#0B2C30] p-3">
                <p className="text-[10px] text-[#93AEB2]">Digest Active</p>
                <p className="font-display mt-1 text-xl font-bold">
                  {keptMb.toFixed(1)} MB
                </p>
              </div>
              <div className="rounded-2xl bg-[#0B2C30] p-3">
                <p className="text-[10px] text-[#93AEB2]">Scan Speed</p>
                <p className="font-display mt-1 text-xl font-bold text-[#C7C3F4]">
                  25+ /s
                </p>
              </div>
            </div>
            <div className="rounded-2xl bg-[#031618] p-3 text-xs leading-relaxed text-[#93AEB2]">
              <span className="font-semibold text-[#F4F2EC]">
                ZLib Level-9 OCR
              </span>{' '}
              shrinks stored text ~74%, while delta{' '}
              <span className="font-mono-tech text-[#C7C3F4]">DateTimeCond</span>{' '}
              skips previously scanned screenshots.
            </div>
          </div>
        )}

        {/* TAB 3: DHASH DUPLICATES */}
        {mode === 'dupes' && (
          <div className="space-y-2.5">
            {DUPLICATE_PAIR.map((item) => {
              const queued = dupesCleaned && !item.keep;
              return (
                <div
                  key={item.id}
                  className={`rounded-2xl p-3 transition ${
                    queued ? 'bg-[#031618] opacity-45' : 'bg-[#0B2C30]'
                  }`}
                >
                  <div className="flex items-center justify-between text-[10px]">
                    <span className="font-mono-tech font-bold text-[#C7C3F4]">
                      {queued ? 'QUEUED' : item.label}
                    </span>
                    <span className="font-mono-tech text-[#93AEB2]">
                      {item.sizeMb}
                    </span>
                  </div>
                  <p className="mt-1 truncate text-xs font-medium">{item.name}</p>
                </div>
              );
            })}
            <button
              type="button"
              onClick={() => {
                if (!dupesCleaned) {
                  setDupesCleaned(true);
                  setFreedMb((m) => +(m + 2.1).toFixed(1));
                } else {
                  setDupesCleaned(false);
                  setFreedMb((m) => Math.max(0, +(m - 2.1).toFixed(1)));
                }
              }}
              className="min-h-[44px] w-full rounded-2xl bg-[#C7C3F4] text-xs font-bold text-[#062124] transition hover:brightness-105"
            >
              {dupesCleaned ? 'Restore Duplicate' : 'Clean Duplicate • +2.1 MB'}
            </button>
          </div>
        )}

        {/* Bottom Floating Pill Navbar */}
        <div className="mt-3.5 flex items-center justify-around rounded-full bg-[#031618] p-1">
          {[
            { id: 'swipe', label: 'Swipe', icon: ShieldCheck },
            { id: 'storage', label: 'Storage', icon: HardDrive },
            { id: 'dupes', label: 'Dupes', icon: Layers },
          ].map((tab) => {
            const Icon = tab.icon;
            const active = mode === tab.id;
            return (
              <button
                key={tab.id}
                type="button"
                onClick={() => setMode(tab.id)}
                className={`flex min-h-[36px] items-center gap-1.5 rounded-full px-3.5 text-[11px] font-semibold transition ${
                  active
                    ? 'bg-[#C7C3F4] text-[#062124]'
                    : 'text-[#93AEB2] hover:text-[#F4F2EC]'
                }`}
              >
                <Icon className="h-3.5 w-3.5" />
                {tab.label}
              </button>
            );
          })}
        </div>
      </div>
    </div>
  );
}
