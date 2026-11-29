"use client";

import { useCallback, useEffect, useState } from "react";

const storageKey = "lunzera-admin-token";

export function useAdminToken() {
  const [token, setTokenState] = useState("");

  useEffect(() => {
    setTokenState(sessionStorage.getItem(storageKey) ?? "");
  }, []);

  const setToken = useCallback((value: string) => {
    if (value) sessionStorage.setItem(storageKey, value);
    else sessionStorage.removeItem(storageKey);
    setTokenState(value);
  }, []);

  return [token, setToken] as const;
}
