"use client";

import { useCallback, useEffect, useState } from "react";

const storageKey = "lunzera-admin-token";

export function useAdminToken() {
  const [token, setTokenState] = useState("");

  useEffect(() => {
    const storedToken = localStorage.getItem(storageKey);
    const legacyToken = storedToken ? "" : sessionStorage.getItem(storageKey) ?? "";
    if (!storedToken && legacyToken) {
      localStorage.setItem(storageKey, legacyToken);
      sessionStorage.removeItem(storageKey);
    }
    setTokenState(storedToken ?? legacyToken);

    const syncToken = (event: StorageEvent) => {
      if (event.key !== storageKey && event.key !== null) return;
      const nextToken = localStorage.getItem(storageKey) ?? "";
      setTokenState(nextToken);
      if (!nextToken && window.location.pathname !== "/") {
        window.location.assign("/");
      }
    };

    window.addEventListener("storage", syncToken);
    return () => window.removeEventListener("storage", syncToken);
  }, []);

  const setToken = useCallback((value: string) => {
    if (value) localStorage.setItem(storageKey, value);
    else localStorage.removeItem(storageKey);
    sessionStorage.removeItem(storageKey);
    setTokenState(value);
  }, []);

  return [token, setToken] as const;
}
