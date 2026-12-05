import { useRef, useState } from 'react';
import gsap from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { useGSAP } from '@gsap/react';
import {
  Download,
  ArrowUpRight,
  Cpu,
  ShieldCheck,
  Sparkles,
  Layers,
  ScanLine,
  Github,
  Smartphone,
  Zap,
} from 'lucide-react';
import InteractivePhoneDemo from './components/InteractivePhoneDemo';
import {
  APK_RELEASES,
  GITHUB_REPO_URL,
  SMART_BUCKETS,
} from './data/tempshotData';

gsap.registerPlugin(ScrollTrigger, useGSAP);

export default function App() {
  const rootRef = useRef(null);
  const heroRef = useRef(null);
  const pipelinePinRef = useRef(null);
  const bucketsWrapRef = useRef(null);
  const bucketsTrackRef = useRef(null);

  const [selectedAbi, setSelectedAbi] = useState(APK_RELEASES[0]);

  useGSAP(
    () => {
      // 1. Hero opening entrance choreography (GPU transforms + opacity only)
      const heroTl = gsap.timeline({ defaults: { ease: 'power3.out' } });
      heroTl
        .from('.hero-bracket', {
          scale: 1.25,
          opacity: 0,
          duration: 0.7,
          stagger: 0.08,
        })
        .from(
          '.hero-stagger',
          {
            y: 34,
            opacity: 0,
            duration: 0.75,
            stagger: 0.1,
          },
          '-=0.45'
        )
        .from(
          '.hero-float-card',
          {
            y: 50,
            scale: 0.92,
            opacity: 0,
            duration: 0.85,
            stagger: 0.12,
          },
          '-=0.55'
        );

      // 2. Hero multi-depth scroll parallax (scrubbed GPU transforms with dramatic pixel depth)
      gsap.to('.parallax-slow', {
        y: -90,
        ease: 'none',
        scrollTrigger: {
          trigger: heroRef.current,
          start: 'top top',
          end: 'bottom top',
          scrub: 0.6,
        },
      });

      gsap.to('.parallax-left', {
        y: -120,
        x: -24,
        rotation: -10,
        ease: 'none',
        scrollTrigger: {
          trigger: heroRef.current,
          start: 'top top',
          end: 'bottom top',
          scrub: 0.7,
        },
      });

      gsap.to('.parallax-right', {
        y: 100,
        x: 24,
        rotation: 10,
        ease: 'none',
        scrollTrigger: {
          trigger: heroRef.current,
          start: 'top top',
          end: 'bottom top',
          scrub: 0.7,
        },
      });

      // 3. Pinned scroll-scrubbed Intelligence Pipeline stage
      const pipeTl = gsap.timeline({
        scrollTrigger: {
          trigger: pipelinePinRef.current,
          start: 'top top',
          end: '+=130%',
          pin: true,
          scrub: 0.75,
        },
      });

      pipeTl
        .from('.pipe-node-1', { y: 36, opacity: 0, scale: 0.95, duration: 0.3 })
        .from('.pipe-beam-1', {
          scaleX: 0,
          transformOrigin: 'left center',
          duration: 0.25,
        })
        .from('.pipe-node-2', { y: 36, opacity: 0, scale: 0.95, duration: 0.3 })
        .from('.pipe-beam-2', {
          scaleX: 0,
          transformOrigin: 'left center',
          duration: 0.25,
        })
        .from('.pipe-node-3', { y: 36, opacity: 0, scale: 0.95, duration: 0.3 })
        .to('.pipe-chip', {
          y: -6,
          borderColor: 'rgba(10, 214, 128, 0.5)',
          stagger: 0.08,
          duration: 0.25,
        });

      // 4. Pinned horizontal Smart Buckets showcase (ease: "none" for crisp 1:1 scroll)
      const track = bucketsTrackRef.current;
      if (track && bucketsWrapRef.current) {
        gsap.to(track, {
          x: () => Math.min(0, -(track.scrollWidth - window.innerWidth + 96)),
          ease: 'none',
          scrollTrigger: {
            trigger: bucketsWrapRef.current,
            start: 'top top',
            end: () =>
              `+=${Math.max(900, track.scrollWidth - window.innerWidth + 200)}`,
            pin: true,
            scrub: 0.85,
            invalidateOnRefresh: true,
          },
        });
      }

      // 5. Staggered batch reveal for architecture cards (compositor-only)
      gsap.set('.reveal-card', { opacity: 0, y: 24 });
      ScrollTrigger.batch('.reveal-card', {
        start: 'top 88%',
        once: true,
        onEnter: (batch) =>
          gsap.to(batch, {
            y: 0,
            opacity: 1,
            duration: 0.6,
            stagger: 0.09,
            ease: 'power2.out',
            clearProps: 'transform,opacity',
          }),
      });

      document.fonts?.ready.then(() => ScrollTrigger.refresh());
    },
    { scope: rootRef }
  );

  return (
    <div ref={rootRef} className="min-h-screen bg-[#0B0D0F] text-[#F5F6F8]">
      {/* Floating Tactical Glass Navbar */}
      <header className="fixed top-4 left-0 right-0 z-50 mx-auto max-w-6xl px-4">
        <nav className="flex items-center justify-between rounded-full border border-white/12 bg-[#13161A]/85 px-4 py-2.5 backdrop-blur-xl">
          <a href="#" className="flex items-center gap-2.5">
            <img
              src="/icon.png"
              alt="tempshot icon"
              className="h-8 w-8 rounded-xl border border-white/15 object-cover"
            />
            <span className="font-display text-lg font-bold tracking-tight">
              tempshot
            </span>
          </a>

          <div className="hidden items-center gap-7 text-sm font-medium text-[#939AA3] md:flex">
            <a href="#pipeline" className="transition hover:text-white">
              AI Pipeline
            </a>
            <a href="#buckets" className="transition hover:text-white">
              17 Buckets
            </a>
            <a href="#cleaner" className="transition hover:text-white">
              Swipe & Dupes
            </a>
            <a href="#download" className="transition hover:text-white">
              Releases
            </a>
          </div>

          <div className="flex items-center gap-2">
            <a
              href={GITHUB_REPO_URL}
              target="_blank"
              rel="noreferrer"
              aria-label="GitHub Repository"
              className="inline-flex h-9 w-9 items-center justify-center rounded-full border border-white/12 bg-white/5 text-white/80 transition hover:bg-white/10 hover:text-white"
            >
              <Github className="h-4 w-4" />
            </a>
            <a
              href="#download"
              className="inline-flex items-center gap-1.5 rounded-full bg-[#0AD680] px-4 py-2 text-xs font-bold text-[#0B0D0F] transition hover:brightness-110"
            >
              <Download className="h-3.5 w-3.5" />
              Get APK
            </a>
          </div>
        </nav>
      </header>

      {/* HERO SECTION WITH 3-LAYER SCROLL PARALLAX */}
      <section
        ref={heroRef}
        className="aperture-grid relative flex min-h-screen flex-col items-center justify-center overflow-hidden px-4 pt-28 pb-20"
      >
        {/* Radial Emerald Glow Backdrop (slow parallax layer) */}
        <div
          aria-hidden="true"
          className="parallax-slow pointer-events-none absolute top-24 h-[520px] w-[520px] rounded-full bg-[#0AD680]/12 blur-[140px]"
        />

        {/* Viewfinder Corner Frame */}
        <div className="relative mx-auto max-w-6xl px-6 py-12 md:px-14">
          <span className="hero-bracket pointer-events-none absolute top-0 left-0 h-10 w-10 rounded-tl-2xl border-t-2 border-l-2 border-white/35" />
          <span className="hero-bracket pointer-events-none absolute top-0 right-0 h-10 w-10 rounded-tr-2xl border-t-2 border-r-2 border-white/35" />
          <span className="hero-bracket pointer-events-none absolute bottom-0 left-0 h-10 w-10 rounded-bl-2xl border-b-2 border-l-2 border-white/35" />
          <span className="hero-bracket pointer-events-none absolute right-0 bottom-0 h-10 w-10 rounded-br-2xl border-r-2 border-b-2 border-white/35" />

          <div className="relative z-10 flex flex-col items-center text-center">
            <div className="hero-stagger mb-6 inline-flex items-center gap-2 rounded-full border border-[#0AD680]/30 bg-[#0AD680]/10 px-4 py-1.5 text-xs font-semibold text-[#0AD680]">
              <Sparkles className="h-3.5 w-3.5" />
              100% Offline ONNX + OCR • Zero Cloud Uploads
            </div>

            <h1 className="hero-stagger font-display max-w-4xl text-4xl leading-[1.03] font-extrabold tracking-tight sm:text-6xl lg:text-7xl">
              Your screenshots shouldn&apos;t outlive their{' '}
              <span className="text-[#0AD680]">purpose.</span>
            </h1>

            <p className="hero-stagger mt-6 max-w-2xl text-base leading-relaxed text-[#939AA3] sm:text-lg">
              <strong className="text-white">tempshot</strong> scans once on first
              launch, sorts captures into 17 offline AI buckets, deduplicates with
              64-bit <span className="font-mono-tech text-white">dHash</span>, and
              turns clutter cleanup into an instant swipe flow.
            </p>

            {/* Primary Download + GitHub CTAs */}
            <div className="hero-stagger mt-9 flex flex-wrap items-center justify-center gap-3.5">
              <a
                href={APK_RELEASES[0].url}
                className="inline-flex items-center gap-2.5 rounded-full bg-[#F5F6F8] px-7 py-3.5 text-sm font-bold text-[#0B0D0F] shadow-[0_0_40px_rgba(10,214,128,0.22)] transition hover:scale-[1.02] hover:bg-[#0AD680]"
              >
                <Download className="h-4 w-4" />
                Download Android APK
                <span className="font-mono-tech rounded-full bg-[#0B0D0F]/10 px-2 py-0.5 text-[11px]">
                  {APK_RELEASES[0].size}
                </span>
              </a>
              <a
                href="#download"
                className="inline-flex items-center gap-2 rounded-full border border-white/15 bg-[#15191E] px-6 py-3.5 text-sm font-semibold text-white transition hover:border-white/30"
              >
                All Architectures
                <ArrowUpRight className="h-4 w-4" />
              </a>
            </div>

            {/* Key Verified Specs Row */}
            <div className="hero-stagger mt-10 grid w-full max-w-2xl grid-cols-3 gap-3 rounded-2xl border border-white/10 bg-[#13161A]/90 p-4 text-left">
              <div>
                <p className="font-mono-tech text-xs text-[#0AD680]">&lt; 25 MB</p>
                <p className="mt-0.5 text-xs text-[#939AA3]">
                  ONNX FP16 + ML Kit OCR models
                </p>
              </div>
              <div className="border-x border-white/10 px-3">
                <p className="font-mono-tech text-xs text-white">62.9–84.5 MB</p>
                <p className="mt-0.5 text-xs text-[#939AA3]">
                  Split-per-ABI release APKs
                </p>
              </div>
              <div className="pl-2">
                <p className="font-mono-tech text-xs text-white">0 KB Copy</p>
                <p className="mt-0.5 text-xs text-[#939AA3]">
                  Path references & zlib OCR only
                </p>
              </div>
            </div>
          </div>

          {/* Flanking Parallax Floating Cards (Desktop Depth Layer) */}
          <div className="parallax-left hero-float-card pointer-events-none absolute -top-4 -left-10 hidden w-56 -rotate-6 rounded-2xl border border-white/12 bg-[#161A20]/95 p-3.5 shadow-2xl xl:block">
            <span className="rounded-full bg-[#059669]/20 px-2 py-0.5 text-[10px] font-bold text-[#0AD680]">
              Payments • 7d TTL
            </span>
            <p className="mt-2 text-xs font-semibold text-white">
              Paid ₹450 • Zomato UPI
            </p>
            <p className="font-mono-tech mt-1 text-[10px] text-[#939AA3]">
              Marksheets disambiguated -&gt; Reports
            </p>
          </div>

          <div className="parallax-right hero-float-card pointer-events-none absolute -right-10 -bottom-2 hidden w-56 rotate-6 rounded-2xl border border-white/12 bg-[#161A20]/95 p-3.5 shadow-2xl xl:block">
            <span className="rounded-full bg-[#EC4899]/20 px-2 py-0.5 text-[10px] font-bold text-pink-300">
              WhatsApp Wishes • 24h
            </span>
            <p className="mt-2 text-xs font-semibold text-white">
              IMG-20261204-WA0012.jpg
            </p>
            <p className="font-mono-tech mt-1 text-[10px] text-[#939AA3]">
              Non-EXIF greeting auto-expired
            </p>
          </div>
        </div>
      </section>

      {/* PINNED INTELLIGENCE PIPELINE (GSAP SCRUB + PIN) */}
      <section
        id="pipeline"
        ref={pipelinePinRef}
        className="relative flex min-h-screen flex-col justify-center border-y border-white/10 bg-[#0F1215] px-4 py-16"
      >
        <div className="mx-auto w-full max-w-6xl">
          <div className="mb-12 flex flex-col justify-between gap-4 md:flex-row md:items-end">
            <div>
              <p className="font-mono-tech text-xs uppercase tracking-widest text-[#0AD680]">
                Dual-Engine Recognition
              </p>
              <h2 className="font-display mt-2 text-3xl font-bold sm:text-5xl">
                Scan once on install. Zero startup lag after.
              </h2>
            </div>
            <p className="max-w-md text-sm text-[#939AA3]">
              Scroll through how every screenshot passes EXIF screening, 384px
              ONNX isolate classification, ML Kit OCR, and 64-bit dHash
              deduplication cleanly on your device.
            </p>
          </div>

          <div className="grid items-center gap-4 lg:grid-cols-[1fr_auto_1fr_auto_1fr]">
            {/* Node 1 */}
            <div className="pipe-node-1 rounded-3xl border border-white/12 bg-[#161A20] p-6">
              <div className="mb-4 flex h-11 w-11 items-center justify-center rounded-2xl bg-white/8 text-[#0AD680]">
                <ScanLine className="h-5 w-5" />
              </div>
              <p className="font-mono-tech text-xs text-[#939AA3]">01 / GATE</p>
              <h3 className="font-display mt-1 text-xl font-bold">
                EXIF &amp; 384px Screen Gate
              </h3>
              <p className="mt-2 text-sm leading-relaxed text-[#939AA3]">
                Filters out real DCIM camera photos in &lt;1 ms via header EXIF
                while keeping WhatsApp forwarded greeting graphics and posters.
              </p>
            </div>

            <div className="pipe-beam-1 hidden h-0.5 w-10 bg-gradient-to-r from-[#0AD680] to-white/30 lg:block" />

            {/* Node 2 */}
            <div className="pipe-node-2 rounded-3xl border border-white/12 bg-[#161A20] p-6">
              <div className="mb-4 flex h-11 w-11 items-center justify-center rounded-2xl bg-[#0AD680]/15 text-[#0AD680]">
                <Cpu className="h-5 w-5" />
              </div>
              <p className="font-mono-tech text-xs text-[#939AA3]">02 / FUSION</p>
              <h3 className="font-display mt-1 text-xl font-bold">
                ONNX FP16 + ML Kit OCR
              </h3>
              <p className="mt-2 text-sm leading-relaxed text-[#939AA3]">
                24-class MobileNetV4 vision (<span className="font-mono-tech text-white">16.62 MB</span>) + Latin OCR (<span className="font-mono-tech text-white">~4 MB</span>)
                disambiguates UPI receipts from academic marksheets and event
                posters.
              </p>
            </div>

            <div className="pipe-beam-2 hidden h-0.5 w-10 bg-gradient-to-r from-[#0AD680] to-white/30 lg:block" />

            {/* Node 3 */}
            <div className="pipe-node-3 rounded-3xl border border-white/12 bg-[#161A20] p-6">
              <div className="mb-4 flex h-11 w-11 items-center justify-center rounded-2xl bg-white/8 text-[#0AD680]">
                <Layers className="h-5 w-5" />
              </div>
              <p className="font-mono-tech text-xs text-[#939AA3]">03 / INDEX</p>
              <h3 className="font-display mt-1 text-xl font-bold">
                64-bit dHash &amp; Zlib SQLite
              </h3>
              <p className="mt-2 text-sm leading-relaxed text-[#939AA3]">
                Stores only the media path, compressed OCR blob, and 16-hex dHash
                signature for instant O(N) duplicate clustering.
              </p>
            </div>
          </div>

          {/* Pipeline Output Chips */}
          <div className="mt-8 flex flex-wrap gap-2.5">
            {[
              'Marksheets -> Reports (not Payments)',
              'Flyers -> Posters (7d TTL)',
              'WhatsApp Wishes -> Greetings (24h)',
              'IDs & Medical -> Protected Vault',
            ].map((chip) => (
              <span
                key={chip}
                className="pipe-chip font-mono-tech rounded-full border border-white/12 bg-[#15191E] px-4 py-2 text-xs text-[#E4E7EB]"
              >
                {chip}
              </span>
            ))}
          </div>
        </div>
      </section>

      {/* HORIZONTAL SCROLLING 17 SMART BUCKETS (GSAP containerAnimation pattern) */}
      <section
        id="buckets"
        ref={bucketsWrapRef}
        className="relative flex min-h-screen flex-col justify-center overflow-hidden bg-[#0B0D0F] py-16"
      >
        <div className="mx-auto mb-10 w-full max-w-6xl px-6">
          <p className="font-mono-tech text-xs uppercase tracking-widest text-[#0AD680]">
            Split Hub • 17 Smart Buckets
          </p>
          <h2 className="font-display mt-2 text-3xl font-bold sm:text-5xl">
            Sorted by intent, expired by lifecycle.
          </h2>
        </div>

        <div
          ref={bucketsTrackRef}
          className="flex w-max items-stretch gap-5 pl-6 pr-20 md:pl-20"
        >
          {SMART_BUCKETS.map((bucket) => (
            <article
              key={bucket.id}
              className="flex w-[320px] shrink-0 flex-col justify-between rounded-3xl border border-white/12 bg-[#15181D] p-6 sm:w-[360px]"
            >
              <div>
                <div className="flex items-center justify-between gap-2">
                  <span
                    className="h-3 w-3 rounded-full"
                    style={{ backgroundColor: bucket.accent }}
                  />
                  <span className="font-mono-tech rounded-full border border-white/10 bg-white/5 px-3 py-1 text-[11px] text-[#E4E7EB]">
                    {bucket.ttl}
                  </span>
                </div>
                <h3 className="font-display mt-5 text-2xl font-bold text-white">
                  {bucket.title}
                </h3>
                <p className="mt-3 text-sm leading-relaxed text-[#939AA3]">
                  {bucket.detail}
                </p>
              </div>

              <div className="mt-6 rounded-2xl border border-white/8 bg-[#0E1115] p-3.5">
                <p className="font-mono-tech text-[10px] uppercase tracking-wider text-[#939AA3]">
                  Extracted Highlight
                </p>
                <p className="mt-1 truncate text-xs font-semibold text-[#0AD680]">
                  {bucket.highlight}
                </p>
              </div>
            </article>
          ))}
        </div>
      </section>

      {/* INTERACTIVE SWIPE CLEANER & DUPLICATE LAB */}
      <section
        id="cleaner"
        className="film-grain border-y border-white/10 bg-[#101317] px-4 py-24"
      >
        <div className="mx-auto grid max-w-6xl items-center gap-12 lg:grid-cols-2">
          <div>
            <p className="font-mono-tech text-xs uppercase tracking-widest text-[#0AD680]">
              Interactive Cleaner Lab
            </p>
            <h2 className="font-display mt-2 text-3xl font-bold sm:text-5xl">
              Try the swipe deck &amp; dHash cleaner live.
            </h2>
            <p className="mt-4 text-base leading-relaxed text-[#939AA3]">
              Swipe left to stage screenshots in the dedicated{' '}
              <strong className="text-white">Delete Queue</strong> without touching
              originals prematurely, snooze +7 days, or switch tabs inside the phone
              preview to merge 64-bit <span className="font-mono-tech text-white">dHash</span>{' '}
              duplicates in one tap.
            </p>

            <div className="mt-8 grid gap-4 sm:grid-cols-2">
              <div className="reveal-card rounded-2xl border border-white/10 bg-[#161A20] p-5">
                <Zap className="h-5 w-5 text-[#0AD680]" />
                <h3 className="mt-3 font-semibold text-white">
                  Dedicated Delete Queue
                </h3>
                <p className="mt-1.5 text-xs leading-relaxed text-[#939AA3]">
                  Visual 2-column grid to Restore false hits, send to Android OS
                  Trash, or permanently delete from device storage.
                </p>
              </div>
              <div className="reveal-card rounded-2xl border border-white/10 bg-[#161A20] p-5">
                <ShieldCheck className="h-5 w-5 text-[#0AD680]" />
                <h3 className="mt-3 font-semibold text-white">
                  120fps Compositor UI
                </h3>
                <p className="mt-1.5 text-xs leading-relaxed text-[#939AA3]">
                  GPU-isolated transitions, bounded thumbnail decoding, and zero
                  overflow down to compact 320px viewports.
                </p>
              </div>
            </div>
          </div>

          <InteractivePhoneDemo />
        </div>
      </section>

      {/* GITHUB DIRECT APK LAUNCHER DOWNLOAD HUB */}
      <section id="download" className="px-4 py-24">
        <div className="mx-auto max-w-5xl rounded-[36px] border border-white/12 bg-gradient-to-b from-[#171B21] to-[#111418] p-7 sm:p-12">
          <div className="flex flex-col items-start justify-between gap-6 border-b border-white/10 pb-8 md:flex-row md:items-center">
            <div className="flex items-center gap-4">
              <img
                src="/icon.png"
                alt="tempshot launcher icon"
                className="h-16 w-16 rounded-2xl border border-white/15 shadow-lg"
              />
              <div>
                <span className="font-mono-tech text-xs text-[#0AD680]">
                  v1.0.0+1 • Open Source Flutter Release
                </span>
                <h2 className="font-display text-3xl font-bold text-white sm:text-4xl">
                  Download tempshot APK
                </h2>
              </div>
            </div>

            <a
              href={GITHUB_REPO_URL}
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center gap-2 rounded-full border border-white/15 bg-white/5 px-5 py-2.5 text-sm font-semibold text-white transition hover:bg-white/10"
            >
              <Github className="h-4 w-4" />
              Abhijith-web-dev/tempshot
            </a>
          </div>

          {/* Selectable ABI Builds */}
          <div className="mt-8 grid gap-4 md:grid-cols-3">
            {APK_RELEASES.map((rel) => {
              const active = rel.id === selectedAbi.id;
              return (
                <button
                  key={rel.id}
                  type="button"
                  onClick={() => setSelectedAbi(rel)}
                  className={`reveal-card flex flex-col justify-between rounded-2xl border p-5 text-left transition ${
                    active
                      ? 'border-[#0AD680] bg-[#0AD680]/10 shadow-[0_0_30px_rgba(10,214,128,0.14)]'
                      : 'border-white/10 bg-[#13161B] hover:border-white/25'
                  }`}
                >
                  <div>
                    <div className="flex items-center justify-between">
                      <span className="font-mono-tech text-sm font-bold text-white">
                        {rel.arch}
                      </span>
                      <Smartphone
                        className={`h-4 w-4 ${
                          active ? 'text-[#0AD680]' : 'text-[#939AA3]'
                        }`}
                      />
                    </div>
                    <p className="mt-1.5 text-xs font-semibold text-[#0AD680]">
                      {rel.badge}
                    </p>
                    <p className="mt-2.5 text-xs leading-relaxed text-[#939AA3]">
                      {rel.description}
                    </p>
                  </div>
                  <p className="font-mono-tech mt-4 text-xs font-semibold text-white">
                    Size: {rel.size}
                  </p>
                </button>
              );
            })}
          </div>

          {/* Direct GitHub Download CTA Bar */}
          <div className="mt-8 flex flex-col items-stretch justify-between gap-4 rounded-2xl border border-white/10 bg-[#0D1014] p-5 sm:flex-row sm:items-center">
            <div className="min-w-0 flex-1">
              <p className="text-sm font-semibold text-white">
                Selected Build: <span className="font-mono-tech text-[#0AD680]">{selectedAbi.arch}</span> ({selectedAbi.size})
              </p>
              <p
                title={selectedAbi.url}
                className="font-mono-tech mt-1 truncate text-[11px] text-[#939AA3]"
              >
                {selectedAbi.url}
              </p>
            </div>
            <a
              href={selectedAbi.url}
              className="inline-flex shrink-0 items-center gap-2 rounded-full bg-[#0AD680] px-7 py-3.5 text-sm font-bold text-[#0B0D0F] transition hover:brightness-110"
            >
              <Download className="h-4 w-4" />
              Download APK ({selectedAbi.size})
            </a>
          </div>
        </div>
      </section>

      <footer className="border-t border-white/10 px-4 py-8 text-center text-xs text-[#939AA3]">
        <p>
          tempshot • Offline Android &amp; iOS screenshot intelligence. Built with
          Flutter, Drift SQLite, ONNX Runtime &amp; ML Kit.
        </p>
      </footer>
    </div>
  );
}
