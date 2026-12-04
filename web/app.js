// RanitaxOS 2.0 — Interacciones livianas: menú móvil, botón de descarga, copia y lightbox.
(function () {
  "use strict";

  // Menú móvil
  const toggle = document.querySelector(".nav-toggle");
  const nav = document.getElementById("nav-links");
  if (toggle && nav) {
    toggle.addEventListener("click", () => {
      const open = nav.classList.toggle("open");
      toggle.setAttribute("aria-expanded", String(open));
    });
    nav.querySelectorAll("a").forEach((a) => {
      a.addEventListener("click", () => {
        nav.classList.remove("open");
        toggle.setAttribute("aria-expanded", "false");
      });
    });
  }

  // Enlace único de descarga desde data-iso-url
  const box = document.getElementById("download-box");
  const btn = document.getElementById("download-btn");
  const status = document.getElementById("download-status");
  if (box && btn) {
    const url = (box.getAttribute("data-iso-url") || "").trim();
    if (url) {
      btn.setAttribute("href", url);
      btn.removeAttribute("aria-disabled");
      btn.classList.remove("btn-disabled");
      btn.textContent = "Descargar RanitaxOS 2.0 (.iso)";
      if (status) {
        status.textContent = "Descarga directa de la imagen oficial x86_64. Verifica SHA-256 y GPG antes de grabar tu USB.";
      }
    } else {
      btn.addEventListener("click", (ev) => ev.preventDefault());
    }
  }

  // Botones de copiar comandos
  document.querySelectorAll(".copy-btn[data-copy]").forEach((button) => {
    button.addEventListener("click", async () => {
      const text = button.getAttribute("data-copy") || "";
      if (!text) return;
      try {
        await navigator.clipboard.writeText(text);
        const prev = button.textContent;
        button.textContent = "Copiado";
        setTimeout(() => { button.textContent = prev; }, 1600);
      } catch (_) {
        button.textContent = "Manual";
        setTimeout(() => { button.textContent = "Copiar"; }, 1600);
      }
    });
  });

  // Lightbox de capturas
  const shots = Array.from(document.querySelectorAll("[data-gallery] .shot"));
  const lb = document.getElementById("lightbox");
  const lbImg = document.getElementById("lb-img");
  const lbCap = document.getElementById("lb-caption");
  const lbClose = lb ? lb.querySelector(".lb-close") : null;
  const lbPrev = lb ? lb.querySelector(".lb-prev") : null;
  const lbNext = lb ? lb.querySelector(".lb-next") : null;
  let current = -1;

  function showShot(idx) {
    if (!lb || !lbImg || !shots.length) return;
    current = (idx + shots.length) % shots.length;
    const item = shots[current];
    lbImg.src = item.getAttribute("data-full") || "";
    lbImg.alt = item.querySelector("img")?.alt || "";
    if (lbCap) lbCap.textContent = item.getAttribute("data-caption") || "";
    lb.hidden = false;
  }

  function closeLightbox() {
    if (!lb) return;
    lb.hidden = true;
    current = -1;
  }

  shots.forEach((shot, i) => shot.addEventListener("click", () => showShot(i)));
  if (lbClose) lbClose.addEventListener("click", closeLightbox);
  if (lbPrev) lbPrev.addEventListener("click", () => showShot(current - 1));
  if (lbNext) lbNext.addEventListener("click", () => showShot(current + 1));
  if (lb) {
    lb.addEventListener("click", (ev) => {
      if (ev.target === lb) closeLightbox();
    });
  }
  document.addEventListener("keydown", (ev) => {
    if (!lb || lb.hidden) return;
    if (ev.key === "Escape") closeLightbox();
    else if (ev.key === "ArrowLeft") showShot(current - 1);
    else if (ev.key === "ArrowRight") showShot(current + 1);
  });
})();
