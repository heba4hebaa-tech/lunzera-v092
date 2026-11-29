"use client";

import type { CSSProperties } from "react";

export function AdminSessionNotice({
  token,
  style,
}: {
  token: string;
  style?: CSSProperties;
}) {
  if (token) return null;

  return (
    <p role="status" style={style}>
      سجل الدخول من <a href="/">لوحة الإدارة الرئيسية</a> للمتابعة.
    </p>
  );
}
