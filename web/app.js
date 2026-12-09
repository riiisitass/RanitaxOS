// RanitaxOS — Interacciones seguras, simulador y visor 1080p (CSP estricto).
(function () {
  "use strict";

  const reducedMotionQuery = window.matchMedia("(prefers-reduced-motion: reduce)");
  const finePointerQuery = window.matchMedia("(hover: hover) and (pointer: fine)");
  function prefersReducedMotion() {
    return reducedMotionQuery.matches;
  }

  // Barra de progreso de lectura (CSSOM --scroll-ratio) y elevación de navbar
  const progressBar = document.getElementById("scroll-progress");
  const topbar = document.querySelector(".topbar");
  if (progressBar || topbar) {
    let ticking = false;
    const updateScroll = () => {
      ticking = false;
      if (progressBar) {
        const max = document.documentElement.scrollHeight - window.innerHeight;
        const ratio = max > 0 ? Math.min(1, Math.max(0, window.scrollY / max)) : 0;
        progressBar.style.setProperty("--scroll-ratio", ratio.toFixed(4));
      }
      if (topbar) {
        topbar.classList.toggle("is-scrolled", window.scrollY > 24);
      }
    };
    window.addEventListener("scroll", () => {
      if (!ticking) {
        ticking = true;
        window.requestAnimationFrame(updateScroll);
      }
    }, { passive: true });
    updateScroll();
  }

  // Menú móvil y cierre con Escape
  const toggle = document.querySelector(".nav-toggle");
  const nav = document.getElementById("nav-links");
  const closeNav = (restoreFocus) => {
    if (!nav || !toggle || !nav.classList.contains("open")) return;
    nav.classList.remove("open");
    toggle.setAttribute("aria-expanded", "false");
    if (restoreFocus) toggle.focus();
  };
  if (toggle && nav) {
    toggle.addEventListener("click", () => {
      const open = nav.classList.toggle("open");
      toggle.setAttribute("aria-expanded", String(open));
    });
    nav.querySelectorAll("a").forEach((a) => {
      a.addEventListener("click", () => closeNav(false));
    });
    document.addEventListener("keydown", (ev) => {
      if (ev.key === "Escape" && nav.classList.contains("open")) {
        closeNav(true);
      }
    });
  }

  // Scroll-spy de navegación
  const spyIds = ["simulador", "caracteristicas", "instalar", "descarga"];
  const navLinks = nav ? Array.from(nav.querySelectorAll("a[href^='#']")) : [];
  if (navLinks.length && "IntersectionObserver" in window) {
    const spyTargets = spyIds
      .map((id) => document.getElementById(id))
      .filter(Boolean);
    if (spyTargets.length) {
      const spyObs = new IntersectionObserver((entries) => {
        entries.forEach((entry) => {
          if (!entry.isIntersecting) return;
          const activeHref = "#" + entry.target.id;
          navLinks.forEach((link) => {
            link.classList.toggle("is-active", link.getAttribute("href") === activeHref);
          });
        });
      }, { rootMargin: "-30% 0px -55% 0px", threshold: 0.05 });
      spyTargets.forEach((sec) => spyObs.observe(sec));
    }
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

  // Foco radial sutil en tarjetas de características (solo puntero fino)
  if (finePointerQuery.matches && !prefersReducedMotion()) {
    document.querySelectorAll(".card").forEach((card) => {
      card.addEventListener("pointermove", (ev) => {
        const rect = card.getBoundingClientRect();
        card.style.setProperty("--mx", (ev.clientX - rect.left).toFixed(1) + "px");
        card.style.setProperty("--my", (ev.clientY - rect.top).toFixed(1) + "px");
      }, { passive: true });
    });
  }

  // Ondas y guiño de la ranita solo al hacer clic
  function triggerBurst(host) {
    if (prefersReducedMotion() || !host) return;
    host.classList.remove("is-bursting");
    window.requestAnimationFrame(() => {
      host.classList.add("is-bursting");
    });
    window.clearTimeout(host._burstTimer);
    host._burstTimer = window.setTimeout(() => host.classList.remove("is-bursting"), 940);
  }

  function triggerWink(container) {
    if (prefersReducedMotion() || !container) return;
    container.classList.add("is-winking");
    window.clearTimeout(container._winkTimer);
    container._winkTimer = window.setTimeout(() => container.classList.remove("is-winking"), 520);
  }

  document.querySelectorAll("[data-spark-trigger]").forEach((trigger) => {
    const host = trigger.closest("[data-spark-host]");
    const winkSelector = trigger.getAttribute("data-wink-target");
    const winkTarget = winkSelector ? document.querySelector(winkSelector) : host;

    trigger.addEventListener("click", () => {
      triggerBurst(host);
      if (winkTarget && winkTarget !== host) {
        const med = winkTarget.querySelector(".frog-medallion");
        if (med) triggerBurst(med);
      }
      triggerWink(winkTarget);
    });
  });

  // Lightbox unificado de capturas 1080p reales
  const GALLERY = [
    { src: "assets/escritorio.jpg", alt: "Escritorio real de RanitaxOS con barra superior, isla y dock", cap: "Escritorio real de RanitaxOS con barra superior, isla y dock" },
    { src: "assets/menu.jpg", alt: "Menú superior izquierdo Ranitax", cap: "Menú Ranitax superior izquierdo con Modo Juego, Salud y utilidades" },
    { src: "assets/centro.jpg", alt: "Centro de control de RanitaxOS", cap: "Centro de control 3×3 con Modos, Fondos, energía y panel Hardware" },
    { src: "assets/estilos.jpg", alt: "Estilos y formas de escritorio en Personalizar", cap: "Personalizar con 14 secciones, formas de escritorio y estilos propios" },
    { src: "assets/decoracion.jpg", alt: "Opciones de decoración de ventanas en RanitaxOS", cap: "Ventanas en Personalizar: 4 presets, vista previa y Ctrl + Z para deshacer" },
    { src: "assets/tienda.jpg", alt: "Ventana de Ranitax Store en español", cap: "Ranitax Store nativa en español con ~3 480 aplicaciones" },
    { src: "assets/sesion.jpg", alt: "Menú de sesión de RanitaxOS", cap: "Menú de sesión flotante con reloj, accesos rápidos y la ranita" },
    { src: "assets/instalador.jpg", alt: "Instalador Calamares de RanitaxOS", cap: "Instalador Calamares de 10 pasos con barra lateral QML propia" }
  ];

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
    if (!lb || !lbImg || !GALLERY.length) return;
    const wasHidden = lb.hidden;
    if (trigger) lastTrigger = trigger;
    current = (idx + GALLERY.length) % GALLERY.length;
    const item = GALLERY[current];
    lbImg.src = item.src;
    lbImg.alt = item.alt;
    if (lbCap) lbCap.textContent = item.cap;
    if (lbCounter) lbCounter.textContent = (current + 1) + " / " + GALLERY.length;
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

  document.querySelectorAll("[data-lb-open]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const idx = Number.parseInt(btn.getAttribute("data-lb-open") || "0", 10);
      showShot(Number.isFinite(idx) ? idx : 0, btn);
    });
  });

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

  // Simulador interactivo (#simulador)
  const simSection = document.getElementById("simulador");
  const simWrapper = document.querySelector(".sim-wrapper");
  const simStage = document.getElementById("sim-stage");
  const simTabs = document.querySelector(".sim-tabs");
  const simBtns = Array.from(document.querySelectorAll("[data-sim-scene]"));
  const simPauseBtn = document.querySelector("[data-sim-pausa]");
  const simCaption = document.getElementById("sim-caption");
  const simGameBtns = Array.from(document.querySelectorAll("[data-sim-gamemode]"));
  const simGameLbl = document.getElementById("sim-gamemode-label");
  const simPersSwitch = document.getElementById("sim-pers-switch");
  const simPersBtns = Array.from(document.querySelectorAll("[data-pers-btn]"));
  const simZoomBtn = document.getElementById("sim-zoom-btn");
  const simSplashFrogBtn = document.querySelector(".sim-splash-frog-btn");

  const SCENE_TO_GALLERY = {
    menu: 1,
    centro: 2,
    tienda: 5,
    sesion: 6,
    instalador: 7
  };

  if (simStage && simBtns.length) {
    const scenes = simBtns.map((b) => b.getAttribute("data-sim-scene"));
    let sceneIdx = 0;
    let userPaused = prefersReducedMotion();
    let hoverPaused = false;
    let focusPaused = false;
    let inView = false;
    let simTimer = 0;

    function restartActiveTick() {
      simBtns.forEach((b) => b.classList.remove("is-ticking"));
      if (userPaused || prefersReducedMotion()) return;
      const activeBtn = simBtns[sceneIdx];
      if (!activeBtn) return;
      window.requestAnimationFrame(() => {
        if (!userPaused && simBtns[sceneIdx] === activeBtn) {
          activeBtn.classList.add("is-ticking");
        }
      });
    }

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
      if (simZoomBtn) {
        simZoomBtn.hidden = currentName === "splash";
      }
      restartActiveTick();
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
      const paused = userPaused || hoverPaused || focusPaused || !inView || document.hidden || prefersReducedMotion();
      simStage.setAttribute("data-paused", String(paused));
      if (simWrapper) simWrapper.setAttribute("data-paused", String(paused));
      if (userPaused || prefersReducedMotion()) {
        simBtns.forEach((b) => b.classList.remove("is-ticking"));
      }
      if (paused) return;
      if (simBtns[sceneIdx] && !simBtns[sceneIdx].classList.contains("is-ticking")) {
        restartActiveTick();
      }
      simTimer = window.setInterval(() => {
        setScene(scenes[(sceneIdx + 1) % scenes.length]);
      }, 4500);
    }

    function pauseByUser() {
      if (!userPaused) {
        userPaused = true;
        updatePauseLabel();
      }
      syncCycle();
    }

    if (simWrapper) {
      simWrapper.addEventListener("mouseenter", () => {
        hoverPaused = true;
        syncCycle();
      });
      simWrapper.addEventListener("mouseleave", () => {
        hoverPaused = false;
        syncCycle();
      });
      simWrapper.addEventListener("focusin", () => {
        focusPaused = true;
        syncCycle();
      });
      simWrapper.addEventListener("focusout", (ev) => {
        if (!simWrapper.contains(ev.relatedTarget)) {
          focusPaused = false;
          syncCycle();
        }
      });
    }

    simBtns.forEach((btn) => {
      btn.addEventListener("click", () => {
        setScene(btn.getAttribute("data-sim-scene"));
        pauseByUser();
      });
    });

    if (simTabs) {
      simTabs.addEventListener("keydown", (ev) => {
        if (ev.key !== "ArrowLeft" && ev.key !== "ArrowRight") return;
        const activeEl = document.activeElement;
        const pos = simBtns.indexOf(activeEl);
        if (pos < 0) return;
        ev.preventDefault();
        const delta = ev.key === "ArrowRight" ? 1 : -1;
        const nextIdx = (pos + delta + simBtns.length) % simBtns.length;
        simBtns[nextIdx].focus();
        setScene(scenes[nextIdx]);
        pauseByUser();
      });
    }

    document.querySelectorAll("[data-sim-jump]").forEach((el) => {
      el.addEventListener("click", () => {
        setScene(el.getAttribute("data-sim-jump"));
        pauseByUser();
      });
    });

    if (simSplashFrogBtn) {
      simSplashFrogBtn.addEventListener("click", () => {
        pauseByUser();
      });
    }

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
        }
        pauseByUser();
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
        pauseByUser();
      });
    });

    if (simZoomBtn) {
      simZoomBtn.addEventListener("click", () => {
        pauseByUser();
        const escena = simStage.getAttribute("data-escena") || "";
        if (escena === "personalizar") {
          const vista = simStage.getAttribute("data-pers-vista") || "estilos";
          showShot(vista === "decoracion" ? 4 : 3, simZoomBtn);
          return;
        }
        if (Object.prototype.hasOwnProperty.call(SCENE_TO_GALLERY, escena)) {
          showShot(SCENE_TO_GALLERY[escena], simZoomBtn);
        }
      });
    }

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
      dlBtn.textContent = "Descargar RanitaxOS (.iso)";
      if (dlStatus) {
        dlStatus.textContent = "Imagen 1.1 (2026.12.09) disponible en espejo público, verificable con SHA-256 y GPG.";
      }
    } else {
      dlBtn.setAttribute("href", "#descarga");
      dlBtn.classList.add("btn-disabled");
      dlBtn.setAttribute("aria-disabled", "true");
      dlBtn.textContent = "ISO en preparación";
      if (dlStatus) {
        dlStatus.textContent = "La imagen oficial se está publicando en el espejo público. Mientras tanto puedes revisar el código en GitHub o unirte al Discord.";
      }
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
})();
