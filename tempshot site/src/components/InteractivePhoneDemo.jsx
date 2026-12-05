import { useState, useRef } from 'react';
import gsap from 'gsap';
import { useGSAP } from '@gsap/react';
import { Trash2, Clock, ShieldCheck, Layers, RotateCcw, Check } from 'lucide-react';
import { INITIAL_SWIPE_CARDS, DUPLICATE_PAIR } from '../data/tempshotData';

gsap.registerPlugin(useGSAP);

export default function InteractivePhoneDemo() {
  const [mode, setMode] = useState('swipe'); // 'swipe' | 'dupes'
  const [cards, setCards] = useState(INITIAL_SWIPE_CARDS);
  const [queuedCount, setQueuedCount] = useState(0);
  const [keptCount, setKeptCount] = useState(0);
  const [dupesCleaned, setDupesCleaned] = useState(false);

  const phoneRef = useRef(null);
  const topCardRef = useRef(null);

  const { contextSafe } = useGSAP({ scope: phoneRef });

  const handleSwipe = contextSafe((direction) => {
    if (!topCardRef.current || cards.length === 0) return;
    const xTarget = direction === 'left' ? -220 : direction === 'right' ? 220 : 0;
    const yTarget = direction === 'up' ? -180 : 12;
    const rot = direction === 'left' ? -14 : direction === 'right' ? 14 : 0;

    gsap.to(topCardRef.current, {
      x: xTarget,
      y: yTarget,
      rotation: rot,
      opacity: 0,
      duration: 0.28,
      ease: 'power2.in',
      onComplete: () => {
        setCards((prev) => prev.slice(1));
        if (direction === 'left') setQueuedCount((c) => c + 1);
        if (direction === 'right') setKeptCount((c) => c + 1);
        if (topCardRef.current) {
          gsap.set(topCardRef.current, { x: 0, y: 0, rotation: 0, opacity: 1 });
        }
      },
    });
  });

  const resetDemo = () => {
    setCards(INITIAL_SWIPE_CARDS);
    setQueuedCount(0);
    setKeptCount(0);
    setDupesCleaned(false);
  };

  return (
    <div
      ref={phoneRef}
      className="relative mx-auto w-full max-w-[360px] rounded-[42px] border border-white/15 bg-[#121519] p-3.5 shadow-[0_30px_90px_rgba(0,0,0,0.65)]"
    >
      {/* Hardware pill speaker */}
      <div className="mx-auto mb-3 h-1.5 w-16 rounded-full bg-white/15" />

      <div className="rounded-[32px] border border-white/10 bg-[#0B0D0F] p-4">
        {/* Top Mode Toggle */}
        <div className="mb-4 flex items-center justify-between gap-2">
          <div className="flex rounded-full border border-white/10 bg-[#15191E] p-1">
            <button
              type="button"
              onClick={() => setMode('swipe')}
              className={`rounded-full px-3 py-1 text-xs font-semibold transition-colors ${
                mode === 'swipe'
                  ? 'bg-[#F5F6F8] text-[#0B0D0F]'
                  : 'text-[#939AA3] hover:text-white'
              }`}
            >
              Swipe Deck
            </button>
            <button
              type="button"
              onClick={() => setMode('dupes')}
              className={`rounded-full px-3 py-1 text-xs font-semibold transition-colors ${
                mode === 'dupes'
                  ? 'bg-[#0AD680] text-[#0B0D0F]'
                  : 'text-[#939AA3] hover:text-white'
              }`}
            >
              dHash Dupes
            </button>
          </div>
          <span className="font-mono-tech rounded-full border border-red-400/25 bg-red-500/10 px-2.5 py-1 text-[11px] font-medium text-red-300">
            Queue ({queuedCount})
          </span>
        </div>

        {mode === 'swipe' ? (
          <div>
            <div className="mb-2 flex items-center justify-between text-[11px] text-[#939AA3]">
              <span>{cards.length} pending</span>
              <span>Stored: {keptCount}</span>
            </div>

            {/* Interactive Card Stack */}
            <div className="relative h-[240px]">
              {cards.length === 0 ? (
                <div className="flex h-full flex-col items-center justify-center rounded-2xl border border-dashed border-white/15 bg-[#13171C] p-5 text-center">
                  <Check className="mb-2 h-8 w-8 text-[#0AD680]" />
                  <p className="font-display text-base font-bold text-white">
                    Vault Sorted
                  </p>
                  <p className="mt-1 text-xs text-[#939AA3]">
                    {queuedCount} queued for review • {keptCount} stored by path
                  </p>
                  <button
                    type="button"
                    onClick={resetDemo}
                    className="mt-4 inline-flex items-center gap-1.5 rounded-full border border-white/15 bg-white/5 px-3.5 py-1.5 text-xs font-semibold text-white hover:bg-white/10"
                  >
                    <RotateCcw className="h-3.5 w-3.5" />
                    Replay Deck
                  </button>
                </div>
              ) : (
                cards.slice(0, 2).reverse().map((card, revIdx, arr) => {
                  const isTop = revIdx === arr.length - 1;
                  return (
                    <div
                      key={card.id}
                      ref={isTop ? topCardRef : null}
                      className={`absolute inset-0 flex flex-col justify-between rounded-2xl border border-white/12 bg-[#161A20] p-4 shadow-xl ${
                        isTop ? 'z-20' : 'z-10 translate-y-2 scale-[0.96] opacity-65'
                      }`}
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span
                          className="rounded-full px-2.5 py-1 text-[11px] font-semibold"
                          style={{
                            backgroundColor: `${card.color}24`,
                            color: card.color,
                          }}
                        >
                          {card.category}
                        </span>
                        <span className="font-mono-tech text-[11px] text-[#939AA3]">
                          {card.sizeMb}
                        </span>
                      </div>

                      <div className="my-3 rounded-xl border border-white/8 bg-[#0E1115] p-3">
                        <p className="font-mono-tech text-[11px] uppercase tracking-wider text-[#0AD680]">
                          OCR Extract
                        </p>
                        <p className="mt-1.5 text-xs leading-relaxed text-[#E4E7EB]">
                          {card.snippet}
                        </p>
                      </div>

                      <div className="flex items-center justify-between text-[11px] text-[#939AA3]">
                        <span>Reference only • 0 KB copy</span>
                        <span className="rounded-md bg-white/5 px-2 py-0.5 text-white/80">
                          {card.badge}
                        </span>
                      </div>
                    </div>
                  );
                })
              )}
            </div>

            {/* Action Pills */}
            <div className="mt-4 grid grid-cols-3 gap-2">
              <button
                type="button"
                disabled={cards.length === 0}
                onClick={() => handleSwipe('left')}
                className="flex flex-col items-center gap-1 rounded-2xl border border-red-500/25 bg-red-500/10 py-2.5 text-xs font-semibold text-red-300 transition hover:bg-red-500/20 disabled:opacity-35"
              >
                <Trash2 className="h-4 w-4" />
                Queue
              </button>
              <button
                type="button"
                disabled={cards.length === 0}
                onClick={() => handleSwipe('up')}
                className="flex flex-col items-center gap-1 rounded-2xl border border-amber-500/25 bg-amber-500/10 py-2.5 text-xs font-semibold text-amber-300 transition hover:bg-amber-500/20 disabled:opacity-35"
              >
                <Clock className="h-4 w-4" />
                +7 Days
              </button>
              <button
                type="button"
                disabled={cards.length === 0}
                onClick={() => handleSwipe('right')}
                className="flex flex-col items-center gap-1 rounded-2xl border border-[#0AD680]/30 bg-[#0AD680]/15 py-2.5 text-xs font-semibold text-[#0AD680] transition hover:bg-[#0AD680]/25 disabled:opacity-35"
              >
                <ShieldCheck className="h-4 w-4" />
                Store
              </button>
            </div>
          </div>
        ) : (
          <div className="space-y-3">
            <div className="flex items-center justify-between text-xs">
              <span className="inline-flex items-center gap-1.5 font-semibold text-white">
                <Layers className="h-3.5 w-3.5 text-[#0AD680]" />
                {dupesCleaned ? '0 extra copies left' : 'Exact + Near dHash Cluster'}
              </span>
              <span className="font-mono-tech text-[11px] text-[#0AD680]">
                {dupesCleaned ? '4.5 MB freed' : '4.5 MB extra'}
              </span>
            </div>

            <div className="space-y-2">
              {DUPLICATE_PAIR.filter((d) => !dupesCleaned || d.keep).map((item) => (
                <div
                  key={item.id}
                  className={`flex items-center justify-between rounded-xl border p-2.5 ${
                    item.keep
                      ? 'border-[#0AD680]/40 bg-[#0AD680]/10'
                      : 'border-red-400/30 bg-red-500/10'
                  }`}
                >
                  <div className="min-w-0 pr-2">
                    <span
                      className={`inline-block rounded px-1.5 py-0.5 text-[9px] font-bold uppercase ${
                        item.keep
                          ? 'bg-[#0AD680] text-[#0B0D0F]'
                          : 'bg-red-500 text-white'
                      }`}
                    >
                      {item.label}
                    </span>
                    <p className="mt-1 truncate text-xs font-medium text-white">
                      {item.name}
                    </p>
                    <p className="font-mono-tech text-[10px] text-[#939AA3]">
                      dHash: {item.hash}
                    </p>
                  </div>
                  <span className="font-mono-tech shrink-0 text-xs font-semibold text-white/80">
                    {item.sizeMb}
                  </span>
                </div>
              ))}
            </div>

            {!dupesCleaned ? (
              <button
                type="button"
                onClick={() => {
                  setDupesCleaned(true);
                  setQueuedCount((c) => c + 2);
                }}
                className="w-full rounded-full bg-red-500 py-2.5 text-xs font-bold text-white transition hover:bg-red-400"
              >
                Delete 2 Extra Copies (4.5 MB)
              </button>
            ) : (
              <button
                type="button"
                onClick={() => setDupesCleaned(false)}
                className="w-full rounded-full border border-white/15 bg-white/5 py-2.5 text-xs font-semibold text-white hover:bg-white/10"
              >
                Reset Duplicate Demo
              </button>
            )}
          </div>
        )}
      </div>
    </div>
  );
}
