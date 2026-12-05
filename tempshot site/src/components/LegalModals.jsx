import { X, Cookie, FileText } from 'lucide-react';
import { SITE_INFO } from '../data/tempshotData';

export function LegalModal({ activeDoc, onClose }) {
  if (!activeDoc) return null;

  return (
    <div
      className="fixed inset-0 z-[70] flex items-center justify-center bg-black/60 p-4 backdrop-blur-sm"
      role="dialog"
      aria-modal="true"
      aria-labelledby="legal-modal-title"
    >
      <div className="max-h-[85vh] w-full max-w-xl overflow-y-auto rounded-[28px] border border-[var(--border-subtle)] bg-[#062124] p-6 text-[#F4F2EC] shadow-2xl">
        <div className="flex items-center justify-between border-b border-[#173D42] pb-4">
          <div className="flex items-center gap-2.5">
            {activeDoc === 'terms' ? (
              <FileText className="h-5 w-5 text-[#C7C3F4]" />
            ) : (
              <Cookie className="h-5 w-5 text-[#C7C3F4]" />
            )}
            <h2 id="legal-modal-title" className="font-display text-xl font-bold">
              {activeDoc === 'terms'
                ? 'Terms & Conditions of Use'
                : 'Cookie & Storage Policy'}
            </h2>
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close legal dialog"
            className="inline-flex h-9 w-9 cursor-pointer items-center justify-center rounded-full bg-[#0B2C30] text-[#93AEB2] transition hover:text-[#F4F2EC]"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        {activeDoc === 'terms' ? (
          <div className="mt-4 space-y-3 text-xs leading-relaxed text-[#93AEB2]">
            <p className="font-mono-tech text-[11px] text-[#C7C3F4]">
              Effective: {SITE_INFO.effectiveDate} • {SITE_INFO.domain}
            </p>
            <p>
              <strong className="text-[#F4F2EC]">1. Offline Local Utility:</strong>{' '}
              tempshot operates solely on your Android device to index, categorize,
              and manage screenshots stored on your device. No screenshot image or
              extracted OCR text is transmitted to external servers.
            </p>
            <p>
              <strong className="text-[#F4F2EC]">2. File Deletion Responsibility:</strong>{' '}
              Swiping left stages screenshots in the Delete Queue. Confirming deletion
              moves files to Android OS Trash or permanently removes them when you
              choose permanent deletion. You are responsible for reviewing queued
              items before permanent removal.
            </p>
            <p>
              <strong className="text-[#F4F2EC]">3. Permissions &amp; Acceptable Use:</strong>{' '}
              The app requests Android media storage access strictly to read and
              manage screenshot folders. You agree not to reverse-engineer, abuse,
              or redistribute modified builds under the tempshot name without
              attribution.
            </p>
            <p>
              <strong className="text-[#F4F2EC]">4. Warranty Disclaimer:</strong>{' '}
              tempshot is provided &ldquo;as is&rdquo; without warranties of any
              kind. Always keep independent backups of critical legal, financial, or
              medical documents.
            </p>
            <p>
              <strong className="text-[#F4F2EC]">5. Contact:</strong> Questions
              regarding these terms can be sent to{' '}
              <a
                href={`mailto:${SITE_INFO.supportEmail}`}
                className="text-[#C7C3F4] underline"
              >
                {SITE_INFO.supportEmail}
              </a>
              .
            </p>
          </div>
        ) : (
          <div className="mt-4 space-y-3 text-xs leading-relaxed text-[#93AEB2]">
            <p className="font-mono-tech text-[11px] text-[#C7C3F4]">
              Zero Advertising or Cross-Site Tracking Cookies
            </p>
            <p>
              <strong className="text-[#F4F2EC]">1. Essential Preference Cookie:</strong>{' '}
              {SITE_INFO.domain} stores a single functional preference cookie (
              <code className="font-mono-tech text-[#C7C3F4]">
                tempshot_cookie_consent
              </code>
              ) and theme preference (
              <code className="font-mono-tech text-[#C7C3F4]">
                tempshot_theme
              </code>
              ) so your Light/Dark mode choice and banner dismissal are remembered.
            </p>
            <p>
              <strong className="text-[#F4F2EC]">2. No Analytics or Ad Cookies:</strong>{' '}
              We do not load third-party advertising pixels, behavioral trackers, or
              cross-site profiling cookies on this website or inside the Android app.
            </p>
            <p>
              <strong className="text-[#F4F2EC]">3. Managing Preferences:</strong>{' '}
              You can clear or block site cookies anytime in your browser settings, or
              use the &ldquo;Cookie Settings&rdquo; link in the footer.
            </p>
          </div>
        )}

        <div className="mt-6 flex justify-end">
          <button
            type="button"
            onClick={onClose}
            className="min-h-[40px] cursor-pointer rounded-full bg-[#C7C3F4] px-5 text-xs font-bold text-[#062124]"
          >
            Close
          </button>
        </div>
      </div>
    </div>
  );
}

export function CookieBanner({ visible, onAccept, onEssentialOnly, onOpenPolicy }) {
  if (!visible) return null;

  return (
    <div
      role="region"
      aria-label="Cookie consent"
      className="fixed right-4 bottom-4 left-4 z-50 mx-auto max-w-xl rounded-[24px] border border-[#173D42] bg-[#062124]/95 p-4 text-[#F4F2EC] shadow-2xl backdrop-blur-xl"
    >
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div className="flex items-start gap-2.5">
          <Cookie className="mt-0.5 h-4 w-4 shrink-0 text-[#C7C3F4]" />
          <p className="text-xs leading-relaxed text-[#93AEB2]">
            We use only essential cookies to remember your Light/Dark theme and
            consent choice—zero ad trackers.{' '}
            <button
              type="button"
              onClick={onOpenPolicy}
              className="cursor-pointer font-semibold text-[#C7C3F4] underline"
            >
              Cookie Policy
            </button>
          </p>
        </div>
        <div className="flex shrink-0 items-center gap-2">
          <button
            type="button"
            onClick={onEssentialOnly}
            className="min-h-[36px] cursor-pointer rounded-full border border-[#173D42] bg-[#0B2C30] px-3.5 text-[11px] font-semibold text-[#F4F2EC]"
          >
            Essential Only
          </button>
          <button
            type="button"
            onClick={onAccept}
            className="min-h-[36px] cursor-pointer rounded-full bg-[#C7C3F4] px-4 text-[11px] font-bold text-[#062124]"
          >
            Accept
          </button>
        </div>
      </div>
    </div>
  );
}
