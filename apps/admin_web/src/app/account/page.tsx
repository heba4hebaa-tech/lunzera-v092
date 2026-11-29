"use client";

import { useEffect, useState } from "react";
import { useAdminToken } from "../admin-token";
import { AdminSessionNotice } from "../admin-session";
import { ADMIN_API_URL } from "../admin-api";

type AdminUser = { email: string | null; fullName: string; userType: string };

export default function AccountPage() {
  const [token, setToken] = useAdminToken();
  const [email, setEmail] = useState("");
  const [currentPassword, setCurrentPassword] = useState("");
  const [newPassword, setNewPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [user, setUser] = useState<AdminUser | null>(null);
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState("");
  const [error, setError] = useState("");

  useEffect(() => {
    if (!token) return;
    let active = true;
    fetch(`${ADMIN_API_URL}/auth/me`, { headers: { Authorization: `Bearer ${token}` } })
      .then(async response => {
        const data = await response.json();
        if (!response.ok) throw new Error(data.message || "تعذر تحميل بيانات الحساب.");
        if (active) {
          setUser(data.user);
          setEmail(data.user.email || "");
        }
      })
      .catch(reason => {
        if (active) setError(reason instanceof Error ? reason.message : "تعذر تحميل بيانات الحساب.");
      });
    return () => { active = false; };
  }, [token]);

  async function saveAccount() {
    setError("");
    setNotice("");
    const normalizedEmail = email.trim().toLowerCase();
    if (!currentPassword) {
      setError("أدخل كلمة المرور الحالية لتأكيد التغيير.");
      return;
    }
    if (newPassword && newPassword.length < 10) {
      setError("يجب أن تتكون كلمة المرور الجديدة من 10 أحرف على الأقل.");
      return;
    }
    if (newPassword !== confirmPassword) {
      setError("تأكيد كلمة المرور غير مطابق.");
      return;
    }
    if (!normalizedEmail) {
      setError("أدخل البريد الإلكتروني.");
      return;
    }
    if (normalizedEmail === user?.email?.toLowerCase() && !newPassword) {
      setError("لم تُدخل أي تغيير.");
      return;
    }

    setBusy(true);
    try {
      const response = await fetch(`${ADMIN_API_URL}/auth/me`, {
        method: "PATCH",
        headers: { "Content-Type": "application/json", Authorization: `Bearer ${token}` },
        body: JSON.stringify({
          currentPassword,
          email: normalizedEmail,
          ...(newPassword ? { password: newPassword } : {})
        })
      });
      const data = await response.json();
      if (!response.ok) throw new Error(data.message || "تعذر تحديث الحساب.");
      setToken(data.token);
      setUser(data.user);
      setEmail(data.user.email || "");
      localStorage.setItem("lunzera-admin-email", data.user.email || normalizedEmail);
      setCurrentPassword("");
      setNewPassword("");
      setConfirmPassword("");
      setNotice("تم تحديث بيانات الحساب بنجاح.");
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : "تعذر تحديث الحساب.");
    } finally {
      setBusy(false);
    }
  }

  const inputStyle = {
    width: "100%",
    padding: 12,
    border: "1px solid #ead2df",
    borderRadius: 10,
    background: "#fff",
    color: "#382333"
  } as const;

  return (
    <main dir="rtl" style={{ minHeight: "100vh", background: "#fff8fc", padding: 24, color: "#382333", fontFamily: "Arial,sans-serif" }}>
      <div style={{ maxWidth: 720, margin: "auto" }}>
        <header style={{ display: "flex", justifyContent: "space-between", alignItems: "center", gap: 12, marginBottom: 20 }}>
          <div>
            <a href="/" style={{ color: "#b51d61", fontWeight: 800, fontSize: 26, textDecoration: "none" }}>LUNZERA</a>
            <p style={{ margin: "5px 0", color: "#987e8e" }}>الحساب والأمان</p>
          </div>
          <a href="/" style={{ color: "#a51d5c" }}>← لوحة التحكم</a>
        </header>
        <section style={{ background: "white", border: "1px solid #f1dce7", borderRadius: 18, padding: 22 }}>
          <h1 style={{ marginTop: 0 }}>بيانات دخول المدير</h1>
          <p style={{ color: "#987e8e", lineHeight: 1.8 }}>يمكنك تغيير البريد أو كلمة المرور. يلزم إدخال كلمة المرور الحالية لتأكيد أي تعديل.</p>
          <AdminSessionNotice token={token} style={{ color: "#987e8e" }} />
          {token && <>
            {user && <p style={{ color: "#987e8e" }}>الحساب: {user.fullName} · {user.userType === "admin" ? "مدير" : "موظف"}</p>}
            <label style={{ display: "grid", gap: 7, marginTop: 16, fontWeight: 700 }}>البريد الإلكتروني
              <input type="email" autoComplete="email" value={email} onChange={event => setEmail(event.target.value)} style={inputStyle} />
            </label>
            <label style={{ display: "grid", gap: 7, marginTop: 16, fontWeight: 700 }}>كلمة المرور الحالية
              <input type="password" autoComplete="current-password" value={currentPassword} onChange={event => setCurrentPassword(event.target.value)} style={inputStyle} />
            </label>
            <label style={{ display: "grid", gap: 7, marginTop: 16, fontWeight: 700 }}>كلمة المرور الجديدة (اختياري)
              <input type="password" autoComplete="new-password" value={newPassword} onChange={event => setNewPassword(event.target.value)} style={inputStyle} />
            </label>
            <label style={{ display: "grid", gap: 7, marginTop: 16, fontWeight: 700 }}>تأكيد كلمة المرور الجديدة
              <input type="password" autoComplete="new-password" value={confirmPassword} onChange={event => setConfirmPassword(event.target.value)} style={inputStyle} />
            </label>
            {error && <p role="alert" style={{ color: "#a63c36", background: "#fff0ed", borderRadius: 10, padding: 12 }}>{error}</p>}
            {notice && <p role="status" style={{ color: "#287d5d", background: "#eaf8f0", borderRadius: 10, padding: 12 }}>{notice}</p>}
            <button onClick={saveAccount} disabled={busy} style={{ marginTop: 18, background: "#b51d61", color: "white", border: 0, borderRadius: 10, padding: "12px 20px", fontWeight: 700, cursor: "pointer" }}>
              {busy ? "جارٍ الحفظ..." : "حفظ التغييرات"}
            </button>
          </>}
        </section>
      </div>
    </main>
  );
}
