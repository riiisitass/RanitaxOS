// RanitaxOS 2.0 — Interacciones seguras y simulador interactivo a 60 fps (CSP estricto).
(function () {
  "use strict";

  const reducedMotionQuery = window.matchMedia("(prefers-reduced-motion: reduce)");
  const finePointerQuery = window.matchMedia("(hover: hover) and (pointer: fine)");
  function prefersReducedMotion() {
    return reducedMotionQuery.matches;
  }

  // Barra de progreso de lectura (CSSOM --scroll-ratio)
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
    const revealObs = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          entry.target.classList.add("is-visible");
          revealObs.unobserve(entry.target);
        }
      });
    }, { threshold: 0.1 });
    reveals.forEach((el) => revealObs.observe(el));
  }

  // Ojos de la ranita siguiendo suavemente al cursor (solo puntero fino, 1 rAF por cuadro)
  const trackedFrogs = Array.from(document.querySelectorAll(".frog-svg")).filter(
    (svg) => svg.querySelector(".frog-pupils")
  );
  if (trackedFrogs.length && finePointerQuery.matches && !prefersReducedMotion()) {
    let ptrX = 0;
    let ptrY = 0;
    let eyePending = false;
    const updateEyes = () => {
      eyePending = false;
      trackedFrogs.forEach((svg) => {
        const rect = svg.getBoundingClientRect();
        if (rect.bottom < 0 || rect.top > window.innerHeight) return;
        const cx = rect.left + rect.width / 2;
        const cy = rect.top + rect.height / 2;
        const angle = Math.atan2(ptrY - cy, ptrX - cx);
        const dist = Math.min(1, Math.hypot(ptrX - cx, ptrY - cy) / 260);
        const ex = (Math.cos(angle) * 4.5 * dist).toFixed(2);
        const ey = (Math.sin(angle) * 4.0 * dist).toFixed(2);
        svg.style.setProperty("--eye-x", ex + "px");
        svg.style.setProperty("--eye-y", ey + "px");
      });
    };
    window.addEventListener("pointermove", (ev) => {
      ptrX = ev.clientX;
      ptrY = ev.clientY;
      if (!eyePending) {
        eyePending = true;
        window.requestAnimationFrame(updateEyes);
      }
    }, { passive: true });
  }

  // Estrellitas + ondas + guiño de la ranita (solo clases CSS sobre nodos pre-escritos)
  function triggerBurst(host) {
    if (prefersReducedMotion() || !host) return;
    host.classList.remove("is-bursting");
    window.requestAnimationFrame(() => {
      host.classList.add("is-bursting");
    });
    window.clearTimeout(host._burstTimer);
    host._burstTimer = window.setTimeout(() => host.classList.remove("is-bursting"), 980);
  }

  function triggerWink(container) {
    if (prefersReducedMotion() || !container) return;
    container.classList.add("is-winking");
    window.clearTimeout(container._winkTimer);
    container._winkTimer = window.setTimeout(() => container.classList.remove("is-winking"), 560);
  }

  document.querySelectorAll("[data-spark-trigger]").forEach((trigger) => {
    const host = trigger.closest("[data-spark-host]");
    const winkSelector = trigger.getAttribute("data-wink-target");
    const winkTarget = winkSelector ? document.querySelector(winkSelector) : host;
    let lastHover = 0;

    const fire = () => {
      triggerBurst(host);
      if (winkTarget && winkTarget !== host) {
        const med = winkTarget.querySelector(".frog-medallion");
        if (med) triggerBurst(med);
      }
      triggerWink(winkTarget);
    };

    trigger.addEventListener("mouseenter", () => {
      const now = Date.now();
      if (now - lastHover > 550) {
        lastHover = now;
        fire();
      }
    });

    trigger.addEventListener("click", fire);
  });

  // Simulador interactivo a 60 fps (#simulador)
  const simSection = document.getElementById("simulador");
  const simStage = document.getElementById("sim-stage");
  const simBtns = Array.from(document.querySelectorAll("[data-sim-scene]"));
  const simPauseBtn = document.querySelector("[data-sim-pausa]");
  const simCaption = document.getElementById("sim-caption");
  const simGameBtns = Array.from(document.querySelectorAll("[data-sim-gamemode]"));
  const simGameLbl = document.getElementById("sim-gamemode-label");
  const simPersSwitch = document.getElementById("sim-pers-switch");
  const simPersBtns = Array.from(document.querySelectorAll("[data-pers-btn]"));

  if (simStage && simBtns.length) {
    const scenes = simBtns.map((b) => b.getAttribute("data-sim-scene"));
    let sceneIdx = 0;
    let userPaused = prefersReducedMotion();
    let inView = false;
    let simTimer = 0;

    function setScene(name) {
      const i = scenes.indexOf(name);
      if (i >= 0) sceneIdx = i;
      const currentName = scenes[sceneIdx];
      simStage.setAttribute("data-escena", currentName);
      simBtns.forEach((b, idx) => {
        const active = idx === sceneIdx;
        b.classList.toggle("is-active", active);
        b.setAttribute("aria-pressed", String(active));
      });
      if (simCaption) {
        const cap = simBtns[sceneIdx].getAttribute("data-sim-cap") || "";
        if (cap) simCaption.textContent = cap;
      }
      if (simPersSwitch) {
        simPersSwitch.hidden = currentName !== "personalizar";
      }
    }

    function updatePauseLabel() {
      if (!simPauseBtn) return;
      simPauseBtn.setAttribute("aria-pressed", String(userPaused));
      simPauseBtn.textContent = userPaused ? "Reanudar ciclo" : "Pausar ciclo";
    }

    function stopCycle() {
      if (simTimer) {
        window.clearInterval(simTimer);
        simTimer = 0;
      }
    }

    function syncCycle() {
      stopCycle();
      if (userPaused || !inView || document.hidden || prefersReducedMotion()) return;
      simTimer = window.setInterval(() => {
        setScene(scenes[(sceneIdx + 1) % scenes.length]);
      }, 4500);
    }

    simBtns.forEach((btn) => {
      btn.addEventListener("click", () => {
        setScene(btn.getAttribute("data-sim-scene"));
        syncCycle();
      });
    });

    document.querySelectorAll("[data-sim-jump]").forEach((el) => {
      el.addEventListener("click", () => {
        setScene(el.getAttribute("data-sim-jump"));
        syncCycle();
      });
    });

    if (simPauseBtn) {
      updatePauseLabel();
      simPauseBtn.addEventListener("click", () => {
        userPaused = !userPaused;
        updatePauseLabel();
        syncCycle();
      });
    }

    simGameBtns.forEach((btn) => {
      btn.addEventListener("click", () => {
        const nextOn = simStage.getAttribute("data-gamemode") !== "on";
        simStage.setAttribute("data-gamemode", nextOn ? "on" : "off");
        simGameBtns.forEach((b) => b.setAttribute("aria-pressed", String(nextOn)));
        if (simGameLbl) simGameLbl.textContent = nextOn ? "Activo" : "Apagado";
        if (simStage.getAttribute("data-escena") === "splash") {
          setScene("menu");
          syncCycle();
        }
      });
    });

    simPersBtns.forEach((btn) => {
      btn.addEventListener("click", () => {
        const vista = btn.getAttribute("data-pers-btn") || "estilos";
        simStage.setAttribute("data-pers-vista", vista);
        simPersBtns.forEach((b) => {
          const on = b === btn;
          b.classList.toggle("is-on", on);
          b.setAttribute("aria-pressed", String(on));
        });
      });
    });

    if (simSection && "IntersectionObserver" in window) {
      const simObs = new IntersectionObserver((entries) => {
        inView = entries.some((e) => e.isIntersecting);
        syncCycle();
      }, { threshold: 0.25 });
      simObs.observe(simSection);
    } else {
      inView = true;
      syncCycle();
    }

    document.addEventListener("visibilitychange", syncCycle);
    setScene(prefersReducedMotion() ? "menu" : "splash");
  }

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
    const defaultLabel = button.textContent;
    button.addEventListener("click", async () => {
      const text = button.getAttribute("data-copy") || "";
      if (!text) return;
      window.clearTimeout(button._copyTimer);
      try {
        await navigator.clipboard.writeText(text);
        button.textContent = "Copiado";
        button.classList.add("is-copied");
      } catch (_) {
        button.textContent = "Manual";
        button.classList.remove("is-copied");
      }
      button._copyTimer = window.setTimeout(() => {
        button.textContent = defaultLabel;
        button.classList.remove("is-copied");
      }, 1600);
    });
  });

  // Lightbox de capturas (bloqueo de scroll, foco accesible y swipe táctil)
  const shots = Array.from(document.querySelectorAll("[data-gallery] .shot"));
  const lb = document.getElementById("lightbox");
  const lbImg = document.getElementById("lb-img");
  const lbCap = document.getElementById("lb-caption");
  const lbCounter = document.getElementById("lb-counter");
  const lbClose = lb ? lb.querySelector(".lb-close") : null;
  const lbPrev = lb ? lb.querySelector(".lb-prev") : null;
  const lbNext = lb ? lb.querySelector(".lb-next") : null;
  let current = -1;
  let lastTrigger = null;

  function showShot(idx, trigger) {
    if (!lb || !lbImg || !shots.length) return;
    const wasHidden = lb.hidden;
    if (trigger) lastTrigger = trigger;
    current = (idx + shots.length) % shots.length;
    const item = shots[current];
    lbImg.src = item.getAttribute("data-full") || "";
    lbImg.alt = item.querySelector("img")?.alt || "";
    if (lbCap) lbCap.textContent = item.getAttribute("data-caption") || "";
    if (lbCounter) lbCounter.textContent = (current + 1) + " / " + shots.length;
    lb.hidden = false;
    document.body.classList.add("lb-open");
    if (wasHidden && lbClose) lbClose.focus();
  }

  function closeLightbox() {
    if (!lb || lb.hidden) return;
    lb.hidden = true;
    document.body.classList.remove("lb-open");
    current = -1;
    if (lastTrigger && typeof lastTrigger.focus === "function") {
      lastTrigger.focus();
    }
    lastTrigger = null;
  }

  shots.forEach((shot, i) => shot.addEventListener("click", () => showShot(i, shot)));
  if (lbClose) lbClose.addEventListener("click", closeLightbox);
  if (lbPrev) lbPrev.addEventListener("click", () => showShot(current - 1));
  if (lbNext) lbNext.addEventListener("click", () => showShot(current + 1));
  if (lb) {
    lb.addEventListener("click", (ev) => {
      if (ev.target === lb) closeLightbox();
    });
    let touchStartX = 0;
    let touchStartY = 0;
    lb.addEventListener("touchstart", (ev) => {
      if (ev.changedTouches.length !== 1) return;
      touchStartX = ev.changedTouches[0].clientX;
      touchStartY = ev.changedTouches[0].clientY;
    }, { passive: true });
    lb.addEventListener("touchend", (ev) => {
      if (lb.hidden || ev.changedTouches.length !== 1) return;
      const dx = ev.changedTouches[0].clientX - touchStartX;
      const dy = ev.changedTouches[0].clientY - touchStartY;
      if (Math.abs(dx) >= 48 && Math.abs(dx) > Math.abs(dy) * 1.2) {
        showShot(dx < 0 ? current + 1 : current - 1);
      }
    }, { passive: true });
  }
  document.addEventListener("keydown", (ev) => {
    if (!lb || lb.hidden) return;
    if (ev.key === "Escape") closeLightbox();
    else if (ev.key === "ArrowLeft") showShot(current - 1);
    else if (ev.key === "ArrowRight") showShot(current + 1);
  });
})();
