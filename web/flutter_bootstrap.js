{{flutter_js}}
{{flutter_build_config}}

// Hors-ligne : CanvasKit est servi depuis l'app elle-même (dossier
// canvaskit/) et non depuis un CDN, pour que tout fonctionne sans réseau
// une fois l'app installée.
_flutter.loader.load({
  serviceWorkerSettings: {
    serviceWorkerVersion: {{flutter_service_worker_version}},
  },
  config: {
    canvasKitBaseUrl: "canvaskit/",
  },
});

// Dès que le service worker contrôle la page, il met en cache TOUTES les
// ressources de l'app (pas seulement celles déjà ouvertes).
if ("serviceWorker" in navigator) {
  navigator.serviceWorker.ready
    .then(function () {
      if (navigator.serviceWorker.controller) {
        navigator.serviceWorker.controller.postMessage("downloadOffline");
      }
    })
    .catch(function () {});
}
