import { registerUnauthorizedHandler } from "@/shared/api/apiClient";
import { subscribeRealtime } from "@/shared/api/realtimeClient";
import { isKnownAppRoute } from "@/shared/navigation/appRoutes";
import {
  buildSsoLoginUrl,
  fetchAuthStatus,
  postLogout,
  type UserProfile,
} from "../api/authApi";
import { isAuthEndpointDisabledError } from "../model/authAvailability";

export type AuthStatus = "loading" | "unauthenticated" | "authenticated";

const AUTH_ERROR_MESSAGES: Record<string, string> = {
  access_denied:
    "Twoje konto SSO nie ma uprawnień do Ridge. Poproś administratora o dodanie do odpowiedniej grupy w serwerze SSO.",
  account_disabled:
    "To konto zostało tymczasowo dezaktywowane przez administratora.",
  oidc_unavailable:
    "Serwer logowania SSO jest chwilowo niedostępny. Spróbuj ponownie za moment.",
  oidc_failed:
    "Nie udało się zakończyć logowania przez SSO. Spróbuj zalogować się ponownie.",
};

type SessionClearedListener = () => void;

class AuthState {
  status = $state<AuthStatus>("loading");
  user = $state<UserProfile | null>(null);
  authError = $state<string | null>(null);
  authAvailable = $state(true);
  isBusy = $state(false);

  private listeners = new Set<SessionClearedListener>();

  isAdmin = $derived(this.user?.role === "admin");

  constructor() {
    registerUnauthorizedHandler(() => {
      if (this.status === "authenticated") {
        this.clearLocalSession("Sesja wygasła. Zaloguj się ponownie przez SSO.");
      }
    });

    subscribeRealtime((frame) => {
      if (frame.type !== "session_revoked" || this.status !== "authenticated") {
        return;
      }
      const message =
        frame.reason === "account_disabled"
          ? AUTH_ERROR_MESSAGES.account_disabled
          : frame.reason === "backchannel_logout"
            ? "Wylogowano przez serwer SSO."
            : "Twoja sesja została unieważniona. Zaloguj się ponownie przez SSO.";
      this.clearLocalSession(message);
    });
  }

  onSessionCleared(listener: SessionClearedListener): () => void {
    this.listeners.add(listener);
    return () => this.listeners.delete(listener);
  }

  private consumeUrlAuthError(): string | null {
    if (typeof window === "undefined") return null;
    const url = new URL(window.location.href);
    const code = url.searchParams.get("auth_error");
    if (!code) return null;

    url.searchParams.delete("auth_error");
    const clean = `${url.pathname}${url.search}${url.hash}`;
    window.history.replaceState({}, "", clean || "/");

    return AUTH_ERROR_MESSAGES[code] ?? AUTH_ERROR_MESSAGES.oidc_failed;
  }

  private clearLocalSession(message: string | null = null) {
    this.user = null;
    this.status = "unauthenticated";
    this.authError = message;
    for (const listener of this.listeners) {
      listener();
    }
  }

  async bootstrap(): Promise<void> {
    this.status = "loading";
    const urlError = this.consumeUrlAuthError();
    if (urlError) {
      this.authError = urlError;
    }
    if (typeof window !== "undefined" && !isKnownAppRoute(window.location.pathname)) {
      window.history.replaceState({}, "", "/");
    }

    try {
      const res = await fetchAuthStatus();
      this.authAvailable = true;
      if (res.authenticated && res.user) {
        this.user = res.user;
        this.status = "authenticated";
        this.authError = null;
      } else {
        this.user = null;
        this.status = "unauthenticated";
      }
    } catch (err) {
      this.user = null;
      this.status = "unauthenticated";
      if (isAuthEndpointDisabledError(err)) {
        this.authAvailable = false;
        this.authError = null;
      } else {
        this.authAvailable = true;
        this.authError =
          err instanceof Error
            ? `Nie udało się połączyć z serwerem: ${err.message}`
            : "Nie udało się zweryfikować sesji.";
      }
    }
  }

  startLogin(nextPath?: string) {
    const fallbackPath =
      typeof window !== "undefined" && isKnownAppRoute(window.location.pathname)
        ? `${window.location.pathname}${window.location.search}`
        : "/";
    const target = nextPath ?? fallbackPath;
    window.location.assign(buildSsoLoginUrl(target));
  }

  async logout(): Promise<void> {
    if (this.isBusy) return;
    this.isBusy = true;
    let endSessionUrl: string | null = null;
    try {
      const res = await postLogout();
      endSessionUrl = res.end_session_url ?? null;
    } catch (err) {
      console.error("Błąd wylogowania:", err);
    } finally {
      this.isBusy = false;
      this.clearLocalSession(null);
    }

    if (
      typeof window !== "undefined" &&
      endSessionUrl &&
      (endSessionUrl.startsWith("https://") || endSessionUrl.startsWith("http://"))
    ) {
      window.location.assign(endSessionUrl);
    }
  }
}

export const authState = new AuthState();
