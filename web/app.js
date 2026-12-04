// RanitaxOS 2.0 — Interacciones seguras y fluidas (sin innerHTML, sin eval, CSP estricto).
(function () {
  "use strict";

  const reducedMotionQuery = window.matchMedia("(prefers-reduced-motion: reduce)");
  function prefersReducedMotion() {
    return reducedMotionQuery.matches;
  }

  // Barra de progreso de lectura (CSSOM --scroll-ratio, sin reflow)
  const progressBar = document.getElementById("scroll-progress");
  if (progressBar) {
    let ticking = false;
    const updateScroll = () => {
      ticking = false;
      const max = document.documentElement.scrollHeight - window.innerHeight;
      const ratio = max > 0 ? Math.min(1, Math.max(0, window.scrollY / max)) : 0;
      progressBar.style.setProperty("--scroll-ratio", ratio.toFixed(4));
    };
    window.addEventListener("scroll", () => {
      if (!ticking) {
        ticking = true;
        window.requestAnimationFrame(updateScroll);
      }
    }, { passive: true });
    updateScroll();
  }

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

  // Aparición progresiva al hacer scroll
  const reveals = Array.from(document.querySelectorAll(".reveal"));
  if (!prefersReducedMotion() && "IntersectionObserver" in window && reveals.length) {
    document.documentElement.classList.add("js-anim");
    const obs = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          entry.target.classList.add("is-visible");
          obs.unobserve(entry.target);
        }
      });
    }, { threshold: 0.12 });
    reveals.forEach((el) => obs.observe(el));
  }

  // Estrellitas desde atrás + guiño de la ranita (CSSOM setProperty, máx. 16 partículas)
  const SPARK_CLASSES = ["spark-c1", "spark-c2", "spark-c3", "spark-c4"];
  function burstSparks(host, count) {
    if (prefersReducedMotion() || !host) return;
    const layer = host.querySelector(".spark-layer");
    if (!layer) return;
    const total = Math.min(16, count);
    const rect = host.getBoundingClientRect();
    const rx = Math.max(46, rect.width * 0.45);
    const ry = Math.max(36, rect.height * 0.85);
    for (let i = 0; i < total; i++) {
      const sp = document.createElement("span");
      sp.className = "spark " + SPARK_CLASSES[i % SPARK_CLASSES.length];
      const angle = (Math.PI * 2 * i) / total + (Math.random() - 0.5) * 0.35;
      const dist = 0.72 + Math.random() * 0.58;
      const dx = Math.round(Math.cos(angle) * rx * dist);
      const dy = Math.round(Math.sin(angle) * ry * dist - 14);
      const rot = Math.round(60 + Math.random() * 160);
      const scale = (0.75 + Math.random() * 0.7).toFixed(2);
      const delay = Math.round(Math.random() * 140);
      sp.style.setProperty("--dx", dx + "px");
      sp.style.setProperty("--dy", dy + "px");
      sp.style.setProperty("--rot", rot + "deg");
      sp.style.setProperty("--sc", scale);
      sp.style.setProperty("--delay", delay + "ms");
      sp.addEventListener("animationend", () => sp.remove(), { once: true });
      layer.appendChild(sp);
    }
  }

  function triggerWink(container) {
    if (prefersReducedMotion() || !container) return;
    container.classList.add("is-winking");
    window.setTimeout(() => container.classList.remove("is-winking"), 520);
  }

  document.querySelectorAll("[data-spark-trigger]").forEach((trigger) => {
    const host = trigger.closest("[data-spark-host]");
    const winkSelector = trigger.getAttribute("data-wink-target");
    const winkTarget = winkSelector ? document.querySelector(winkSelector) : host;
    let lastHover = 0;

    trigger.addEventListener("mouseenter", () => {
      const now = Date.now();
      if (now - lastHover > 450) {
        lastHover = now;
        burstSparks(host, 10);
        if (winkTarget && winkTarget !== host) {
          const med = winkTarget.querySelector(".frog-medallion");
          if (med) burstSparks(med, 8);
        }
        triggerWink(winkTarget);
      }
    });

    trigger.addEventListener("click", () => {
      burstSparks(host, 16);
      if (winkTarget && winkTarget !== host) {
        const med = winkTarget.querySelector(".frog-medallion");
        if (med) burstSparks(med, 12);
      }
      triggerWink(winkTarget);
    });
  });

  document.querySelectorAll(".frog-medallion").forEach((med) => {
    med.addEventListener("click", () => {
      burstSparks(med, 14);
      triggerWink(med);
    });
  });

  // Showcase interactivo (#nuevo)
  const tabs = Array.from(document.querySelectorAll("[data-showcase] .tab-btn"));
  const sImg = document.getElementById("showcase-img");
  const sBadge = document.getElementById("showcase-badge");
  const sTitle = document.getElementById("showcase-title");
  const sDesc = document.getElementById("showcase-desc");
  const sP1 = document.getElementById("showcase-p1");
  const sP2 = document.getElementById("showcase-p2");
  const sP3 = document.getElementById("showcase-p3");

  function selectTab(btn) {
    tabs.forEach((t) => {
      const active = t === btn;
      t.classList.toggle("is-active", active);
      t.setAttribute("aria-selected", String(active));
    });
    const nextSrc = btn.getAttribute("data-tab-img") || "";
    const nextAlt = btn.getAttribute("data-tab-alt") || "";
    if (sImg && nextSrc) {
      if (prefersReducedMotion()) {
        sImg.src = nextSrc;
        sImg.alt = nextAlt;
      } else {
        sImg.classList.add("is-swapping");
        window.setTimeout(() => {
          sImg.src = nextSrc;
          sImg.alt = nextAlt;
          sImg.classList.remove("is-swapping");
        }, 120);
      }
    }
    if (sBadge) sBadge.textContent = btn.getAttribute("data-tab-badge") || "";
    if (sTitle) sTitle.textContent = btn.getAttribute("data-tab-title") || "";
    if (sDesc) sDesc.textContent = btn.getAttribute("data-tab-desc") || "";
    if (sP1) sP1.textContent = btn.getAttribute("data-tab-p1") || "";
    if (sP2) sP2.textContent = btn.getAttribute("data-tab-p2") || "";
    if (sP3) sP3.textContent = btn.getAttribute("data-tab-p3") || "";
  }

  tabs.forEach((btn) => btn.addEventListener("click", () => selectTab(btn)));

  // Validación estricta del enlace único de descarga (solo protocolo https:)
  const box = document.getElementById("download-box");
  const dlBtn = document.getElementById("download-btn");
  const dlStatus = document.getElementById("download-status");
  if (box && dlBtn) {
    const rawUrl = (box.getAttribute("data-iso-url") || "").trim();
    let validHref = "";
    if (rawUrl) {
      try {
        const parsed = new URL(rawUrl);
        if (parsed.protocol === "https:") {
          validHref = parsed.href;
        }
      } catch (_) {
        validHref = "";
      }
    }
    if (validHref) {
      dlBtn.setAttribute("href", validHref);
      dlBtn.setAttribute("rel", "noopener noreferrer");
      dlBtn.removeAttribute("aria-disabled");
      dlBtn.classList.remove("btn-disabled");
      dlBtn.textContent = "Descargar RanitaxOS 2.0 (.iso)";
      if (dlStatus) {
        dlStatus.textContent = "Descarga directa verificable con SHA-256 y GPG antes de grabar tu USB.";
      }
    } else {
      dlBtn.addEventListener("click", (ev) => ev.preventDefault());
    }
  }

  // Botones de copiar comandos
  document.querySelectorAll(".copy-btn[data-copy]").forEach((button) => {
    button.addEventListener("click", async () => {
      const text = button.getAttribute("data-copy") || "";
      if (!text) return;
      const prev = button.textContent;
      try {
        await navigator.clipboard.writeText(text);
        button.textContent = "Copiado";
      } catch (_) {
        button.textContent = "Manual";
      }
      window.setTimeout(() => { button.textContent = prev; }, 1600);
    });
  });

  // Lightbox de capturas
  const shots = Array.from(document.querySelectorAll("[data-gallery] .shot"));
  const lb = document.getElementById("lightbox");
  const lbImg = document.getElementById("lb-img");
  const lbCap = document.getElementById("lb-caption");
  const lbCounter = document.getElementById("lb-counter");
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
    if (lbCounter) lbCounter.textContent = (current + 1) + " / " + shots.length;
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
