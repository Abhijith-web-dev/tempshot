/**
 * Segmented vertical pill bar matching the BRIK® progress meter UI,
 * with smooth per-segment fill and active leading-edge indicator while scanning.
 */
export function SegmentedBar({ percent = 79, segments = 16, isScanning = false }) {
  const filledCount = Math.round((Math.max(0, Math.min(100, percent)) / 100) * segments);
  return (
    <div
      className="flex items-center gap-[3px]"
      role="progressbar"
      aria-valuenow={Math.round(percent)}
      aria-valuemin={0}
      aria-valuemax={100}
    >
      {Array.from({ length: segments }).map((_, idx) => {
        const active = idx < filledCount;
        const isHead = isScanning && idx === filledCount - 1;
        return (
          <span
            key={idx}
            className={`h-6 w-2 rounded-[3px] transition-all duration-200 ${
              active
                ? isHead
                  ? 'scale-y-110 bg-[#F4F2EC] shadow-[0_0_10px_rgba(199,195,244,0.65)]'
                  : 'bg-[#C7C3F4]'
                : 'bg-[#173D42]'
            }`}
          />
        );
      })}
    </div>
  );
}

/**
 * Interlocking notched seam divider between BRIK® bento blocks.
 */
export function NotchedSeam() {
  return <div className="brik-notch-seam w-full" aria-hidden="true" />;
}
