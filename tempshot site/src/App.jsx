import { useCallback, useEffect, useRef, useState } from 'react';
import gsap from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { useGSAP } from '@gsap/react';
import {
  Download,
  ArrowUpRight,
  ExternalLink,
  Smartphone,
  Sun,
  Moon,
  ShieldCheck,
  Check,
  ChevronDown,
  Globe,
  Cpu,
  Layers,
  UserCheck,
  RotateCcw,
} from 'lucide-react';
import InteractivePhoneDemo from './components/InteractivePhoneDemo';
import GestureTrailCard from './components/GestureTrailCard';
import { NotchedSeam, SegmentedBar } from './components/NotchedBento';
import { CookieBanner, LegalModal } from './components/LegalModals';
import {
  AI_FILTRATION_STAGES,
  APK_RELEASES,
  COMPARISON_ROWS,
  DEVELOPER_INFO,
  FAQ_ITEMS,
  HOW_IT_WORKS,
  PILLAR_GROUPS,
  SITE_INFO,
  SWIPE_CONTROLS,
  detectDeviceApk,
} from './data/tempshotData';

gsap.registerPlugin(ScrollTrigger, useGSAP);

function setCookie(name, value, days = 180) {
  const expires = new Date(Date.now() + days * 864e5).toUTCString();
  document.cookie = `${name}=${encodeURIComponent(value)}; expires=${expires}; path=/; SameSite=Lax`;
}

function getCookie(name) {
  const match = document.cookie.match(
    new RegExp('(?:^|; )' + name + '=([^;]*)')
  );
  return match ? decodeURIComponent(match[1]) : null;
}

export default function App() {
  const rootRef = useRef(null);
  const pillarContentRef = useRef(null);

  const [theme, setTheme] = useState(() => {
    if (typeof window === 'undefined') return 'light';
    return getCookie('tempshot_theme') || localStorage.getItem('tempshot-theme') || 'light';
  });
  const [activePillarId, setActivePillarId] = useState(PILLAR_GROUPS[0].id);
  const [releases, setReleases] = useState(APK_RELEASES);
  const [liveVersion, setLiveVersion] = useState(SITE_INFO.latestVersion);
  const [selectedAbi, setSelectedAbi] = useState(APK_RELEASES[0]);
  const [navbarApk, setNavbarApk] = useState(APK_RELEASES[0]);
  const [openFaq, setOpenFaq] = useState(0);
  const [heroPercent, setHeroPercent] = useState(0);
  const [isHeroScanning, setIsHeroScanning] = useState(true);
  const scanRafRef = useRef(null);
  const [legalDoc, setLegalDoc] = useState(null);
  const [showCookieBanner, setShowCookieBanner] = useState(() => {
    if (typeof window === 'undefined') return false;
    return !getCookie('tempshot_cookie_consent');
  });

  useEffect(() => {
    document.documentElement.setAttribute('data-theme', theme);
    localStorage.setItem('tempshot-theme', theme);
    setCookie('tempshot_theme', theme);
  }, [theme]);

  useEffect(() => {
    let active = true;
    detectDeviceApk(APK_RELEASES).then((apk) => {
      if (active && apk) setNavbarApk(apk);
    });
    fetch(SITE_INFO.versionJsonUrl, { cache: 'no-store' })
      .then((r) => (r.ok ? r.json() : null))
      .then((manifest) => {
        if (!active || !manifest?.downloadUrls) return;
        if (manifest.version && manifest.buildNumber) {
          setLiveVersion(`${manifest.version}+${manifest.buildNumber}`);
        }
        const next = APK_RELEASES.map((rel) => {
          const url = manifest.downloadUrls[rel.arch] || rel.url;
          const bytes = manifest.fileSizes?.[rel.arch];
          const size =
            typeof bytes === 'number' && bytes > 0
              ? `${(bytes / (1024 * 1024)).toFixed(2)} MB`
              : rel.size;
          return { ...rel, url, size };
        });
        setReleases(next);
        setSelectedAbi((prev) => next.find((r) => r.id === prev.id) || next[0]);
        detectDeviceApk(next).then((apk) => {
          if (active && apk) setNavbarApk(apk);
        });
      })
      .catch(() => {});
    return () => {
      active = false;
    };
  }, []);

  const runHeroScan = useCallback(() => {
    if (scanRafRef.current) cancelAnimationFrame(scanRafRef.current);
    const reduced =
      typeof window !== 'undefined' &&
      window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (reduced) {
      setHeroPercent(79);
      setIsHeroScanning(false);
      return;
    }

    setIsHeroScanning(true);
    setHeroPercent(0);
    const target = 79;
    const durationMs = 1550;
    const start = performance.now();

    const step = (now) => {
      const t = Math.min(1, (now - start) / durationMs);
      // Cubic ease-out for natural scan-to-settle feel
      const eased = 1 - Math.pow(1 - t, 3);
      setHeroPercent(Math.round(eased * target));
      if (t < 1) {
        scanRafRef.current = requestAnimationFrame(step);
      } else {
        setHeroPercent(target);
        setIsHeroScanning(false);
      }
    };
    scanRafRef.current = requestAnimationFrame(step);
  }, []);

  useEffect(() => {
    runHeroScan();
    return () => {
      if (scanRafRef.current) cancelAnimationFrame(scanRafRef.current);
    };
  }, [runHeroScan]);

  const heroScanStatus = !isHeroScanning
    ? 'Gallery storage reclaimed'
    : heroPercent < 30
      ? 'Scanning delta watermark...'
      : heroPercent < 60
        ? 'Filtering 39 AI buckets...'
        : 'Clustering dHash dupes...';

  const handleCookieChoice = (choice) => {
    setCookie('tempshot_cookie_consent', choice);
    setShowCookieBanner(false);
  };

  const activePillar =
    PILLAR_GROUPS.find((p) => p.id === activePillarId) || PILLAR_GROUPS[0];

  useGSAP(
    () => {
      const mm = gsap.matchMedia();
      mm.add('(prefers-reduced-motion: no-preference)', () => {
        gsap.to('.scroll-progress', {
          scaleX: 1,
          ease: 'none',
          scrollTrigger: {
            trigger: rootRef.current,
            start: 'top top',
            end: 'bottom bottom',
            scrub: 0.2,
          },
        });

        gsap.from('.hero-in', {
          y: 24,
          opacity: 0,
          duration: 0.6,
          stagger: 0.08,
          ease: 'power3.out',
          clearProps: 'transform,opacity',
        });

        gsap.set('.bento-reveal', { y: 20, opacity: 0 });
        ScrollTrigger.batch('.bento-reveal', {
          start: 'top 88%',
          once: true,
          onEnter: (batch) =>
            gsap.to(batch, {
              y: 0,
              opacity: 1,
              duration: 0.5,
              stagger: 0.08,
              ease: 'power2.out',
              clearProps: 'transform,opacity',
            }),
        });
      });

      document.fonts?.ready.then(() => ScrollTrigger.refresh());
      return () => mm.revert();
    },
    { scope: rootRef }
  );

  useGSAP(
    () => {
      if (!pillarContentRef.current) return;
      if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
      gsap.fromTo(
        '.pillar-item',
        { y: 10, opacity: 0 },
        {
          y: 0,
          opacity: 1,
          duration: 0.32,
          stagger: 0.045,
          ease: 'power2.out',
          clearProps: 'transform,opacity',
        }
      );
    },
    { dependencies: [activePillarId], scope: pillarContentRef }
  );

  return (
    <div
      ref={rootRef}
      className="brik-grid min-h-screen bg-[var(--bg-page)] text-[var(--ink-on-page)] transition-colors duration-300"
    >
      <div className="scroll-progress fixed top-0 left-0 z-[60] h-[3px] w-full origin-left scale-x-0 bg-[#C7C3F4]" />

      {/* Minimal Floating Pill Header */}
      <header className="fixed top-4 left-0 right-0 z-50 mx-auto max-w-5xl px-4">
        <nav className="flex items-center justify-between rounded-full border border-[var(--border-subtle)] bg-[#062124]/95 px-4 py-2 text-[#F4F2EC] shadow-lg backdrop-blur-xl">
          <a href="#" className="flex items-center gap-2.5">
            <img
              src="/icon.png"
              alt="tempshot Android screenshot organizer icon"
              className="h-8 w-8 rounded-xl border border-[#173D42] object-cover"
            />
            <span className="font-display text-base font-extrabold tracking-tight">
              tempshot®
            </span>
          </a>

          <div className="hidden items-center gap-6 text-xs font-semibold text-[#93AEB2] md:flex">
            <a href="#ai-filter" className="transition hover:text-[#C7C3F4]">
              Local AI Filter
            </a>
            <a href="#lab" className="transition hover:text-[#C7C3F4]">
              Swipe Cleaner
            </a>
            <a href="#buckets" className="transition hover:text-[#C7C3F4]">
              39 Buckets
            </a>
            <a href="#developer" className="transition hover:text-[#C7C3F4]">
              Developer
            </a>
          </div>

          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={() => setTheme((t) => (t === 'light' ? 'dark' : 'light'))}
              aria-label={`Switch to ${theme === 'light' ? 'dark' : 'light'} mode`}
              className="inline-flex h-9 w-9 cursor-pointer items-center justify-center rounded-full border border-[#173D42] bg-[#0B2C30] text-[#C7C3F4] transition hover:border-[#C7C3F4]/50"
            >
              {theme === 'light' ? (
                <Moon className="h-4 w-4" />
              ) : (
                <Sun className="h-4 w-4" />
              )}
            </button>
            <a
              href={navbarApk.url}
              download
              title={`Detected build: ${navbarApk.arch} (${navbarApk.size})`}
              className="inline-flex min-h-[36px] items-center gap-1.5 rounded-full bg-[#C7C3F4] px-4 text-xs font-bold text-[#062124] transition hover:brightness-105"
            >
              <Download className="h-3.5 w-3.5" />
              <span>APK</span>
              <span className="font-mono-tech hidden rounded-full bg-[#062124]/15 px-2 py-0.5 text-[10px] sm:inline">
                {navbarApk.arch}
              </span>
            </a>
          </div>
        </nav>
      </header>

      <main>
        {/* 1. HERO SECTION */}
        <section className="mx-auto grid max-w-6xl items-center gap-10 px-4 pt-28 pb-16 lg:grid-cols-[1.12fr_0.88fr] lg:pt-36 lg:pb-20">
          <div>
            <h1 className="hero-in font-display text-4xl leading-[1.04] font-extrabold sm:text-6xl">
              Stop drowning in screenshots.{' '}
              <span className="opacity-70">Reclaim your gallery.</span>
            </h1>

            <p className="hero-in mt-5 max-w-xl text-base leading-relaxed text-[var(--ink-muted-on-page)] sm:text-lg">
              <strong>tempshot</strong> combines offline AI image filtration with a
              Tinder-style swipe deck. It sorts OTPs, UPI receipts, tickets, and
              accidental blank captures automatically, removes duplicates, and
              frees gigabytes without touching your camera roll.
            </p>

            <div className="hero-in mt-8 flex flex-wrap items-center gap-3">
              <a
                href="#download"
                className="inline-flex min-h-[48px] items-center gap-2.5 rounded-full bg-[#062124] px-6 text-sm font-bold text-[#F4F2EC] shadow-md transition hover:scale-[1.02]"
              >
                <Download className="h-4 w-4 text-[#C7C3F4]" />
                Download Android APK
                <span className="font-mono-tech rounded-full bg-[#C7C3F4] px-2 py-0.5 text-[11px] font-bold text-[#062124]">
                  {APK_RELEASES[0].size}
                </span>
              </a>
              <a
                href="#lab"
                className="inline-flex min-h-[48px] items-center gap-1.5 rounded-full border border-[var(--border-subtle)] bg-[var(--bg-card-contrast)] px-6 text-sm font-semibold text-[#062124] transition hover:opacity-90"
              >
                Try Swipe Demo
                <ArrowUpRight className="h-4 w-4" />
              </a>
            </div>
          </div>

          {/* Signature BRIK® Notched Bento Overview Card */}
          <div className="hero-in rounded-[36px] border border-[var(--border-subtle)] bg-[var(--bg-frame)] p-3 shadow-2xl">
            <div className="flex items-center justify-between rounded-[22px] bg-[#062124] px-5 py-3.5 text-[#F4F2EC]">
              <span className="font-display text-base font-bold">tempshot®</span>
              <span className="font-mono-tech rounded-full bg-[#C7C3F4] px-3 py-1 text-[11px] font-bold text-[#062124]">
                OFFLINE VAULT
              </span>
            </div>

            <NotchedSeam />

            <div className="rounded-[24px] bg-[#062124] px-5 py-5 text-[#F4F2EC]">
              <div className="flex items-center justify-between gap-2">
                <p className="text-xs text-[#93AEB2]">{heroScanStatus}</p>
                <button
                  type="button"
                  onClick={runHeroScan}
                  aria-label="Replay scan progress animation"
                  className="inline-flex cursor-pointer items-center gap-1 rounded-full bg-[#0B2C30] px-2.5 py-0.5 font-mono-tech text-[10px] font-semibold text-[#C7C3F4] transition hover:bg-[#173D42]"
                >
                  <RotateCcw
                    className={`h-2.5 w-2.5 ${isHeroScanning ? 'animate-spin' : ''}`}
                  />
                  {isHeroScanning ? 'Scanning' : 'Re-scan'}
                </button>
              </div>
              <p className="font-display mt-1 text-xl font-bold">
                Local AI + Swipe Digest
              </p>
              <div className="mt-4 flex items-center justify-between gap-4">
                <span className="font-display font-mono-tech w-20 text-4xl font-extrabold">
                  {heroPercent}%
                </span>
                <SegmentedBar
                  percent={heroPercent}
                  segments={16}
                  isScanning={isHeroScanning}
                />
              </div>
            </div>

            <NotchedSeam />

            <div className="grid grid-cols-2 gap-1.5">
              <div className="rounded-[22px] bg-[#062124] p-4 text-[#F4F2EC]">
                <p className="text-[11px] text-[#93AEB2]">Scan speed</p>
                <p className="font-display mt-2 text-2xl font-extrabold">
                  25+ img/s
                </p>
              </div>
              <div className="rounded-[22px] bg-[#062124] p-4 text-[#F4F2EC]">
                <p className="text-[11px] text-[#93AEB2]">Smart buckets</p>
                <p className="font-display mt-2 text-2xl font-extrabold text-[#C7C3F4]">
                  39
                </p>
              </div>
            </div>
          </div>
        </section>

        {/* 2. HOW IT WORKS */}
        <section id="how-it-works" className="mx-auto max-w-6xl px-4 py-12">
          <div className="bento-reveal mb-6">
            <h2 className="font-display text-2xl font-extrabold sm:text-3xl">
              How tempshot cleans your screenshot backlog
            </h2>
          </div>
          <div className="grid gap-4 md:grid-cols-3">
            {HOW_IT_WORKS.map((item) => (
              <div
                key={item.step}
                className="bento-reveal rounded-[26px] border border-[var(--border-subtle)] bg-[#062124] p-6 text-[#F4F2EC]"
              >
                <span className="font-mono-tech inline-block rounded-full bg-[#C7C3F4] px-2.5 py-0.5 text-[11px] font-bold text-[#062124]">
                  STEP {item.step}
                </span>
                <h3 className="font-display mt-4 text-lg font-bold">
                  {item.title}
                </h3>
                <p className="mt-2 text-sm leading-relaxed text-[#93AEB2]">
                  {item.detail}
                </p>
              </div>
            ))}
          </div>
        </section>

        {/* 3. LOCAL AI IMAGE FILTRATION ARCHITECTURE */}
        <section id="ai-filter" className="mx-auto max-w-6xl px-4 py-12">
          <div className="bento-reveal rounded-[34px] border border-[var(--border-subtle)] bg-[#062124] p-6 text-[#F4F2EC] sm:p-10">
            <div className="flex flex-col justify-between gap-4 border-b border-[#173D42] pb-6 md:flex-row md:items-end">
              <div>
                <div className="inline-flex items-center gap-2 text-xs font-semibold text-[#C7C3F4]">
                  <Cpu className="h-4 w-4" />
                  <span>LOCAL AI IMAGE FILTRATION</span>
                </div>
                <h2 className="font-display mt-2 text-3xl font-extrabold">
                  4-stage offline filtration—zero cloud uploads
                </h2>
              </div>
              <p className="max-w-md text-sm text-[#93AEB2]">
                Every screenshot is screened locally on your phone so camera
                photos stay untouched and blank pocket captures are caught
                immediately.
              </p>
            </div>

            <div className="mt-6 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
              {AI_FILTRATION_STAGES.map((stage) => (
                <div
                  key={stage.code}
                  className="rounded-[22px] border border-[#173D42] bg-[#0B2C30] p-5"
                >
                  <span className="font-mono-tech text-xs font-bold text-[#C7C3F4]">
                    STAGE {stage.code}
                  </span>
                  <h3 className="font-display mt-2 text-base font-bold">
                    {stage.title}
                  </h3>
                  <p className="mt-2 text-xs leading-relaxed text-[#93AEB2]">
                    {stage.detail}
                  </p>
                </div>
              ))}
            </div>
          </div>
        </section>

        {/* 4. INTERACTIVE BRIK® SWIPE LAB (TINDER-STYLE DELETE + UNDO) */}
        <section id="lab" className="mx-auto max-w-6xl px-4 py-14">
          <div className="grid items-center gap-10 lg:grid-cols-2">
            <div className="space-y-6">
              <div className="bento-reveal">
                <div className="inline-flex items-center gap-2 text-xs font-semibold text-[var(--ink-muted-on-page)]">
                  <Layers className="h-4 w-4" />
                  <span>TINDER-STYLE SWIPE CLEANER</span>
                </div>
                <h2 className="font-display mt-2 text-3xl font-extrabold sm:text-4xl">
                  Swipe left to trash. Swipe right to store.
                </h2>
                <p className="mt-3 text-sm leading-relaxed text-[var(--ink-muted-on-page)] sm:text-base">
                  Review expired screenshots like a Tinder card stack—complete
                  with instant TRASH and STORE stamps, 7-day snoozing, and 1-tap
                  Undo before anything hits Android OS Trash.
                </p>
              </div>

              <div className="bento-reveal grid grid-cols-2 gap-2.5">
                {SWIPE_CONTROLS.map((ctrl) => (
                  <div
                    key={ctrl.gesture}
                    className="rounded-[22px] border border-[var(--border-subtle)] bg-[#062124] p-4 text-[#F4F2EC]"
                  >
                    <div className="flex items-center justify-between">
                      <span className="text-xs font-bold">{ctrl.gesture}</span>
                      <span
                        className={`font-mono-tech text-[10px] font-bold ${ctrl.tone}`}
                      >
                        {ctrl.stamp}
                      </span>
                    </div>
                    <p className="mt-2 text-[11px] leading-relaxed text-[#93AEB2]">
                      {ctrl.detail}
                    </p>
                  </div>
                ))}
              </div>

              <div className="bento-reveal">
                <GestureTrailCard />
              </div>
            </div>

            <div className="bento-reveal space-y-4">
              <InteractivePhoneDemo />
              <div className="mx-auto flex max-w-[366px] items-center gap-3 rounded-[22px] bg-[#062124] p-4 text-[#F4F2EC]">
                <ShieldCheck className="h-5 w-5 shrink-0 text-[#C7C3F4]" />
                <p className="text-xs leading-relaxed text-[#93AEB2]">
                  <strong className="text-[#F4F2EC]">Safe Delete Queue:</strong>{' '}
                  Left-swipes wait in your queue so you can review or restore
                  before Android OS Trash.
                </p>
              </div>
            </div>
          </div>
        </section>

        {/* 5. 39-BUCKET EXPLORER + COMPARISON TABLE */}
        <section id="buckets" className="mx-auto max-w-6xl space-y-8 px-4 py-14">
          <div className="bento-reveal rounded-[34px] bg-[#062124] p-6 text-[#F4F2EC] sm:p-10">
            <div className="flex flex-col justify-between gap-6 border-b border-[#173D42] pb-6 md:flex-row md:items-end">
              <div>
                <h2 className="font-display text-3xl font-extrabold">
                  39 automatic screenshot categories
                </h2>
                <p className="mt-1.5 text-sm text-[#93AEB2]">
                  Offline OCR text search finds any receipt, Wi-Fi password, or
                  order ID in milliseconds.
                </p>
              </div>

              <div className="flex flex-wrap gap-2">
                {PILLAR_GROUPS.map((group) => {
                  const active = group.id === activePillarId;
                  return (
                    <button
                      key={group.id}
                      type="button"
                      onClick={() => setActivePillarId(group.id)}
                      className={`min-h-[40px] cursor-pointer rounded-full px-4 text-xs font-semibold transition ${
                        active
                          ? 'bg-[#C7C3F4] text-[#062124]'
                          : 'border border-[#173D42] bg-[#0B2C30] text-[#93AEB2] hover:text-[#F4F2EC]'
                      }`}
                    >
                      {group.label}
                    </button>
                  );
                })}
              </div>
            </div>

            <div ref={pillarContentRef} className="mt-6">
              <div className="mb-5 flex flex-wrap items-center justify-between gap-2">
                <p className="text-sm text-[#93AEB2]">{activePillar.summary}</p>
                <span className="font-mono-tech rounded-full bg-[#0B2C30] px-3 py-1 text-xs font-semibold text-[#C7C3F4]">
                  {activePillar.count}
                </span>
              </div>

              <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                {activePillar.items.map((item) => (
                  <div
                    key={item.title}
                    className="pillar-item flex flex-col justify-between rounded-[22px] bg-[#FAF8F3] p-4 text-[#062124]"
                  >
                    <div className="flex items-center justify-between gap-2">
                      <h3 className="font-display text-sm font-bold">
                        {item.title}
                      </h3>
                      <span className="font-mono-tech rounded-full bg-[#062124] px-2 py-0.5 text-[10px] font-bold text-[#C7C3F4]">
                        {item.ttl}
                      </span>
                    </div>
                    <p className="font-mono-tech mt-3 truncate text-[11px] font-medium text-[#566B6E]">
                      {item.sample}
                    </p>
                  </div>
                ))}
              </div>
            </div>
          </div>

          <div className="bento-reveal overflow-hidden rounded-[30px] border border-[var(--border-subtle)] bg-[#062124] text-[#F4F2EC]">
            <div className="border-b border-[#173D42] px-6 py-5">
              <h2 className="font-display text-2xl font-extrabold">
                Why choose tempshot over a standard phone gallery?
              </h2>
            </div>
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead className="bg-[#0B2C30] text-xs uppercase text-[#93AEB2]">
                  <tr>
                    <th className="px-6 py-3.5">Capability</th>
                    <th className="px-6 py-3.5">Standard Gallery</th>
                    <th className="px-6 py-3.5 text-[#C7C3F4]">tempshot</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#173D42]">
                  {COMPARISON_ROWS.map((row) => (
                    <tr key={row.feature}>
                      <td className="px-6 py-4 font-semibold">{row.feature}</td>
                      <td className="px-6 py-4 text-[#93AEB2]">{row.standard}</td>
                      <td className="px-6 py-4 font-semibold text-[#C7C3F4]">
                        <span className="inline-flex items-center gap-1.5">
                          <Check className="h-4 w-4 shrink-0" />
                          {row.tempshot}
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </section>

        {/* 6. FAQ SECTION */}
        <section id="faq" className="mx-auto max-w-6xl px-4 py-12">
          <div className="bento-reveal mb-6">
            <h2 className="font-display text-3xl font-extrabold">
              Frequently asked questions
            </h2>
          </div>
          <div className="space-y-3">
            {FAQ_ITEMS.map((item, idx) => {
              const isOpen = openFaq === idx;
              return (
                <div
                  key={item.q}
                  className="bento-reveal rounded-[24px] border border-[var(--border-subtle)] bg-[#062124] text-[#F4F2EC]"
                >
                  <button
                    type="button"
                    onClick={() => setOpenFaq(isOpen ? -1 : idx)}
                    aria-expanded={isOpen}
                    className="flex w-full cursor-pointer items-center justify-between gap-4 px-6 py-4 text-left"
                  >
                    <h3 className="font-display text-base font-bold">{item.q}</h3>
                    <ChevronDown
                      className={`h-4 w-4 shrink-0 text-[#C7C3F4] transition-transform ${
                        isOpen ? 'rotate-180' : ''
                      }`}
                    />
                  </button>
                  {isOpen && (
                    <p className="border-t border-[#173D42] px-6 py-4 text-sm leading-relaxed text-[#93AEB2]">
                      {item.a}
                    </p>
                  )}
                </div>
              );
            })}
          </div>
        </section>

        {/* 7. DEVELOPER PROFILE (FROM abhijith-dev-io.web.app) */}
        <section id="developer" className="mx-auto max-w-6xl px-4 py-8">
          <div className="bento-reveal flex flex-col justify-between gap-6 rounded-[30px] border border-[var(--border-subtle)] bg-[#FAF8F3] p-6 text-[#062124] sm:p-8 md:flex-row md:items-center">
            <div className="max-w-2xl">
              <div className="inline-flex items-center gap-2 text-xs font-bold uppercase tracking-wider text-[#566B6E]">
                <UserCheck className="h-4 w-4" />
                <span>About the Developer</span>
              </div>
              <h2 className="font-display mt-2 text-2xl font-extrabold sm:text-3xl">
                Built by {DEVELOPER_INFO.name}
              </h2>
              <p className="mt-1 text-sm font-semibold text-[#566B6E]">
                {DEVELOPER_INFO.role} • {DEVELOPER_INFO.affiliation}
              </p>
              <p className="mt-3 text-sm leading-relaxed text-[#566B6E]">
                {DEVELOPER_INFO.bio}
              </p>
              <div className="mt-4 flex flex-wrap gap-2">
                {DEVELOPER_INFO.stack.map((tech) => (
                  <span
                    key={tech}
                    className="font-mono-tech rounded-full bg-[#062124] px-3 py-1 text-[11px] font-semibold text-[#C7C3F4]"
                  >
                    {tech}
                  </span>
                ))}
              </div>
            </div>

            <a
              href={DEVELOPER_INFO.url}
              target="_blank"
              rel="noreferrer"
              className="inline-flex min-h-[48px] shrink-0 items-center justify-center gap-2 rounded-full bg-[#062124] px-6 text-sm font-bold text-[#F4F2EC] transition hover:scale-[1.02]"
            >
              Visit Developer Portfolio
              <ArrowUpRight className="h-4 w-4 text-[#C7C3F4]" />
            </a>
          </div>
        </section>

        {/* 8. DIRECT APK DOWNLOAD HUB */}
        <section id="download" className="mx-auto max-w-6xl px-4 pt-6 pb-20">
          <div className="bento-reveal rounded-[34px] border border-[var(--border-subtle)] bg-[#062124] p-6 text-[#F4F2EC] sm:p-10">
            <div className="flex flex-col justify-between gap-3 border-b border-[#173D42] pb-6 sm:flex-row sm:items-center">
              <div>
                <h2 className="font-display text-3xl font-extrabold">
                  Download tempshot for Android
                </h2>
                <p className="mt-1 text-sm text-[#93AEB2]">
                  Choose your device architecture to install the offline release APK.
                </p>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <span className="font-mono-tech self-start rounded-full bg-[#0B2C30] px-3.5 py-1.5 text-xs font-semibold text-[#C7C3F4]">
                  v{liveVersion} • Android 8.0+
                </span>
                <a
                  href={SITE_INFO.releaseFolderUrl}
                  target="_blank"
                  rel="noreferrer"
                  className="font-mono-tech inline-flex items-center gap-1 rounded-full border border-[#173D42] px-3.5 py-1.5 text-xs font-semibold text-[#F4F2EC] transition hover:border-[#C7C3F4]/60"
                >
                  GitHub APKs <ExternalLink className="h-3 w-3" />
                </a>
              </div>
            </div>

            <div className="mt-6 grid gap-3 md:grid-cols-3">
              {releases.map((rel) => {
                const active = rel.id === selectedAbi.id;
                return (
                  <button
                    key={rel.id}
                    type="button"
                    onClick={() => setSelectedAbi(rel)}
                    className={`flex cursor-pointer flex-col justify-between rounded-[22px] border p-4 text-left transition ${
                      active
                        ? 'border-[#F4F2EC] bg-[#FAF8F3] text-[#062124]'
                        : 'border-[#173D42] bg-[#0B2C30] text-[#F4F2EC] hover:border-[#C7C3F4]/45'
                    }`}
                  >
                    <div>
                      <div className="flex items-center justify-between">
                        <span className="font-mono-tech text-sm font-bold">
                          {rel.arch}
                        </span>
                        <Smartphone className="h-4 w-4 opacity-70" />
                      </div>
                      <p
                        className={`mt-1 text-xs font-semibold ${
                          active ? 'text-[#059669]' : 'text-[#C7C3F4]'
                        }`}
                      >
                        {rel.badge}
                      </p>
                      <p
                        className={`mt-2 text-xs leading-relaxed ${
                          active ? 'text-[#566B6E]' : 'text-[#93AEB2]'
                        }`}
                      >
                        {rel.description}
                      </p>
                    </div>
                    <p className="font-mono-tech mt-3 text-xs font-bold">
                      {rel.size}
                    </p>
                  </button>
                );
              })}
            </div>

            <div className="mt-6 flex flex-col items-stretch justify-between gap-4 rounded-[22px] bg-[#031618] p-4 sm:flex-row sm:items-center">
              <p className="font-mono-tech truncate text-xs text-[#93AEB2]">
                Selected:{' '}
                <span className="font-bold text-[#F4F2EC]">{selectedAbi.arch}</span>{' '}
                • {selectedAbi.size}
              </p>
              <a
                href={selectedAbi.url}
                download
                className="inline-flex min-h-[46px] shrink-0 items-center justify-center gap-2 rounded-full bg-[#C7C3F4] px-6 text-sm font-bold text-[#062124] transition hover:brightness-105"
              >
                <Download className="h-4 w-4" />
                Download APK ({selectedAbi.size})
              </a>
            </div>
          </div>
        </section>
      </main>

      {/* STRUCTURED FOOTER WITH WEBSITE URL, DEVELOPER LINK, TERMS & COOKIES */}
      <footer className="border-t border-[var(--border-subtle)] bg-[#062124] px-4 py-12 text-xs text-[#93AEB2]">
        <div className="mx-auto grid max-w-6xl gap-8 md:grid-cols-4">
          <div className="md:col-span-2">
            <div className="flex items-center gap-2.5">
              <img
                src="/icon.png"
                alt="tempshot footer logo"
                className="h-7 w-7 rounded-lg border border-[#173D42]"
              />
              <span className="font-display text-base font-extrabold text-[#F4F2EC]">
                tempshot®
              </span>
            </div>
            <p className="mt-3 max-w-md leading-relaxed">
              Offline Android screenshot organizer and storage cleaner with local
              AI image filtration, 39 smart buckets, and Tinder-style swipe
              cleanup. Zero cloud uploads, zero tracking.
            </p>
            <div className="mt-3 flex flex-wrap items-center gap-3">
              <a
                href={SITE_INFO.url}
                className="inline-flex items-center gap-1.5 font-mono-tech text-[#C7C3F4] hover:underline"
              >
                <Globe className="h-3.5 w-3.5" />
                {SITE_INFO.url}
              </a>
              <span className="text-[#173D42]">•</span>
              <a
                href={`mailto:${SITE_INFO.supportEmail}`}
                className="text-[#F4F2EC] hover:underline"
              >
                {SITE_INFO.supportEmail}
              </a>
            </div>
          </div>

          <div>
            <h3 className="font-display text-xs font-bold uppercase tracking-wider text-[#F4F2EC]">
              Product
            </h3>
            <ul className="mt-3 space-y-2">
              <li>
                <a href="#ai-filter" className="hover:text-[#C7C3F4]">
                  Local AI Filtration
                </a>
              </li>
              <li>
                <a href="#lab" className="hover:text-[#C7C3F4]">
                  Tinder-Style Swipe Demo
                </a>
              </li>
              <li>
                <a href="#buckets" className="hover:text-[#C7C3F4]">
                  39 Smart Categories
                </a>
              </li>
              <li>
                <a href="#download" className="hover:text-[#C7C3F4]">
                  Download Android APK
                </a>
              </li>
            </ul>
          </div>

          <div>
            <h3 className="font-display text-xs font-bold uppercase tracking-wider text-[#F4F2EC]">
              Developer &amp; Legal
            </h3>
            <ul className="mt-3 space-y-2">
              <li>
                <a
                  href={DEVELOPER_INFO.url}
                  target="_blank"
                  rel="noreferrer"
                  className="inline-flex items-center gap-1 text-[#C7C3F4] hover:underline"
                >
                  {DEVELOPER_INFO.name} Portfolio
                  <ArrowUpRight className="h-3 w-3" />
                </a>
              </li>
              <li>
                <button
                  type="button"
                  onClick={() => setLegalDoc('terms')}
                  className="cursor-pointer hover:text-[#F4F2EC]"
                >
                  Terms &amp; Conditions
                </button>
              </li>
              <li>
                <button
                  type="button"
                  onClick={() => setLegalDoc('cookies')}
                  className="cursor-pointer hover:text-[#F4F2EC]"
                >
                  Cookie Policy
                </button>
              </li>
              <li>
                <button
                  type="button"
                  onClick={() => setShowCookieBanner(true)}
                  className="cursor-pointer text-[#C7C3F4] hover:underline"
                >
                  Cookie Settings
                </button>
              </li>
            </ul>
          </div>
        </div>

        <div className="mx-auto mt-10 flex max-w-6xl flex-col justify-between gap-2 border-t border-[#173D42] pt-6 text-[11px] sm:flex-row">
          <p>
            © 2026 {SITE_INFO.name} ({SITE_INFO.domain}). Built by{' '}
            <a
              href={DEVELOPER_INFO.url}
              target="_blank"
              rel="noreferrer"
              className="text-[#F4F2EC] underline"
            >
              {DEVELOPER_INFO.name}
            </a>
            .
          </p>
          <p>100% On-Device Processing • Essential Cookies Only</p>
        </div>
      </footer>

      <LegalModal activeDoc={legalDoc} onClose={() => setLegalDoc(null)} />
      <CookieBanner
        visible={showCookieBanner}
        onAccept={() => handleCookieChoice('accepted')}
        onEssentialOnly={() => handleCookieChoice('essential')}
        onOpenPolicy={() => setLegalDoc('cookies')}
      />
    </div>
  );
}
