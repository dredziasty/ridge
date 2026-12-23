import type { DemoSessionInfo, TurnstileGateReason } from "../model/demoTypes";

/** Refresh margin before cookie expiry to avoid mid-request 401s. */
const SESSION_EXPIRY_SKEW_SECS = 15;

export interface DemoSessionGateSnapshot {
  modalOpen: boolean;
  reason: TurnstileGateReason | null;
  isSubmitting: boolean;
  error: string | null;
  expiresAt: number | null;
}

export type DemoSessionGateListener = (
  snapshot: DemoSessionGateSnapshot,
) => void;

export class DemoSessionCancelledError extends Error {
  constructor() {
    super("Weryfikacja została anulowana.");
    this.name = "DemoSessionCancelledError";
  }
}

/**
 * Pure, framework-agnostic state machine managing the lazy Cloudflare Turnstile
 * session gate. Coalesces concurrent verification callers onto a single modal prompt
 * and handles expiry, submission errors, and cancellation cleanly.
 */
export class DemoSessionGateController {
  private modalOpen = false;
  private reason: TurnstileGateReason | null = null;
  private isSubmitting = false;
  private error: string | null = null;
  private expiresAt: number | null = null;
  private waiters: Array<{
    resolve: () => void;
    reject: (err: Error) => void;
  }> = [];
  private listeners = new Set<DemoSessionGateListener>();
  private readonly nowUnixSec: () => number;

  constructor(nowUnixSec: () => number = () => Math.floor(Date.now() / 1000)) {
    this.nowUnixSec = nowUnixSec;
  }

  getSnapshot(): DemoSessionGateSnapshot {
    return {
      modalOpen: this.modalOpen,
      reason: this.reason,
      isSubmitting: this.isSubmitting,
      error: this.error,
      expiresAt: this.expiresAt,
    };
  }

  subscribe(listener: DemoSessionGateListener): () => void {
    this.listeners.add(listener);
    listener(this.getSnapshot());
    return () => this.listeners.delete(listener);
  }

  private emit() {
    const snap = this.getSnapshot();
    for (const listener of this.listeners) {
      listener(snap);
    }
  }

  hasValidSession(): boolean {
    if (this.expiresAt === null) return false;
    return this.nowUnixSec() + SESSION_EXPIRY_SKEW_SECS < this.expiresAt;
  }

  invalidateSession() {
    this.expiresAt = null;
    this.emit();
  }

  /**
   * Ensures a verified demo session exists, lazily opening the Turnstile gate
   * modal if needed. Concurrent callers share the same in-flight prompt.
   */
  ensureVerified(
    reason: TurnstileGateReason,
    signal?: AbortSignal,
  ): Promise<void> {
    if (this.hasValidSession()) {
      return Promise.resolve();
    }
    if (signal?.aborted) {
      return Promise.reject(new DOMException("Aborted", "AbortError"));
    }

    if (!this.modalOpen) {
      this.modalOpen = true;
      this.reason = reason;
      this.error = null;
      this.emit();
    }

    return new Promise<void>((resolve, reject) => {
      const waiter = { resolve, reject };
      this.waiters.push(waiter);

      if (signal) {
        const onAbort = () => {
          const idx = this.waiters.indexOf(waiter);
          if (idx !== -1) {
            this.waiters.splice(idx, 1);
            reject(new DOMException("Aborted", "AbortError"));
            if (this.waiters.length === 0 && !this.isSubmitting) {
              this.modalOpen = false;
              this.reason = null;
              this.emit();
            }
          }
        };
        signal.addEventListener("abort", onAbort, { once: true });
      }
    });
  }

  async submitToken(
    token: string,
    exchangeFn: (token: string) => Promise<DemoSessionInfo>,
  ): Promise<boolean> {
    if (this.isSubmitting) return false;
    const trimmed = token.trim();
    if (!trimmed) {
      this.error = "Brak tokenu weryfikacyjnego. Spróbuj ponownie.";
      this.emit();
      return false;
    }

    this.isSubmitting = true;
    this.error = null;
    this.emit();

    try {
      const info = await exchangeFn(trimmed);
      this.expiresAt = info.expiresAt;
      this.modalOpen = false;
      this.reason = null;
      this.isSubmitting = false;
      this.error = null;
      const pending = this.waiters.splice(0, this.waiters.length);
      this.emit();
      for (const w of pending) w.resolve();
      return true;
    } catch (err) {
      this.isSubmitting = false;
      this.error =
        err instanceof Error
          ? err.message
          : "Nie udało się zweryfikować sesji demo.";
      this.emit();
      return false;
    }
  }

  cancel() {
    if (this.isSubmitting) return;
    this.modalOpen = false;
    this.reason = null;
    this.error = null;
    const pending = this.waiters.splice(0, this.waiters.length);
    this.emit();
    const cancelErr = new DemoSessionCancelledError();
    for (const w of pending) w.reject(cancelErr);
  }

  reset() {
    this.modalOpen = false;
    this.reason = null;
    this.isSubmitting = false;
    this.error = null;
    this.expiresAt = null;
    const pending = this.waiters.splice(0, this.waiters.length);
    this.emit();
    const cancelErr = new DemoSessionCancelledError();
    for (const w of pending) w.reject(cancelErr);
  }
}
