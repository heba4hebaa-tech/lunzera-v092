export const ADMIN_API_URL =
  process.env.NEXT_PUBLIC_LUNZERA_API_URL ||
  (process.env.NODE_ENV === "production"
    ? "https://lunzera-api.onrender.com/api"
    : "http://localhost:4000/api");
